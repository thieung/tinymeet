#!/bin/zsh
set -euo pipefail
umask 077
cd "${0:A:h}"
build_dir=$(mktemp -d "$TMPDIR/tinymeet-build.XXXXXXXX")
trap 'chmod -R u+w "$build_dir"; rm -r -- "$build_dir"' EXIT
export BLOOD_CC=${BLOOD_CC:-/opt/homebrew/opt/llvm@20/bin/clang}
export BLOOD_DB=${BLOOD_DB:-"$build_dir/db"}
export BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-"$build_dir/cache"}
blood_bin=${BLOOD_BIN:-"$HOME/.blood/toolchains/v0.0.28/blood"}
if [[ ! -x "$blood_bin" ]]; then
  curl -fsSL --retry 2 https://github.com/anomalyco/blood/releases/download/v0.0.28/blood-0.0.28-macos-arm64.tar.gz -o "$build_dir/compiler.tgz"
  (cd "$build_dir";echo "67037f4b13d6e8eacfd9f320dac2a02f9f6fe393263bed06d02ba281db2d9ee1  compiler.tgz"|shasum -a 256 -c -)
  tar xzf "$build_dir/compiler.tgz" -C "$build_dir"
  blood_bin="$build_dir/blood"
fi
target=${1:-"$HOME/Applications/TinyMeet Blood.app"}
[[ ! -e "$target" && ! -L "$target" ]] || { echo "Đích đã tồn tại, không ghi đè $target"; exit 1; }
app="$build_dir/TinyMeet Blood.app"
r="$app/Contents/Resources"
mkdir -p "$r" "$app/Contents/MacOS"
cp mac/Info.plist "$app/Contents/"
cp assets/*.{css,js,json,py,txt,zsh} *-LICENSE "$r/"
python3 -B -m unittest discover -s tests
node --check assets/bridge.js
node --check assets/media.js
node tests/test_bridge.js
"$blood_bin" pkg fetch
"$blood_bin" check
"$blood_bin" test --engine vm
"$blood_bin" build -o "$r/tinymeet"
swiftc -target arm64-apple-macosx15.0 -swift-version 5 -O mac/*.swift -o "$app/Contents/MacOS/TinyMeet Blood"
# Build from the pinned source even when another TinyMeet is installed.
up="$build_dir/upstream"
git init -q "$up"
git -C "$up" remote add origin https://github.com/dkaraush/tinyasr.git
git -C "$up" sparse-checkout init --no-cone
git -C "$up" sparse-checkout set '/src/' '/include/' '/Cargo.toml' '/LICENSE' '/models/vi.tzf.gz' '/models/silero_vad.onnx.gz'
revision=c2e03f26442ab2e4b9e14c3919a85eede2f86d84
git -C "$up" fetch --depth=1 --filter=blob:none origin "$revision"
[[ $(git -C "$up" rev-parse FETCH_HEAD) == "$revision" ]]
git -C "$up" checkout -q --detach FETCH_HEAD
(cd "$up"; RUSTUP_TOOLCHAIN=stable RUSTFLAGS="-C target-cpu=native" cargo build --offline --release --features c-api)
clang -Wall -Wextra -Werror -O3 -I "$up/include" mac/recognize.c "$up/target/release/libtinyasr.a" -o "$r/recognize"
for f in vi.tzf silero_vad.onnx;do gzip -dc "$up/models/$f.gz" > "$r/$f"; done
for f in "$r/recognize" "$r/tinymeet" "$app";do codesign -f -s - "$f"; done
codesign --verify --deep --strict "$app"
mkdir -p "${target:h}"
mv "$app" "$target"
