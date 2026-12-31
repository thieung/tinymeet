"""Run one subscription CLI in a private scratch directory. Never forward CLI logs."""
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
PROGRAMS = {"codex": "codex", "claude": "claude", "gemini": "agy"}
LOGIN = {"codex": "Đăng nhập ChatGPT bằng codex login.",
         "claude": "Đăng nhập gói Claude bằng claude auth login.",
         "gemini": "Đăng nhập Google bằng agy login và kiểm tra agy usage."}
GOOGLE = ["--no-server", "--settings", json.dumps({
    "useG1Credits": False, "modelProvider": "", "toolPermission": "strict",
    "allowNonWorkspaceAccess": False,
    "permissions": {"deny": [tool + "(*)" for tool in
                             ("read_file", "write_file", "command", "read_url", "execute_url", "mcp")]}
})]
CLAUDE = ["--safe-mode", "--setting-sources", ""]


class Refused(Exception):
    pass


def environment():
    # Positive list: do not propagate API keys, API endpoints or shell hooks.
    env = {k: os.environ[k] for k in ("HOME", "TMPDIR", "USER", "LOGNAME") if k in os.environ}
    env.update(LANG="en_US.UTF-8", PATH=str(Path.home() / ".local/bin") +
               ":/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin")
    return env


def run(args, prompt=None, timeout=600):
    with subprocess.Popen(args, env=environment(), text=True, encoding="utf-8",
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          start_new_session=True) as proc:
        try:
            out, err = proc.communicate(prompt, timeout=timeout)
        except subprocess.TimeoutExpired:
            try:
                os.killpg(proc.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            proc.communicate()
            raise Refused("CLI quá thời gian chờ.")
        return proc.returncode, out, err


def preflight(provider, tool, model):
    login = LOGIN[provider]
    if provider == "codex":
        status, out, err = run([tool, "login", "status"], timeout=20)
        if status or "Logged in using ChatGPT" not in (out + err).splitlines():
            raise Refused(login)
    elif provider == "claude":
        status, out, _ = run([tool, *CLAUDE, "auth", "status", "--json"], timeout=20)
        user = {} if status else json.loads(out)
        if (not user.get("loggedIn") or user.get("authMethod") != "claude.ai"
                or user.get("apiProvider") != "firstParty" or user.get("apiKeySource")
                or user.get("subscriptionType") not in ("pro", "max", "team", "enterprise", "ultra")):
            raise Refused(login)
    else:
        status, out, _ = run([tool, *GOOGLE, "usage", "--json"], timeout=45)
        report = {} if status else json.loads(out)
        groups = report.get("command", {}).get("data", {}).get("groups", [])
        buckets = [b for g in groups for b in g.get("buckets", [])
                   if b.get("id", "").startswith("gemini-")]
        if report.get("status") != "SUCCESS" or not buckets:
            raise Refused(login)
        if any(b.get("remaining_fraction", 0) <= 0 for b in buckets):
            raise Refused("Đã hết hạn mức Gemini. Kiểm tra agy usage.")
        status, out, _ = run([tool, *GOOGLE, "models"], timeout=45)
        if status or model not in [s.split()[0] for s in out.splitlines() if s.strip()]:
            raise Refused("Tài khoản chưa có model này. Kiểm tra agy models.")


def validate(reply):
    if not isinstance(reply, dict) or not isinstance(reply.get("summary"), str) or not reply["summary"].strip():
        raise ValueError("summary")
    if not isinstance(reply.get("items"), list):
        raise ValueError("items")
    for row in reply["items"]:
        if not isinstance(row, dict) or row.get("kind") not in ("action", "decision", "open"):
            raise ValueError("kind")
        if not all(isinstance(row.get(key), str) for key in ("text", "anchor")):
            raise ValueError("text")
        if not all(key in row and isinstance(row[key], (str, type(None))) for key in ("owner", "due")):
            raise ValueError("owner")
        ids = row.get("evidence")
        if not isinstance(ids, list) or not ids or any(type(n) is not int or n < 1 for n in ids):
            raise ValueError("evidence")
    return {"summary": reply["summary"], "items": reply["items"]}


def submit(provider, model, prompt):
    catalog = json.loads((ROOT / "providers.json").read_text())
    if provider not in PROGRAMS or not any(p["id"] == provider and model in p["models"] for p in catalog):
        raise Refused("Model không hợp lệ.")
    tool = shutil.which(PROGRAMS[provider], path=environment()["PATH"])
    if not tool:
        raise Refused("Không tìm thấy " + PROGRAMS[provider] + " trong ~/.local/bin hoặc Homebrew.")
    preflight(provider, tool, model)
    schema = ROOT / "schema.json"
    if provider == "codex":
        args = [tool, "exec", "--model", model, "--ephemeral", "--ignore-user-config",
                "--skip-git-repo-check", "--sandbox", "read-only", "--no-subagents",
                "--no-read-memories", "--web-search", "disabled", "--effort", "medium",
                "--output-schema", str(schema), "-o", "answer"]
        for name in ("shell_tool", "unified_exec", "apps", "plugins", "hooks"):
            args.extend(("--disable", name))
        args.append("-")
    elif provider == "claude":
        args = [tool, "-p", *CLAUDE, "--tools", "", "--strict-mcp-config",
                "--disable-slash-commands", "--permission-mode", "dontAsk",
                "--no-session-persistence", "--no-chrome", "--model", model,
                "--output-format", "json", "--json-schema", schema.read_text()]
    else:
        args = [tool, *GOOGLE, "--disable-slash-commands", "--model", model,
                "--input-format", "stream-json", "--output-format", "stream-json",
                "--json-schema", str(schema)]
        prompt = json.dumps({"event": "user", "message": {"content": prompt}}, ensure_ascii=False) + "\n"
    code, out, err = run(args, prompt)
    if code:
        if any(term in (out + err).lower() for term in ("quota", "rate limit", "usage limit", "capacity")):
            raise Refused("Kiểm tra hạn mức hoặc thử lại sau.")
        raise Refused("CLI dừng trước khi có kết quả. Kiểm tra model và phiên đăng nhập.")
    actual = model
    if provider == "codex":
        reply = json.loads(Path("answer").read_text())
    else:
        if provider == "gemini":
            events = [json.loads(line) for line in out.splitlines() if line.strip()]
            results = [e["result"] for e in events if e.get("event") == "result"]
            if len(results) != 1 or results[0].get("status") != "SUCCESS":
                raise Refused("Gemini không hoàn tất yêu cầu.")
            data = results[0]
        else:
            data = json.loads(out)
            if data.get("is_error") or data.get("subtype") != "success":
                raise Refused("Claude không hoàn tất yêu cầu.")
            reported = [k for k in data.get("modelUsage", {}) if re.fullmatch(r"claude-[a-z0-9.-]+", k)]
            if len(reported) == 1:
                actual = reported[0]
        reply = data.get("structured_output")
        if isinstance(reply, str):
            reply = json.loads(reply)
    return dict(validate(reply), resolved_model=actual)


def main():
    provider, model = sys.argv[1:]
    try:
        print(json.dumps(submit(provider, model, Path("request").read_text()), ensure_ascii=False))
    except Refused as problem:
        Path("failure").write_text(str(problem))
        return 1
    except (OSError, ValueError, TypeError, KeyError, AttributeError):
        Path("failure").write_text("Không xác minh được đăng nhập hoặc kết quả có cấu trúc của CLI.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
