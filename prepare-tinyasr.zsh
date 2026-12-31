#!/bin/zsh
# Optional dependency build for maintainers. The app build consumes its output.
set -euo pipefail
umask 077
build_dir=$(mktemp -d "$TMPDIR/tinymeet-asr.XXXXXXXX")
trap 'chmod -R u+w "$build_dir"; rm -r -- "$build_dir"' EXIT
target=${1:-"$HOME/Library/Caches/TinyMeet/tinyasr-c2e03f2-arm64"}
[[ ! -e "$target" && ! -L "$target" ]] || { echo "Đích đã tồn tại $target"; exit 1; }
up="$build_dir/upstream"
git init -q "$up"
git -C "$up" remote add origin https://github.com/dkaraush/tinyasr.git
git -C "$up" sparse-checkout init --no-cone
git -C "$up" sparse-checkout set '/src/' '/include/' '/Cargo.toml' '/LICENSE' '/models/vi.tzf.gz' '/models/silero_vad.onnx.gz'
revision=c2e03f26442ab2e4b9e14c3919a85eede2f86d84
git -C "$up" fetch --depth=1 --filter=blob:none origin "$revision"
[[ $(git -C "$up" rev-parse FETCH_HEAD) == "$revision" ]]
git -C "$up" checkout -q --detach FETCH_HEAD
(cd "$up"; RUSTUP_TOOLCHAIN=stable MACOSX_DEPLOYMENT_TARGET=15.0 cargo build --offline --release --features c-api)
mkdir "$build_dir/lib"
cp "$up/target/release/libtinyasr.a" "$build_dir/lib/"
for f in vi.tzf silero_vad.onnx; do gzip -dc "$up/models/$f.gz" > "$build_dir/lib/$f"; done
mkdir -p "${target:h}"
mv "$build_dir/lib" "$target"
