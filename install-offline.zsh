#!/bin/zsh
set -euo pipefail
umask 077
cd "${0:A:h}"
base="$HOME/Library/Application Support/TinyMeet Blood"
[[ -x /opt/homebrew/bin/llama-completion ]] || { echo "Cần llama.cpp trong /opt/homebrew/bin."; exit 1; }
mkdir -p "$base"
work=$(mktemp -d "$TMPDIR/tinymeet-install.XXXXXXXX")
trap 'rm -r -- "$work"' EXIT
py="$base/venv/bin/python"
[[ -x "$py" ]] || uv venv --python /opt/homebrew/opt/python@3.12/bin/python3.12 "$base/venv"
uv pip install --python "$py" --no-deps -r offline-requirements.txt
sha=3605803b982cb64aead44f6c1b2ae36e3acdb41d8e46c8a94c6533bc4c67e597
if [[ ! -f "$base/qwen.gguf" ]]; then
  curl -fLsS --retry 3 https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF/resolve/a06e946bb6b655725eafa393f4a9745d460374c9/Qwen3-4B-Instruct-2507-Q4_K_M.gguf -o "$work/qwen.gguf"
  echo "$sha  $work/qwen.gguf" | shasum -a 256 -c -
  mv "$work/qwen.gguf" "$base/qwen.gguf"
else
  echo "$sha  $base/qwen.gguf" | shasum -a 256 -c -
fi
export HF_HOME="$base/hf" HF_HUB_DISABLE_IMPLICIT_TOKEN=1 HF_HUB_DISABLE_XET=1 HF_HUB_DISABLE_TELEMETRY=1
"$py" -I -B - <<'PY'
from pathlib import Path
from huggingface_hub import hf_hub_download
from vieneu._v3_turbo_engine.onnx_runtime_lite import _GRAPH_FILES, _CODEC_FILES
for repo, rev, names in [
    ("pnnbao-ump/VieNeu-TTS-v3-Turbo", "b5daee790bf7f94da74232259b4d8388dd2b80a7",
     ["config.json", "denoiser.onnx"] + ["onnx_update/" + n for n in _GRAPH_FILES]),
    ("OpenMOSS-Team/MOSS-Audio-Tokenizer-Nano-ONNX",
     "ceff0d0749bfb3fa2d61149794ec6feef0d1e1ae", _CODEC_FILES)
]:
    for name in names:
        file = Path(hf_hub_download(repo, name, revision=rev, token=False))
    refs = file.parents[2 if "/" not in name else 3] / "refs"
    refs.mkdir(exist_ok=True)
    (refs / "main").write_text(rev)
PY
