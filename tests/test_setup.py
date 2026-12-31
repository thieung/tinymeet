"""Installer safety and readiness checks with an isolated home and no downloads."""
import fcntl
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

RES = Path(os.environ["TINYMEET_TEST_RES"]).resolve()


class SetupTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name) / "clean profile"
        self.root = self.home / "Library/Application Support/TinyMeet Blood/LocalAI"
        self.control = self.home / "control"
        self.control.mkdir(parents=True)
        self.env = dict(HOME=str(self.home), TMPDIR=tmp.name, PATH="/usr/bin:/bin")

    def setup_process(self):
        return subprocess.run([RES / "tm-setup", self.control], env=self.env,
                              capture_output=True, timeout=6)

    def status(self):
        return json.loads(subprocess.check_output([RES / "tinymeet", "runtime"],
                                                  env=self.env, timeout=6))

    def test_missing_and_incomplete_setup(self):
        self.assertEqual(self.status(), dict(managed=False, qwen=False, voice=False))
        self.assertFalse(self.root.exists())
        (self.root / "preparing").mkdir(parents=True)
        (self.root / "preparing/ready").write_text("1")
        self.assertFalse(self.status()["managed"])
        (self.root / "v1").mkdir()
        (self.root / "v1/ready").write_text("1")
        self.assertEqual(self.status(), dict(managed=True, qwen=False, voice=False))

    def test_cancellation_preserves_partial_download_and_active_install(self):
        (self.root / "preparing").mkdir(parents=True)
        (self.root / "v1").mkdir()
        active = self.root / "v1/ready"
        active.write_text("1")
        cached = self.root / "preparing/qwen.gguf.part"
        cached.write_bytes(b"previous bytes")
        (self.control / "cancel").touch()
        self.assertEqual(self.setup_process().returncode, 9)
        self.assertEqual(cached.read_bytes(), b"previous bytes")
        self.assertEqual(active.read_text(), "1")

    def test_one_installer_at_a_time(self):
        self.root.mkdir(parents=True)
        with (self.root / "install.lock").open("w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.assertEqual(self.setup_process().returncode, 11)
            self.assertFalse((self.root / "preparing").exists())

    def test_pins_and_relocatable_voice_launcher(self):
        rows = json.loads((RES / "offline.json").read_text())
        self.assertEqual(len(rows), 18)
        self.assertEqual(len({r["path"] for r in rows}), len(rows))
        for row in rows:
            self.assertRegex(row["sha256"], "^[0-9a-f]{64}$")
            self.assertGreater(row["bytes"], 0)
            self.assertTrue(row["url"].startswith(("https://github.com/", "https://huggingface.co/")))
            self.assertNotIn("..", row["path"])
            self.assertFalse(Path(row["path"]).is_absolute())
        packages = (RES / "voice-requirements.txt").read_text().splitlines()
        legacy = Path(__file__).parent.parent / "offline-requirements.txt"
        self.assertEqual([r.split()[0] for r in packages], legacy.read_text().splitlines())
        for row in packages:
            self.assertTrue(re.fullmatch(r"[\w.-]+==[\w.]+ --hash=sha256:[a-f0-9]{64}", row))
        links = subprocess.check_output(["otool", "-L", RES / "tm-voice-portable"], text=True)
        self.assertIn("@loader_path/python/lib/libpython3.12.dylib", links)
        self.assertNotIn("/opt/homebrew/", links)
