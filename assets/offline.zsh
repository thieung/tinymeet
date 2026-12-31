#!/bin/zsh
set -eu
umask 077
base="$HOME/Library/Application Support/TinyMeet Blood"
python="$base/venv/bin/python"
[[ -x "$python" ]] || exit 1
exec /usr/bin/sandbox-exec -p '(version 1)(allow default)(deny network*)' \
  /usr/bin/env -i HOME="$HOME" TMPDIR="${TMPDIR:-/tmp}" PATH=/opt/homebrew/bin:/usr/bin:/bin \
  HF_HOME="$base/hf" HF_HUB_OFFLINE=1 HF_HUB_DISABLE_TELEMETRY=1 TOKENIZERS_PARALLELISM=false \
  "$python" -I -B "${0:A:h}/offline.py" "$@"
