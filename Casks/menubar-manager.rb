cask "menubar-manager" do
  version "1.2.0"
  sha256 "c0338ceb2e65e56b00793f2cd103cbe04913b936891fb5ed1d35ba5db54e1073"

  url "https://github.com/donqemal/menubar-manager/releases/download/v#{version}/MenubarManager.dmg"
  name "Menubar Manager"
  desc "Hide menu bar icons with one click"
  homepage "https://github.com/donqemal/menubar-manager"

  depends_on macos: :sonoma

  app "Menubar Manager.app"

  # The app is ad-hoc signed, not notarized, so Gatekeeper would refuse to open the download.
  postflight_steps do
    run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{appdir}}/Menubar Manager.app"]
  end

  zap trash: "~/Library/Preferences/local.menubar-manager.plist"
end
