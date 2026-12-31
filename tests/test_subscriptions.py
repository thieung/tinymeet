"""Exercise the compiled Blood CLI against isolated fake subscription tools."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

RES = Path(os.environ["TINYMEET_TEST_RES"]).resolve()
REPLY = {"summary": "Đã hẹn.", "items": [
    {"kind": "action", "text": "Gửi thư", "anchor": "Lan gửi", "owner": "Lan",
     "due": None, "evidence": [1]}]}
CLI = {"codex": "gpt-6.3-astra", "claude": "opus", "gemini": "gemini-4-neon-high"}
USER = dict(loggedIn=True, authMethod="claude.ai", subscriptionType="team", apiProvider="firstParty")
FORBIDDEN = ["OPENAI_API_KEY", "CODEX_API_KEY", "GEMINI_API_KEY", "GOOGLE_API_KEY",
             "ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "ANTHROPIC_BASE_URL",
             "GOOGLE_APPLICATION_CREDENTIALS", "CLAUDE_CODE_USE_VERTEX", "PYTHONPATH",
             "CODEX_HOME", "CLAUDE_CONFIG_DIR", "BASH_ENV", "NODE_OPTIONS"]
STUB = """#!/usr/bin/python3 -IB
import json, os, sys
from pathlib import Path
home = Path(os.environ["HOME"])
calls = home / "calls"
index = len(calls.read_text().splitlines())
with calls.open("a") as stream:
    print(json.dumps([Path(sys.argv[0]).name, sys.argv[1:], sys.stdin.read(), list(os.environ)]), file=stream)
out, err, status = json.loads((home / "responses").read_text())[index]
if sys.argv[1] == "exec" and not status:
    Path(sys.argv[sys.argv.index("-o")+1]).write_text(out)
else:
    print(out)
print(err, file=sys.stderr)
sys.exit(status)
"""


def usage(remaining):
    data = {"groups": [{"buckets": [{"id": "gemini-weekly", "remaining_fraction": remaining}]}]}
    return {"status": "SUCCESS", "command": {"data": data}}


class TestAccounts(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        tools = self.home / ".local/bin"
        tools.mkdir(parents=True)
        for name in ["agy", "codex", "claude"]:
            (tools / name).write_text(STUB)
            (tools / name).chmod(0o700)
        fixture = dict(inputs=[], tracks=[], warnings=[],
                       vocabulary=dict(project=None, terms=[], documents=0),
                       segments=[dict(source="Mic", start=0, end=1, text="Lan gửi PRIVATE\nsecond line")])
        (self.home / "meeting.json").write_text(json.dumps(fixture))

    def submit(self, provider, responses, model=None):
        events = [x if isinstance(x, tuple) else
                  (x if isinstance(x, str) else json.dumps(x), "", 0) for x in responses]
        (self.home / "responses").write_text(json.dumps(events))
        log = self.home / "calls"
        log.write_text("")
        env = dict.fromkeys(FORBIDDEN, "not-a-real-credential")
        env.update(HOME=str(self.home), TMPDIR=str(self.home), PATH="/usr/bin:/bin")
        result = subprocess.run([RES / "tinymeet", RES, "analyze", self.home, "--no-project",
                                 "--out", self.home, "--provider", provider, "--model", model or CLI[provider]],
                                capture_output=True, env=env, text=True, timeout=15)
        self.assertNotIn("PRIVATE", result.stdout + result.stderr)
        self.calls = [json.loads(line) for line in log.read_text().splitlines()]
        for i, (tool, args, content, names) in enumerate(self.calls):
            self.assertEqual(tool, "agy" if provider == "gemini" else provider)
            self.assertFalse(set(names).intersection(FORBIDDEN))
            self.assertNotIn("PRIVATE", str(args))
            if "--model" not in args:
                self.assertEqual(content, "")
        if model:
            self.assertNotEqual(result.returncode, 0)
            self.assertFalse(self.calls)
            return
        self.assertEqual(result.returncode, 0, result.stderr)
        data = json.loads(Path(result.stdout.strip()).with_name("meeting.json").read_text())
        self.assertNotIn("PRIVATE", str(data["warnings"]))
        self.assertEqual(len(self.calls), len(events))
        return data

    def test_never_inherit_auth_overrides(self):
        data = self.submit("codex", [("", "Logged in using ChatGPT", 0), REPLY])
        self.assertEqual(data["analysis"], "complete")
        self.assertIn("PRIVATE", self.calls[-1][2])

    def test_reject_other_logins_before_submission(self):
        for provider, auth in [
            ("claude", {"loggedIn": True, "authMethod": "api_key"}),
            ("claude", dict(USER, apiKeySource="environment")),
            ("gemini", {"status": "SUCCESS", "command": {"data": {}}}),
            ("codex", "Logged in using an API key")]:
            with self.subTest(provider=provider):
                self.assertEqual(self.submit(provider, [auth])["analysis"], "failed")

    def test_no_fallback_when_quota_exhausted_or_model_missing(self):
        for responses in [[usage(0)], [usage(1), "other-model"]]:
            self.assertEqual(self.submit("gemini", responses)["analysis"], "failed")

    def test_invalid_provider_and_option_as_model(self):
        for provider, model in [("claude", "--tools"), ("gemini", "opus"), ("api", "gpt")]:
            self.submit(provider, [], model)

    def test_claude_team_structured_result(self):
        result = dict(subtype="success", is_error=False, structured_output=REPLY,
                      modelUsage={"claude-opus-5-6": {}})
        data = self.submit("claude", [USER, result])
        self.assertEqual(data["analysis_model"], "claude-opus-5-6")
        _, args, content, _ = self.calls[-1]
        self.assertIn("--safe-mode", args)
        self.assertEqual(args[args.index("--tools")+1], "")
        self.assertIn("--no-session-persistence", args)
        self.assertIn("PRIVATE", content)

    def test_google_stream_never_passes_meeting_as_an_argument(self):
        result = dict(event="result", result=dict(status="SUCCESS", structured_output=REPLY))
        data = self.submit("gemini", [usage(1), CLI["gemini"] + "\tNeon",
                                     '{"event":"init"}\n'+json.dumps(result)])
        self.assertEqual(data["items"][0]["quote"], REPLY["items"][0]["text"])
        self.assertEqual(data["items"][0]["evidence"], [1])
        _, args, content, _ = self.calls[-1]
        flags = json.loads(args[args.index("--settings")+1])
        self.assertEqual(flags["modelProvider"], "")
        self.assertIs(flags["useG1Credits"], False)
        self.assertEqual(len(content.splitlines()), 1)
        self.assertIn("PRIVATE\\nsecond line", json.loads(content)["message"]["content"])

    def test_corrupt_reply_fails_closed(self):
        for ids in [[], [True], [0], [-1], [2], ["not a number"]]:
            invalid = dict(REPLY, items=[dict(REPLY["items"][0], evidence=ids)])
            with self.subTest(ids=ids):
                self.assertEqual(self.submit("codex", ["Logged in using ChatGPT", invalid])["analysis"], "failed")

    def test_error_never_contains_prompt_or_cli_logs(self):
        data = self.submit("codex", [("", "Logged in using ChatGPT", 0), ("PRIVATE", "PRIVATE", 1)])
        self.assertEqual(data["analysis"], "failed")


if __name__ == "__main__":
    unittest.main()
