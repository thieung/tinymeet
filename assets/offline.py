"""Local-only adapters for llama.cpp and VieNeu. No web service or credentials."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

RES = Path(__file__).resolve().parent
BASE = Path.home() / "Library/Application Support/TinyMeet Blood"


def infer(lines, extra="", *, scan=False, verify=False):
    instructions = (RES / ("verify.txt" if verify else "highlights.txt" if scan else "long.txt" if extra else "local.txt")).read_text() + "\n" + extra
    data = "\n".join(lines).replace("<|", "‹|").replace("|>", "|›")
    prompt = ("<|im_start|>system\n" + instructions +
              "<|im_end|>\n<|im_start|>user\n" + data +
              "<|im_end|>\n<|im_start|>assistant\n")
    with tempfile.NamedTemporaryFile(mode="w") as f:
        f.write(prompt)
        f.flush()
        process = subprocess.run([
            "/opt/homebrew/bin/llama-completion", "-m", str(BASE / "qwen.gguf"),
            "--offline", "--no-display-prompt", "--no-conversation", "--no-warmup",
            "--no-escape", "--log-colors", "off", "--simple-io", "-c", "32768", "-n", "448" if scan else "1024" if verify else "4096",
            "--temp", "0", "--seed", "37", "-jf", str(RES / ("highlights.json" if scan or verify else "compact.json" if extra else "schema.json")), "-f", f.name
        ], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=True, timeout=540)
    raw = process.stdout.decode()
    reply, _ = json.JSONDecoder().raw_decode(raw[raw.index("{"):])
    if not reply["summary"].strip():
        raise ValueError("empty response")
    return reply


def verify_assignments(items, rows):
    candidates = [i for i in items if i["kind"] == "action"]
    for pos in range(0, len(candidates), 4):
        group = candidates[pos:pos+4]
        claims = [json.dumps([n, i["text"], i.get("owner"), i.get("due"),
                              [rows[x] for x in i["evidence"]]], ensure_ascii=False)
                  for n, i in enumerate(group, 1)]
        confirmed = infer(claims, verify=True)["ids"]
        for n, item in enumerate(group, 1):
            if n not in confirmed:
                item.update(kind="open", owner=None, due=None, text="Cần xác nhận · " + item["text"])


def words(text):
    return " ".join("".join(c if c.isalnum() else " " for c in text.casefold()).split())


def flag_assigner(items, rows):
    # Mentioned names are not necessarily recipients. Do not read an assignment
    # as settled if the cited speaker describes that person delegating it.
    for item in items:
        if item["kind"] != "action" or not item.get("owner"):
            continue
        owner = words(item["owner"])
        for idx in item["evidence"]:
            line = " " + words(rows[idx]) + " "
            if any(f" {owner} {verb} " in line for verb in
                   ("giao cho", "giao lại", "phân công cho", "chuyển cho", "nhờ bạn")):
                item.update(kind="open", owner=None, due=None,
                            text="Cần kiểm tra người nhận việc · " + item["text"])
                break


def analyze(source):
    lines = Path(source).read_text().splitlines()
    rows = {row[0]: row[2] for row in map(json.loads, lines)}
    if sum(map(len, lines)) <= 12500:
        out = infer(lines)
    else:
        # Use compact turn indexes rather than passing a full set of proposals
        # from each chunk back through a second long completion.
        batches = []
        batch, size = [], 0
        for line in lines:
            if batch and size + len(line) > 15500:
                batches.append(batch)
                batch, size = [], 0
            batch.append(line)
            size += len(line) + 1
        batches.append(batch)
        selected = set()
        for batch in batches:
            digest = infer(batch, scan=True)
            span = {json.loads(line)[0] for line in batch}
            for n in digest["ids"]:
                if n in span:
                    selected.update((n-1,n,n+1))
        # Keep the closing discussion and turns signalling plans or assignments
        # in context even if the first pass focused on a single topic. Only
        # Qwen proposes items. Blood checks anchors, owners and dates.
        selected.update(list(rows)[-30:])
        cues = ("anh em", "mọi người", " sẽ ", "nhờ ", "phân công", "giao cho",
                " cứ ", "tiếp tục", "chốt", "nhớ ", "chịu trách nhiệm", "dự kiến",
                "trước khi", "đầu giờ", "ngày mai", "hôm nay", "hẹn ", "phụ trách")
        remaining = 14500 - sum(len(line) for line in lines if json.loads(line)[0] in selected)
        def priority(line):
            text = " " + json.loads(line)[2].casefold()
            return sum(cue in text for cue in cues)
        for line in sorted(reversed(lines), key=priority, reverse=True):
            n, _, text = json.loads(line)
            if n not in selected and remaining >= len(line) and any(
                    cue in " " + text.casefold() for cue in cues):
                selected.add(n)
                remaining -= len(line)
        brief = []
        brief.extend(line for line in reversed(lines) if json.loads(line)[0] in selected)
        if sum(map(len, brief)) > 45000:
            raise ValueError("too many candidate items to verify")
        out = infer(brief, "Các câu gốc sắp xếp từ mới nhất đến cũ nhất, id cao là cuối buổi. Đọc các câu id cao trước và liệt kê theo thứ tự đó. Không bỏ sót lời hứa và việc có điều kiện ở cuối buổi. Không lập lại một ý thành nhiều việc.")
    valid = []
    for item in out["items"]:
        ids = item["evidence"]
        if not ids or not all(n in rows for n in ids) or not item["text"].strip():
            continue
        item["evidence"] = list(dict.fromkeys(ids))
        valid.append(item)
    if sum(map(len, lines)) > 12500:
        verify_assignments(valid, rows)
    flag_assigner(valid, rows)
    out["items"] = valid
    print(json.dumps(out, ensure_ascii=False), flush=True)


def sentence(s):
    s = " ".join(s.split()).strip(" .!?;")
    return s + "." if s else ""


def script(data):
    if data.get("analysis") != "complete":
        raise ValueError("unverified report")
    items = data["items"]
    actions = [row for row in items if row["kind"] == "action"]
    summary = data.get("summary", "").strip()
    if not summary:
        summary = " ".join(sentence(i["quote"]) for i in items if i["kind"] == "decision")
    # Avoid reading the same assignment twice if it was included in the summary.
    clauses = [s for s in summary.split(". ") if s.strip() and not any(
        sentence(i["quote"]).casefold() == sentence(s).casefold() for i in actions)]
    if clauses:
        yield "Tóm tắt cuộc họp. " + sentence(". ".join(clauses))
    if not actions:
        yield "Em chưa nhận diện được đầu việc nào. Anh kiểm tra lại biên bản nhé."
    for n, item in enumerate(actions, 1):
        text = sentence(item["quote"])
        owner, due = item.get("owner"), item.get("due")
        if owner and owner.casefold() not in text.casefold():
            text += " Người phụ trách là " + sentence(owner)
        if due and due.casefold() not in text.casefold():
            text += " Thời hạn là " + sentence(due)
        yield f"Việc thứ {n}. {text}"


def speak(meeting, folder):
    import contextlib
    import numpy as np
    import soundfile as sf
    from vieneu import Vieneu
    data = json.loads(Path(meeting).read_text())
    with contextlib.redirect_stdout(sys.stderr):
        tts = Vieneu(mode="v3turbo", backend="onnx", device="cpu", precision="fp32", threads=5)
        voice = tts.get_preset_voice("Trúc Ly")
    for index, text in enumerate(script(data)):
        with contextlib.redirect_stdout(sys.stderr):
            audio = tts.infer(text=text, voice=voice, max_chars=175, temperature=0.65)
        if len(audio) < 2400 or not np.isfinite(audio).all():
            raise ValueError("no audio")
        audio = np.concatenate([audio, np.zeros(14400, dtype=np.float32)])
        sf.write(str(Path(folder) / f"{index}.wav"), audio, tts.sample_rate, subtype="PCM_16")
        print(index, flush=True)


if __name__ == "__main__":
    if sys.argv[1] == "analyze":
        analyze(sys.argv[2])
    elif sys.argv[1] == "speak":
        speak(sys.argv[2], sys.argv[3])
    else:
        raise SystemExit(2)
