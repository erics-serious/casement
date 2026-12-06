<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="Casement icon">
</p>

<h1 align="center">Casement</h1>

<p align="center">
  <b>Windows-style window snapping and switching for macOS.</b><br>
  Drag a window to a screen edge to snap it, use the keyboard to tile it, and switch between windows the way you do on a PC.<br>
  A tiny, native menu bar app. No administrator password, no background services, no telemetry.
</p>

<p align="center">
  <a href="https://github.com/erics-serious/casement/releases/latest">Download</a> ·
  <a href="#install">Install</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#build-from-source">Build</a>
</p>

---

## Features

Casement brings the window management behaviour of Windows 10 and 11 to the Mac:

| Windows behaviour | Casement |
|---|---|
| **Drag to an edge** to snap a window to half the screen | Drag a window's title bar to the left or right edge |
| **Drag to the top** to maximize | Drag to the top edge |
| **Drag to a corner** for a quarter of the screen | Drag to any of the four corners |
| **Snap preview** while dragging | A translucent preview shows where the window will land |
| **Drag a snapped window away** to get its old size back | Same: the window returns to the size it had before snapping |
| **Snap Assist**: after snapping, pick a window for the other half | Same: click a window in the panel, or press Esc / click elsewhere to skip |
| **Win + ← / →** | **⌃⌥ ← / →**: snap left or right; again moves to the next display; the other way restores |
| **Win + ↑** | **⌃⌥ ↑**: maximize, or top quarter when the window is on a half |
| **Win + ↓** | **⌃⌥ ↓**: restore a maximized window, bottom quarter from a half, otherwise minimize |
| **Win + Shift + ← / →** | **⌃⌥⇧ ← / →**: move the window to the previous / next display |
| **Alt + Tab** (windows, not apps) | **⌥ Tab**: hold ⌥, press Tab to cycle, release to switch. ⇧ goes backwards, Esc cancels. A quick tap jumps straight back to the previous window. Minimized windows are included |

The modifier for the snap shortcuts can be changed to **⌃⌘** or **⌥⌘**, and the switcher can take over **⌘ Tab** instead of **⌥ Tab**. Every feature can be turned off from the menu bar icon.

### Lightweight by design

- Native Swift and AppKit, a single small universal binary (Apple silicon and Intel).
- No daemon, no helper tool, no kernel extension, no network access.
- Idle CPU use is zero: it only reacts to mouse drags and its own shortcuts.
- The only permission it needs is **Accessibility**, which every window manager on macOS needs to move other apps' windows. It does **not** need Screen Recording.

## Requirements

- macOS 13 Ventura or later, including macOS 15 Sequoia and macOS 26.
- Apple silicon or Intel.

## Install

### Option 1: one-line install (no password, recommended)

Open **Terminal** and paste:

```bash
curl -fsSL https://raw.githubusercontent.com/erics-serious/casement/main/scripts/install.sh | bash
```

This downloads the latest release into `~/Applications` (your own Applications folder), so it never asks for an administrator password, and starts it.

### Option 2: download the app

1. Download `Casement.dmg` (or `Casement.zip`) from the [latest release](https://github.com/erics-serious/casement/releases/latest).
2. Drag **Casement** into **Applications** (or into `~/Applications` if you are not an administrator).
3. Casement is open source and not notarized by Apple, so the first launch is blocked by Gatekeeper. Either:
   - open **System Settings › Privacy & Security**, scroll down and click **Open Anyway**, or
   - run once in Terminal: `xattr -dr com.apple.quarantine /Applications/Casement.app`

### First launch

Casement lives in the menu bar (the icon with a half and two quarters). On first launch macOS asks you to allow it in **System Settings › Privacy & Security › Accessibility**. Turn on **Casement**, and it starts working straight away, with no restart.

> Casement itself never asks for your password. macOS may ask you to confirm with Touch ID or your login password when you switch on an Accessibility permission: that prompt comes from System Settings, not from the app, and is the same for every app of this kind.

### Recommended macOS setting

macOS 15 and later have their own basic tiling, which also reacts when a window is dragged to an edge. To avoid two previews at once, turn it off in **System Settings › Desktop & Dock › Windows**: disable **Drag windows to screen edges to tile** (and, if you like, **Drag windows to menu bar to fill screen**).

### Start at login

Choose **Launch at Login** in the menu bar menu.

### Updating

Run the install command again, or replace the app with the new one. Because the app is not signed with a paid Apple developer certificate, macOS may treat each new version as a different app: if the shortcuts stop working after an update, remove Casement from the Accessibility list (the **–** button) and add it again.

### Uninstall

Quit Casement from its menu, delete `Casement.app`, and remove it from the Accessibility list.

## How it works

| File | Role |
|---|---|
| `DragSnapper.swift` | Watches mouse drags (passive global monitor), detects when a window is being moved, shows the preview and snaps on release |
| `WindowManager.swift` | Snap/restore logic and the Windows-key-style state machine for the arrow shortcuts; remembers each window's size before snapping |
| `KeyboardTap.swift` | A keyboard event tap for the shortcuts (Carbon hot keys can no longer use Option alone since macOS 15) |
| `WindowSwitcher.swift` | The Alt+Tab-style window switcher |
| `SnapAssist.swift` | The "pick a window for the other half" panel |
| `WindowList.swift` | Lists windows of all apps in most-recently-used order, through the Accessibility API |
| `Accessibility.swift` | Thin wrapper over the macOS Accessibility (AX) API |
| `SnapOverlay.swift`, `TileView.swift` | The preview rectangle and the window tiles |

Window positions are read and changed through the public Accessibility API. The only private call is `_AXUIElementGetWindow`, which maps a window to its system ID and is used by most window managers.

## Build from source

You need a Mac with Xcode or the Command Line Tools (Swift 5.9 or later).

```bash
git clone https://github.com/erics-serious/casement.git
cd casement
scripts/build-app.sh            # builds build/Casement.app, .zip and .dmg
open build/Casement.app
```

For quick iterations, `swift build` and `swift run` also work (the binary then runs without the app bundle, so the Accessibility permission is attached to your terminal).

Every push is built by GitHub Actions on a macOS runner; pushing a tag such as `v1.0.1` publishes a release with the `.zip` and `.dmg`.

## Limitations

- Windows in native full screen, and apps that refuse to be resized (some fixed-size dialogs), are left alone or only moved.
- The switcher lists windows on the current Space (desktop), like the Windows switcher lists windows of the current virtual desktop.
- The switcher shows app icons rather than live window thumbnails, so it does not need the Screen Recording permission.

## Contributing

Issues and pull requests are welcome. Please keep the app small: no third-party dependencies, plain AppKit, and comments in English.

## License

[MIT](LICENSE). Casement is an independent project and is not affiliated with Microsoft or Apple. "Windows" is a trademark of Microsoft Corporation, used here only to describe the behaviour the app reproduces.
