#!/bin/bash
# Remakes docs/*.png from the real app, with made-up sessions in a scratch home folder. Yours are never read.
set -e; cd "$(dirname "$0")/.."; T=$(mktemp -d); trap 'rm -rf "$T"; defaults delete local.dorak.demo 2>/dev/null || true' EXIT
A="$T/Demo.app"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources" "$T/home"
swiftc -swift-version 5 -D TESTING -target "$(uname -m)-apple-macosx14.0" -parse-as-library Sources/*.swift tools/Demo.swift -o "$A/Contents/MacOS/Dorak"
cp Resources/* "$A/Contents/Resources/"; cp Info.plist "$A/Contents/"; plutil -replace CFBundleIdentifier -string local.dorak.demo "$A/Contents/Info.plist"; codesign --force --sign - "$A"
python3 tools/demo_data.py "$T/home" $$
CFFIXED_USER_HOME="$T/home" DORAK_STATE="$T/marks.json" "$A/Contents/MacOS/Dorak" --selftest "$PWD/docs"
