#!/bin/sh
set -e
cd "$(dirname "$0")"
# macOS 27 only honours the hiding allow-list for apps inside /Applications.
APP="${APP:-/Applications/Menubar Manager.app}"
BIN="$APP/Contents/MacOS/MenubarManager"
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/"
cp AppIcon.icns "$APP/Contents/Resources/" # regenerate: see scripts/make-icon.swift
for a in arm64 x86_64; do swiftc -O -target "$a-apple-macos14" src/main.swift -o "$BIN-$a"; done
lipo -create "$BIN-arm64" "$BIN-x86_64" -output "$BIN" && rm "$BIN-arm64" "$BIN-x86_64"
codesign --force --sign - --identifier local.menubar-manager "$APP"
echo "Built $APP"
