"""Offline tests. No live logins, meeting data or providers needed."""
import json
import os
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "assets"))
import subscriptions as api

REPLY = {"summary": "Đã hẹn.", "items": [
    {"kind": "action", "text": "Gửi thư", "anchor": "Lan gửi", "owner": "Lan",
     "due": None, "evidence": [1]}]}
CLI = {"codex": "gpt-6.3-astra", "claude": "opus", "gemini": "gemini-4-neon-high"}


def fake_usage(remaining):
    data = {"groups": [{"buckets": [{"id": "gemini-weekly", "remaining_fraction": remaining}]}]}
    return json.dumps({"status": "SUCCESS", "command": {"data": data}})


class TestAccounts(unittest.TestCase):
    def test_never_inherit_auth_overrides(self):
        names = ["OPENAI_API_KEY", "CODEX_API_KEY", "GEMINI_API_KEY", "GOOGLE_API_KEY",
                 "ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "ANTHROPIC_BASE_URL",
                 "GOOGLE_APPLICATION_CREDENTIALS", "CLAUDE_CODE_USE_VERTEX", "PYTHONPATH",
                 "CODEX_HOME", "CLAUDE_CONFIG_DIR", "BASH_ENV", "NODE_OPTIONS"]
        with patch.dict(os.environ, dict.fromkeys(names, "not-a-real-credential")):
            self.assertFalse(set(api.environment()).intersection(names))

    def test_reject_other_logins_before_submission(self):
        for provider, auth in [
            ("claude", {"loggedIn": True, "authMethod": "api_key"}),
            ("claude", {"loggedIn": True, "authMethod": "claude.ai", "subscriptionType": "team",
                        "apiProvider": "firstParty", "apiKeySource": "environment"}),
            ("gemini", {"status": "SUCCESS", "command": {"data": {}}}),
            ("codex", "Logged in using an API key")]:
            with self.subTest(provider=provider), patch.object(api.shutil, "which", return_value="cli"), \
                 patch.object(api, "run", return_value=(0, json.dumps(auth), "")) as run:
                with self.assertRaises(api.Refused):
                    api.submit(provider, CLI[provider], "PRIVATE")
                self.assertEqual(run.call_count, 1)
                self.assertNotIn("PRIVATE", str(run.call_args))

    def test_no_fallback_when_quota_exhausted_or_model_missing(self):
        for limit in [0, 1]:
            with patch.object(api, "run", side_effect=[
                (0, fake_usage(limit), ""), (0, "other-model", "")]) as run:
                with self.assertRaises(api.Refused):
                    api.preflight("gemini", "agy", CLI["gemini"])
                self.assertEqual(run.call_count, 1 + limit)

    def test_invalid_provider_and_option_as_model(self):
        with patch.object(api, "run") as run:
            for pair in [("claude", "--tools"), ("gemini", "opus"), ("api", "gpt")]:
                with self.assertRaises(api.Refused):
                    api.submit(*pair, "PRIVATE")
            run.assert_not_called()

    @patch.object(api.shutil, "which", return_value="cli")
    def test_claude_team_structured_result(self, _):
        user = dict(loggedIn=True, authMethod="claude.ai", subscriptionType="team",
                    apiProvider="firstParty")
        data = dict(subtype="success", is_error=False, structured_output=REPLY,
                    modelUsage={"claude-opus-5-6": {}})
        with patch.object(api, "run", side_effect=[
            (0, json.dumps(user), ""), (0, json.dumps(data), "")]) as run:
            reply = api.submit("claude", "opus", "PRIVATE")
            self.assertEqual(reply["resolved_model"], "claude-opus-5-6")
            args, content = run.call_args.args
            self.assertIn("--safe-mode", args)
            self.assertEqual(args[args.index("--tools")+1], "")
            self.assertIn("--no-session-persistence", args)
            self.assertNotIn(content, args)
            self.assertEqual(content, "PRIVATE")

    @patch.object(api.shutil, "which", return_value="agy")
    def test_google_stream_never_passes_meeting_as_an_argument(self, _):
        result = dict(event="result", result=dict(status="SUCCESS", structured_output=REPLY))
        with patch.object(api, "run", side_effect=[
            (0, fake_usage(1), ""), (0, CLI["gemini"] + "\tNeon", ""),
            (0, '{"event":"init"}\n'+json.dumps(result), "")]) as run:
            reply = api.submit("gemini", CLI["gemini"], "PRIVATE\nsecond line")
            self.assertEqual(reply["items"], REPLY["items"])
            args, content = run.call_args.args
            flags = json.loads(args[args.index("--settings")+1])
            self.assertEqual(flags["modelProvider"], "")
            self.assertIs(flags["useG1Credits"], False)
            self.assertNotIn("PRIVATE", " ".join(args))
            self.assertEqual(len(content.splitlines()), 1)
            self.assertEqual(json.loads(content)["message"]["content"], "PRIVATE\nsecond line")

    def test_corrupt_reply_fails_closed(self):
        for ids in [[], [True], [0], ["not a number"]]:
            with self.assertRaises(ValueError):
                api.validate(dict(REPLY, items=[dict(REPLY["items"][0], evidence=ids)]))

    def test_error_never_contains_prompt_or_cli_logs(self):
        with patch.object(api.shutil, "which", return_value="cli"), patch.object(
                api, "run", side_effect=[(0, "", "Logged in using ChatGPT\n"),
                                         (1, "PRIVATE", "PRIVATE")]) as run:
            with self.assertRaises(api.Refused) as ctx:
                api.submit("codex", CLI["codex"], "PRIVATE")
            self.assertNotIn("PRIVATE", str(ctx.exception))
            self.assertEqual(run.call_count, 2)


if __name__ == "__main__":
    unittest.main()
