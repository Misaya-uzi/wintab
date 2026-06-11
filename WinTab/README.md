# WinTab

**WinTab 是一个轻量 macOS 菜单栏工具，为 Mac 带来接近 Windows `Alt+Tab` 的窗口切换手感。**  
**WinTab is a lightweight macOS menu bar app that brings a Windows-like `Alt+Tab` switching experience to Mac.**

Search keywords: `Alt+Tab`, `AltTab`, `alt+table`, `macOS window switcher`, `Command+Tab`, `Chrome right click close tab`, `Chrome 右键关闭标签页`, `Mac 窗口切换`.

## 能做什么 / What It Does

- Windows 风格窗口切换：按住 `Command`，点 `Tab` 选择，松开 `Command` 立即切换。
- Windows-like switching: hold `Command`, press `Tab`, release `Command` to switch.
- 横向极简切换栏：只显示应用图标和名称，不显示缩略图。
- Minimal horizontal switcher bar with app icons and names only.
- 支持可见、最小化、隐藏状态下的窗口。
- Supports visible, minimized, and hidden app windows.
- 应用黑名单/白名单：排除不想出现的 App，也可以固定常用 App。
- Searchable app blacklist and whitelist.
- 只需要辅助功能权限，不申请屏幕录制权限。
- Requires Accessibility permission only, no screen recording permission.

## 可选功能 / Optional Features

这些功能默认关闭，可在菜单栏 `设置...` 中开启。  
These features are off by default and can be enabled from `设置...` in the menu bar.

- Chrome 标签栏右键关闭当前标签页 / Chrome tab-strip right-click closes the active tab.
- Dock 当前应用单击隐藏 / Dock click-to-hide for the current foreground app.
- 白名单预加载常用 App / Whitelist commonly used apps into the switcher.
- 慢操作性能日志和调试日志 / Slow-operation performance logging and debug logging.

WinTab 不做窗口缩略图、不做 Dock 悬停预览、不申请屏幕录制权限、不持续轮询全系统窗口。  
WinTab does not use screenshots, window thumbnails, screen recording, Dock hover previews, or continuous global window polling.

## 安装 / Install

下载 release zip，解压后把 `WinTab.app` 拖到 `/Applications`。  
Download the release zip, unzip it, and move `WinTab.app` to `/Applications`.

首次启动后，允许辅助功能权限。  
On first launch, allow Accessibility permission:

```text
System Settings -> Privacy & Security -> Accessibility
```

这个权限用于拦截快捷键、读取窗口状态、聚焦选中的窗口。  
This permission is required for keyboard interception and window focus control.

## 本地构建 / Build Locally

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
release/WinTab-0.1.1-macOS.zip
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
