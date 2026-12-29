#!/bin/bash
# Builds build/Dorak.app for this Mac. Needs the Xcode Command Line Tools only.
set -e; cd "$(dirname "$0")"; A=build/Dorak.app; rm -rf "$A"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
swiftc -swift-version 5 -O -target "$(uname -m)-apple-macosx14.0" -parse-as-library Sources/*.swift -o "$A/Contents/MacOS/Dorak"
cp Resources/* "$A/Contents/Resources/"; cp Info.plist "$A/Contents/"
codesign --force --sign - "$A"; echo "$PWD/$A"
