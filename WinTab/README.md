# WinTab

WinTab is a lightweight macOS window switcher for a Windows-like `Command+Tab`
workflow:

- Hold `Command`, press `Tab` to move forward.
- Hold `Command`, press `Shift+Tab` to move backward.
- Release `Command` to switch to the selected window.
- Press `Esc` while the switcher is open to cancel.

It is a standalone macOS menu bar app. The app is intentionally lightweight: no
window thumbnails, no screen recording permission, and no continuous window
polling.

## Run

```bash
./script/build_and_run.sh
```

Use `./script/build_and_run.sh --verify` to build, launch, and confirm the app
process is running.

## Package

```bash
./script/build_and_run.sh --package
```

This creates:

```text
release/WinTab-0.1.0-macOS.zip
```

The package contains `WinTab.app` with a generated `.icns` app icon and local
ad-hoc signature.

## Permissions

WinTab requires macOS Accessibility permission so it can intercept
`Command+Tab` and focus the selected window. When first launched, allow WinTab in:

System Settings -> Privacy & Security -> Accessibility

The app is ad-hoc signed for local use, so rebuilding may require confirming the
permission again.

## Blacklist

Open the WinTab menu bar icon and choose `设置...` to hide specific apps from the
switcher. The app list is searchable and includes regular foreground apps first,
then accessory/background apps. The blacklist is stored by bundle identifier when
available, with app name fallback for apps that do not expose one.

## Extra Features

The settings window also includes two optional features. They are off by default
to avoid changing system behavior unexpectedly:

- Chrome tab strip right-click closes the active tab when the pointer is in the
  Chrome tab strip.
- Dock icon click toggles app visibility. The mode can be `隐藏应用` or
  `最小化窗口`.

Neither feature uses screenshots, window thumbnails, or screen recording.

## Logo

The logo source is in `Design/WinTabLogo.svg`. The runtime status bar icon uses
the same three-tab switch mark as a monochrome template image.

## Distribution Notes

This local build is ad-hoc signed and not notarized. On another Mac, macOS may
show a Gatekeeper warning until the app is notarized with an Apple Developer ID.
