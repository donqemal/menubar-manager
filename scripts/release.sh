#!/bin/sh
# Builds dist/ToolbarManager.dmg and points Casks/toolbar-manager.rb at it.
# Then: upload the dmg to a GitHub release tagged v<version>, commit and push the cask.
set -e
cd "$(dirname "$0")/.."
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist)
rm -rf dist && APP="dist/dmg/Toolbar Manager.app" ./build.sh
ln -s /Applications dist/dmg/Applications # drag-to-install target
hdiutil create -volname "Toolbar Manager" -srcfolder dist/dmg -format UDZO -ov dist/ToolbarManager.dmg
SHA=$(shasum -a 256 dist/ToolbarManager.dmg | cut -d' ' -f1)
sed -i '' -e "s/version \".*\"/version \"$VERSION\"/" -e "s/sha256 \".*\"/sha256 \"$SHA\"/" Casks/toolbar-manager.rb
echo "dist/ToolbarManager.dmg  v$VERSION  sha256 $SHA"
