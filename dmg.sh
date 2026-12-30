#!/bin/bash
# Builds out/Dorak.dmg for Intel and Apple silicon.
set -e; cd "$(dirname "$0")"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; A="$T/dmg/Dorak.app"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources" out
for a in x86_64 arm64; do swiftc -swift-version 5 -O -target $a-apple-macosx14.0 -file-prefix-map "$PWD"=. -parse-as-library Sources/*.swift -o "$T/$a"; done
lipo -create "$T/x86_64" "$T/arm64" -output "$A/Contents/MacOS/Dorak"; strip -x "$A/Contents/MacOS/Dorak"
cp Resources/* "$A/Contents/Resources/"; cp Info.plist "$A/Contents/"
codesign --force --sign - "$A"; codesign --verify --strict "$A"
ln -s /Applications "$T/dmg/Applications"; cp docs/install.txt "$T/dmg/اقرأني أولًا - Read me first.txt"
rm -f out/Dorak.dmg; hdiutil create -quiet -volname "دورك" -srcfolder "$T/dmg" -format UDZO out/Dorak.dmg; ls -l out
