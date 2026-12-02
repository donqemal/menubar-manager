#!/bin/sh
set -e
cd "$(dirname "$0")"
# macOS 27 only honours the hiding allow-list for apps inside /Applications.
APP="${APP:-/Applications/Toolbar Manager.app}"
BIN="$APP/Contents/MacOS/ToolbarManager"
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/"
cp AppIcon.icns "$APP/Contents/Resources/" # regenerate: see scripts/make-icon.swift
for a in arm64 x86_64; do swiftc -O -target "$a-apple-macos14" Sources/main.swift -o "$BIN-$a"; done
lipo -create "$BIN-arm64" "$BIN-x86_64" -output "$BIN" && rm "$BIN-arm64" "$BIN-x86_64"
codesign --force --sign - --identifier local.toolbar-manager "$APP"
echo "Built $APP"
