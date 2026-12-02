#!/bin/sh
# Builds dist/MenubarManager.dmg and points Casks/menubar-manager.rb at it.
# Then: upload the dmg to a GitHub release tagged v<version>, commit and push the cask.
set -e
cd "$(dirname "$0")/.."
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist)
hdiutil detach "/Volumes/Menubar Manager" -force 2>/dev/null || true # the layout script addresses the volume by name
rm -rf dist && APP="dist/dmg/Menubar Manager.app" ./build.sh
ln -s /Applications dist/dmg/Applications # drag-to-install target
mkdir dist/dmg/.background
swift scripts/make-dmg-background.swift dist/bg.png 1
swift scripts/make-dmg-background.swift dist/bg@2x.png 2
tiffutil -cathidpicheck dist/bg.png dist/bg@2x.png -out dist/dmg/.background/background.tiff

# Writable image first so Finder can save the window layout into it, then compress.
hdiutil create -volname "Menubar Manager" -srcfolder dist/dmg -format UDRW -ov dist/rw.dmg
DEV=$(hdiutil attach -readwrite -noverify -noautoopen dist/rw.dmg | awk '/Apple_HFS|APFS/ {print $1; exit}')
# Icon centers must match scripts/make-dmg-background.swift. Needs Automation access to Finder.
osascript <<'OSA'
tell application "Finder" to tell disk "Menubar Manager"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set bounds of container window to {200, 120, 840, 520}
    set opts to icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 112
    set text size of opts to 13
    set background picture of opts to (POSIX file "/Volumes/Menubar Manager/.background/background.tiff" as alias)
    set position of item "Menubar Manager.app" to {160, 190}
    set position of item "Applications" to {480, 190}
    update without registering applications
    delay 1
    close
end tell
OSA
sync
hdiutil detach "$DEV"
hdiutil convert dist/rw.dmg -format UDZO -imagekey zlib-level=9 -ov -o dist/MenubarManager.dmg
rm dist/rw.dmg dist/bg.png dist/bg@2x.png

SHA=$(shasum -a 256 dist/MenubarManager.dmg | cut -d' ' -f1)
sed -i '' -e "s/version \".*\"/version \"$VERSION\"/" -e "s/sha256 \".*\"/sha256 \"$SHA\"/" Casks/menubar-manager.rb
echo "dist/MenubarManager.dmg  v$VERSION  sha256 $SHA"
