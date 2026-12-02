cask "toolbar-manager" do
  version "1.1.0"
  sha256 "31705cc852d23e55578b60a4ea0fe5ff3b2a1e97de94454e303bf648907ec051"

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
