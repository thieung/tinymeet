"""Native smoke tests. No input devices, login sessions, provider calls or audible output."""
import json
import os
from pathlib import Path
import struct
import subprocess
import tempfile
import unittest
import wave

RES = Path(os.environ["TINYMEET_TEST_RES"]).resolve()
APP = RES.parent / "MacOS/TinyMeet Blood"


class NativeTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)
        self.audio = self.dir / "fixture.wav"
        with wave.open(str(self.audio), "wb") as output:
            output.setparams((2, 2, 44100, 0, "NONE", ""))
            output.writeframes(struct.pack("<hhhh", 100, 200, -100, -200) * 66150)

    def test_dual_track_with_gap_and_offset(self):
        subprocess.run([RES / "tm-capture", "--smoke", self.audio, self.dir],
                       check=True, timeout=15)
        self.assertEqual(json.loads((self.dir / "capture.json").read_text()),
                         {"system": 0, "mic": .25, "warning": ""})
        for path, duration in [("mic.wav", 3.5), ("system.wav", 3.0)]:
            file = self.dir / path
            measured = subprocess.check_output([RES / "tm-media", "duration", file], timeout=5)
            self.assertAlmostEqual(float(measured), duration, places=4)
            with wave.open(str(file)) as track:
                self.assertEqual(track.getnchannels(), 2)
                self.assertEqual(track.getsampwidth(), 2)
                self.assertEqual(track.getframerate(), 44100)

    def test_invalid_input_and_truncated_pcm(self):
        bad = self.dir / "empty.wav"
        bad.write_bytes(b"")
        result = subprocess.run([RES / "tm-media", "transcribe", bad, "", ""], timeout=10)
        self.assertNotEqual(result.returncode, 0)
        result = subprocess.run([RES / "recognize", RES / "vi.tzf", RES / "silero_vad.onnx", ""],
                                input=b"abc", timeout=10)
        self.assertEqual(result.returncode, 5)

    def test_review_cue_pauses_and_resumes(self):
        fixture = dict(inputs=[["Mic", str(self.audio), 0.25]], tracks=[], warnings=[],
                       vocabulary=dict(project=None, terms=[], documents=0),
                       segments=[dict(source="Mic", start=1.6, end=2.0, text="Xin chào.")])
        (self.dir / "meeting.json").write_text(json.dumps(fixture))
        reply = subprocess.run([APP, "--smoke-review", RES, self.dir], capture_output=True,
                               text=True, timeout=15, check=True)
        self.assertIn("seek 1000 ms", reply.stderr)


if __name__ == "__main__":
    unittest.main()
