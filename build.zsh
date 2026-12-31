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
asr_dir=${TINYASR_DIR:-"$HOME/Library/Caches/TinyMeet/tinyasr-c2e03f2-arm64"}
asr_dir=${asr_dir:A}
[[ -f "$asr_dir/libtinyasr.a" ]] || { echo "Thiếu thư viện TinyASR. Xem README để chuẩn bị TINYASR_DIR."; exit 1; }
(cd "$asr_dir"; shasum -a 256 -c - <<'SUMS'
6c4f2ad58ad6444bae8c636c98d0ed6ef8305f266bac5769d948dcb366ade31f  vi.tzf
f6f4407b41e05e277e7f5cfd9b9ae957b1dfe763c6076a934734c0b448e09b31  silero_vad.onnx
SUMS
)
python_lib=/opt/homebrew/opt/python@3.12/Frameworks/Python.framework/Versions/3.12/lib/libpython3.12.dylib
[[ -f "$python_lib" ]] || { echo "Cần python@3.12 cho VieNeu."; exit 1; }
export BLOOD_CPU=generic
app="$build_dir/TinyMeet Blood.app"
r="$app/Contents/Resources"
mkdir -p "$r" "$app/Contents/MacOS"
cp mac/Info.plist "$app/Contents/"
cp assets/*.{css,js,json,txt} *-LICENSE "$r/"
node --check assets/bridge.js
node --check assets/media.js
"$blood_bin" pkg fetch
"$blood_bin" check
"$blood_bin" test --engine vm
"$blood_bin" build -o "$r/tinymeet"
function build_native {
  local module=$1 dest=$2
  local src="$build_dir/$module"
  mkdir -p "$src/vendor/lib"
  cp native/"$module"/*.blood "$src/"
  if [[ -f native/"$module"/package.lock ]]; then
    cp native/"$module"/package.lock "$src/"
  fi
  if [[ $module == asr ]]; then
    cp "$asr_dir/libtinyasr.a" "$src/vendor/lib/"
  elif [[ $module == voice ]]; then
    cp -L "$python_lib" "$src/vendor/lib/libpython3.12.dylib"
  fi
  (cd "$src"
    export BLOOD_DB="$build_dir/$module-db"
    if [[ -f package.lock ]]; then "$blood_bin" pkg fetch; fi
    "$blood_bin" check main.blood
    "$blood_bin" build -o "$dest")
}
build_native asr "$r/recognize"
build_native media "$r/tm-media"
build_native voice "$r/tm-voice"
# A second launcher loads the private, relocatable CPython downloaded by the app.
cp "$r/tm-voice" "$r/tm-voice-portable"
install_name_tool -change /opt/homebrew/opt/python@3.12/Frameworks/Python.framework/Versions/3.12/Python \
  '@loader_path/python/lib/libpython3.12.dylib' "$r/tm-voice-portable"
otool -L "$r/tm-voice-portable" | grep -F '@loader_path/python/lib/libpython3.12.dylib'
build_native setup "$r/tm-setup"
build_native capture "$r/tm-capture"
build_native desktop "$app/Contents/MacOS/TinyMeet Blood"
cp "$asr_dir"/{vi.tzf,silero_vad.onnx} "$r/"
for f in "$r"/{tm-capture,tm-media,tm-voice,tm-voice-portable,tm-setup,recognize,tinymeet} "$app"; do codesign -f -s - "$f"; done
codesign --verify --deep --strict "$app"
node tests/test_bridge.js "$app/Contents/MacOS/TinyMeet Blood"
TINYMEET_TEST_RES="$r" python3 -B -m unittest discover -s tests
"$app/Contents/MacOS/TinyMeet Blood" --smoke "$r"
mkdir -p "${target:h}"
mv "$app" "$target"
