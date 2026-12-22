#!/bin/bash
# Baut auf einem Mac aus ../e-labor.html die App und die Installationsdatei: mac-app/build.sh
# Ergebnis: mac-app/dist/e-Labor.app und mac-app/dist/e-Labor.dmg
# Mit --selftest entsteht stattdessen nur eine Testfassung der App in mac-app/selftest/.
set -euo pipefail
cd "$(dirname "$0")"
min=12.3 out=dist flags=(-O)
if [[ "${1:-}" == --selftest ]]; then out=selftest flags=(-D SELFTEST); fi
rm -rf "$out"
app="$out/e-Labor.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"

for arch in arm64 x86_64; do
  swiftc "${flags[@]}" -swift-version 5 -target "$arch-apple-macos$min" main.swift selftest.swift -o "$out/bin-$arch"
done
lipo -create "$out"/bin-* -output "$app/Contents/MacOS/e-Labor"
rm "$out"/bin-*

cp ../e-labor.html "$app/Contents/Resources/e-labor.html"
cp Info.plist "$app/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$(date +%Y.%m.%d)" "$app/Contents/Info.plist"

set="$out/AppIcon.iconset"
mkdir "$set"
for s in 16 32 128 256 512; do
  sips -z $s $s icon.png --out "$set/icon_${s}x$s.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) icon.png --out "$set/icon_${s}x$s@2x.png" >/dev/null
done
iconutil -c icns "$set" -o "$app/Contents/Resources/AppIcon.icns"
rm -r "$set"

# Ohne Apple-Entwicklerkonto nur lokal signiert; Apple Silicon verlangt mindestens das.
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [[ $out == selftest ]]; then exit; fi

stage="$out/stage"
mkdir "$stage"
cp -R "$app" "$stage/"
ln -s /Applications "$stage/Programme"
cp "Zuerst lesen.txt" "$stage/"
hdiutil create -volname "e-Labor" -srcfolder "$stage" -fs HFS+ -format UDZO -ov "$out/e-Labor.dmg"
rm -r "$stage"
