# Menubar Manager

A tiny, native macOS menu bar app that hides your menu bar clutter with a single click.

<p>
  <img src="docs/menubar.png" alt="A tidy menu bar with Menubar Manager" width="600">
</p>

## Install

```sh
brew tap donqemal/menubar-manager https://github.com/donqemal/menubar-manager
brew trust donqemal/menubar-manager
brew install --cask menubar-manager
```

Or download `MenubarManager.dmg` from [Releases](https://github.com/donqemal/menubar-manager/releases) and drag the app into **Applications**. It must live in `/Applications` to hide icons. The app is not notarized, so on first launch macOS will block it. Allow it under **System Settings → Privacy & Security → Open Anyway**, or run:

```sh
xattr -dr com.apple.quarantine "/Applications/Menubar Manager.app"
```

> **Note:** On macOS 27, hiding relies on a private macOS API. A future macOS update may break it. If that happens, hiding stops working and the failure is logged.


## Features

- **One-click hiding.** Left-click the toolbar icon to hide icons, then click again to bring them back.
- **Three hiding modes:**
  - **Icons left of the icon**: hide only the icons placed to the left of the Menubar Manager icon. ⌘-drag it next to Control Center to keep just Control Center and the clock.
  - **Everything**: hide every icon, including the clock.
  - **Everything except clock**: keep only the clock and date visible.
- **28 icons to choose from** for the toolbar button: shapes, weather, animals and more.
- **Icon style:** filled while hidden and outlined while shown, the reverse, always filled, or always outlined.
- **Everything is local.** No login, no network, no tracking.
- **Lightweight.** A single Swift file with no dependencies. It runs as a menu bar app with no Dock icon.

<p>
  <img src="docs/settings.png" alt="Menubar Manager settings panel" width="360">
</p>

## Usage

| Action | Result |
| --- | --- |
| Left-click the icon | Hide or show menu bar icons |
| Right-click (or ⌃-click) the icon | Open the settings panel |
| `Esc` or click outside | Close the settings panel |

## Requirements

- macOS 14 or later (developed and tested on macOS 27)
- **Accessibility** permission, which is needed to see where icons sit in the menu bar. The app asks for it on first use. You can also grant it in **System Settings → Privacy & Security → Accessibility**.

## Support

If you find Menubar Manager useful, you can [buy me a coffee ☕](https://buymeacoffee.com/donqe).

---

Developed with ♥ by donqe
