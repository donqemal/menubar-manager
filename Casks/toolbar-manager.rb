cask "toolbar-manager" do
  version "1.0.0"
  sha256 "6197e7caae6fd94c246eddc49d51f6924b93ed6ffb04a4ac6b64401480c2b6bf"

  url "https://github.com/donqemal/toolbar-manager/releases/download/v#{version}/ToolbarManager.dmg"
  name "Toolbar Manager"
  desc "Hide menu bar icons with one click"
  homepage "https://github.com/donqemal/toolbar-manager"

  depends_on macos: :sonoma

  app "Toolbar Manager.app"

  # The app is ad-hoc signed, not notarized, so Gatekeeper would refuse to open the download.
  postflight_steps do
    run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{appdir}}/Toolbar Manager.app"]
  end

  zap trash: "~/Library/Preferences/local.toolbar-manager.plist"
end
