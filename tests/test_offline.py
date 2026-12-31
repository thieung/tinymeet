from pathlib import Path
import io
import json
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "assets"))
import offline


class OfflineTests(unittest.TestCase):
    def setUp(self):
        self.action = dict(kind="action", quote="Kiểm tra giao diện", owner="Anh Nam", due="sáng mai")
        self.data = dict(analysis="complete", summary="Nhóm đã chọn giao diện mới.",
                         items=[dict(kind="open", quote="Chờ xác nhận"), self.action])

    def test_order_and_grounded_metadata(self):
        lines = list(offline.script(self.data))
        self.assertEqual(len(lines), 2)
        self.assertIn("giao diện mới", lines[0])
        self.assertNotIn("Chờ xác nhận", " ".join(lines))
        self.assertIn("Anh Nam", lines[1])
        self.assertIn("sáng mai", lines[1])

    def test_no_duplicate_names_or_due_dates(self):
        self.action["quote"] = "Anh Nam kiểm tra giao diện vào sáng mai."
        self.data["summary"] += " " + self.action["quote"]
        speech = " ".join(offline.script(self.data))
        self.assertEqual(speech.count("Anh Nam"), 1)
        self.assertEqual(speech.count("sáng mai"), 1)

    def test_legacy_and_no_actions(self):
        del self.data["summary"]
        self.data["items"] = [dict(kind="decision", quote="Giữ bản cũ")]
        lines = list(offline.script(self.data))
        self.assertIn("Giữ bản cũ", lines[0])
        self.assertIn("chưa nhận diện", lines[1])

    def test_incomplete_is_never_read_as_an_empty_list(self):
        for status in ("failed", "local", None):
            self.data["analysis"] = status
            with self.assertRaises(ValueError):
                list(offline.script(self.data))

    def test_uncertain_owner_is_not_spoken_as_assigned(self):
        items = [dict(kind="action", text="A thực hiện việc", owner="A", evidence=[1]),
                 dict(kind="action", text="B tiếp tục", owner="B", evidence=[2])]
        with patch.object(offline, "infer", return_value={"ids":[2]}):
            offline.verify_assignments(items, {1:"A giao lại", 2:"B tiếp tục nhé"})
        self.assertEqual([x["kind"] for x in items], ["open","action"])
        self.assertIsNone(items[0]["owner"])
        self.assertEqual(items[1]["owner"], "B")

    def test_delegating_does_not_make_someone_a_recipient(self):
        items = [dict(kind="action", owner=name, text="Làm báo cáo", evidence=[1])
                 for name in ("Lan", "Nam")]
        offline.flag_assigner(items, {1:"Chị Lan giao cho Nam làm báo cáo."})
        self.assertEqual([x["kind"] for x in items], ["open", "action"])
        self.assertIsNone(items[0]["owner"])
        self.assertEqual(items[1]["owner"], "Nam")

    def test_delegating_with_asr_punctuation(self):
        for mark in (",", "…", ".", "?", " —"):
            items = [dict(kind="action", owner="Lan", text="Làm báo cáo", evidence=[1])]
            offline.flag_assigner(items, {1:"Chị Lan giao cho" + mark + " cứ giao cho một người làm."})
            self.assertEqual(items[0]["kind"], "open")
            self.assertIsNone(items[0]["owner"])

    def test_chunking_and_evidence(self):
        scans = []
        def mock_infer(lines, extra="", scan=False):
            if scan:
                scans.append([json.loads(row)[0] for row in lines])
                return {"summary": "Thử nghiệm", "ids": [json.loads(lines[0])[0]]}
            self.assertEqual(scans, [[1, 2, 3], [4]])
            self.assertEqual([json.loads(row)[0] for row in lines], [4, 3, 2, 1])
            self.assertTrue(all(len(json.loads(row)) == 3 for row in lines))
            return {"summary":"Xong.", "items":[{"kind":"decision", "text":"Tạo mẫu", "evidence":[4,4]},
                                                   {"text":"Sai", "evidence":[8]}]}
        with tempfile.NamedTemporaryFile(mode="w") as f:
            for i in range(1, 5):
                print(json.dumps([i, "Mic", "a"*5000]), file=f)
            f.flush()
            with patch.object(offline, "infer", mock_infer), redirect_stdout(io.StringIO()) as result:
                offline.analyze(f.name)
        self.assertEqual(json.loads(result.getvalue())["items"], [{"kind":"decision", "text":"Tạo mẫu", "evidence":[4]}])


if __name__ == "__main__":
    unittest.main()
