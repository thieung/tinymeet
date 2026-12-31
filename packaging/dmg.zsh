#!/bin/zsh
# Usage: zsh packaging/dmg.zsh /path/to/TinyMeet\ Blood.app /path/to/output
set -euo pipefail
umask 077
app=${1:A}
out=${2:A}
cd "${0:A:h}/.."
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$app/Contents/Info.plist")
[[ "$version" == 2.0 ]] || { echo "Update INSTALL.txt and the release version together."; exit 1; }
version=2.0.0
volume="TinyMeet $version"
name="TinyMeet-$version-macOS-arm64.dmg"
mkdir -p "$out"
for dest in "$out/$name" "$out/$name.sha256"; do
  [[ ! -e "$dest" && ! -L "$dest" ]] || { echo "Đích đã tồn tại $dest"; exit 1; }
done
work=$(mktemp -d "$TMPDIR/tinymeet-dmg.XXXXXXXX")
trap 'rm -r -- "$work"' EXIT
stage="$work/files"
copy="$stage/TinyMeet Blood.app"
codesign --verify --deep --strict "$app"
mkdir -p "$stage/Local AI"
ditto --norsrc --noextattr "$app" "$copy"
cp packaging/INSTALL.txt "$stage/"
cp install-offline.zsh offline-requirements.txt "$stage/Local AI/"
chmod -R a+rX "$stage"
ln -s /Applications "$stage/Applications"
codesign --verify --deep --strict "$copy"
for bin in "$copy/Contents/MacOS/TinyMeet Blood" "$copy/Contents/Resources/"{tinymeet,recognize,tm-capture,tm-media,tm-voice}; do
  lipo "$bin" -verify_arch arm64
done
hdiutil create -quiet -fs HFS+ -volname "$volume" -format UDZO -srcfolder "$stage" "$work/$name"
hdiutil verify "$work/$name"
(cd "$work"; shasum -a 256 "$name" > "$name.sha256")
mv "$work/$name" "$work/$name.sha256" "$out/"
