#!/bin/zsh
set -euo pipefail
r=${0:A:h}
ff=/opt/homebrew/bin/ffmpeg
[[ -x "$ff" ]] || ff=/usr/local/bin/ffmpeg
flags=()
if [[ -n "$3" ]]; then flags=(-ss "$3" -t 75); fi
"$ff" -nostdin -v error -protocol_whitelist file,pipe "${flags[@]}" -i "$1" -map 0:a:0 -ac 1 -ar 16000 -f f32le - | "$r/recognize" "$r/vi.tzf" "$r/silero_vad.onnx" "$2"
