# WinTab

WinTab is a lightweight macOS menu bar app that brings a Windows-like app/window
switching workflow to Mac.

It focuses on one thing first: fast `Command+Tab` window switching without
window thumbnails, screen recording, or heavy background polling.

## What It Does

- Switch windows with a Windows-style flow:
  - Hold `Command`
  - Press `Tab` to move forward
  - Press `Shift+Tab` to move backward
  - Release `Command` to switch
  - Press `Esc` to cancel
- Shows a compact horizontal switcher bar with app icons and names.
- Supports switching to visible, minimized, and hidden app windows.
- Provides a searchable blacklist so selected apps can be excluded from the
  switcher.
- Runs as a small menu bar app.
- Requires Accessibility permission only.

## Optional Features

These features are off by default and can be enabled from `设置...` in the menu
bar:

- Chrome tab-strip right click: right-click in the Chrome tab strip to close the
  active tab.
- Dock click toggle: click the current foreground app's Dock icon to hide or
  minimize it.
- Dock toggle mode: choose between `隐藏应用` and `最小化窗口`.
- Debug logging for troubleshooting.

WinTab does not use screenshots, window thumbnails, screen recording, Dock hover
previews, or continuous full-window polling.

## Install

Download the release zip, unzip it, and move `WinTab.app` to `/Applications`.

On first launch, allow WinTab in:

```text
System Settings -> Privacy & Security -> Accessibility
```

This permission is required for keyboard interception and window focus control.

## Build Locally

```bash
cd WinTab
./script/build_and_run.sh
```

Verify launch:

```bash
./script/build_and_run.sh --verify
```

Create a release zip:

```bash
./script/build_and_run.sh --package
```

The package is written to:

```text
release/WinTab-0.1.0-macOS.zip
```

## Requirements

- macOS 14 or later
- Apple Silicon Mac
- Xcode / Swift toolchain for local builds

## Notes

The current local build is ad-hoc signed and not notarized. If you distribute it
publicly, macOS may show a Gatekeeper warning until the app is signed with an
Apple Developer ID and notarized.

## Logo

The logo source is in:

```text
Design/WinTabLogo.svg
```

The runtime status bar icon uses the same three-tab switch mark as a monochrome
template image.
