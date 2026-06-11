# WinTab

**WinTab 是一个轻量 macOS 菜单栏工具，为 Mac 带来接近 Windows `Alt+Tab` 的窗口切换手感。**  
**WinTab is a lightweight macOS menu bar app that brings a Windows-like `Alt+Tab` switching experience to Mac.**

它专注于高频操作：快速窗口切换、可搜索黑名单/白名单、Chrome 标签栏右键关闭标签页，以及可选的 Dock 当前应用单击隐藏。
It focuses on high-frequency workflows: fast window switching, searchable app blacklist/whitelist, Chrome tab-strip right-click closing, and optional Dock click-to-hide for the current foreground app.

> Search keywords: `Alt+Tab`, `AltTab`, `alt+table`, `macOS window switcher`, `Command+Tab`, `Chrome right click close tab`, `Chrome 右键关闭标签页`, `Mac 窗口切换`, `Dock 点击隐藏应用`

## 中文介绍

WinTab 的目标不是做一个复杂的窗口管理器，而是做一个足够轻、足够跟手、适合每天高频使用的 Mac 切换工具。

核心能力：

- **Windows 风格窗口切换**：按住 `Command`，点 `Tab` 选择，松开 `Command` 立即切换。
- **横向极简切换栏**：只显示应用图标和名称，不显示缩略图，不申请屏幕录制权限。
- **支持隐藏/最小化窗口**：可切换当前可见、最小化、隐藏状态下的应用窗口。
- **应用黑名单/白名单**：在设置中搜索应用，排除不想出现在切换器里的 App，也可以把常用 App 固定进切换列表。
- **Chrome 标签栏右键关闭标签页**：可选开启，在 Chrome 标签栏区域右键关闭当前标签。
- **Dock 当前应用单击隐藏**：可选开启，仅当点击当前前台应用的 Dock 图标时隐藏它，其他 Dock 点击交给系统处理。
- **性能日志**：仅在慢操作或调试开关开启时记录关键延迟，便于定位卡顿。
- **轻量运行**：不做窗口缩略图、不做 Dock 悬停预览、不持续扫描全系统窗口。

适合你，如果你正在寻找：

- Mac 上更接近 Windows `Alt+Tab` 的切换体验
- 比系统 `Command+Tab` 更直观的窗口级切换
- 不想安装重型窗口管理器
- 想要 Chrome 标签栏右键快速关闭标签页
- 想让当前前台 App 的 Dock 图标具备单击隐藏能力

## English Overview

WinTab is not a full window manager. It is designed to be a focused, fast, and lightweight everyday switching tool for macOS.

Main features:

- **Windows-like switching flow**: hold `Command`, press `Tab`, release `Command` to switch.
- **Minimal horizontal switcher bar**: app icons and names only, no previews or thumbnails.
- **Visible, minimized, and hidden window support**.
- **Searchable app blacklist and whitelist** for excluding apps or pinning frequently used apps into the switcher.
- **Optional Chrome tab-strip right-click close**.
- **Optional Dock click-to-hide** for the current foreground app only.
- **Performance logging** for slow operations and opt-in debug diagnostics.
- **Lightweight by design**: no screen recording, no Dock hover previews, no continuous global window polling.

## 安装 / Install

下载 Release 压缩包，解压后把 `WinTab.app` 拖到 `/Applications`。  
Download the release zip, unzip it, and move `WinTab.app` to `/Applications`.

首次启动后，在系统设置中允许辅助功能权限：  
On first launch, allow Accessibility permission:

```text
System Settings -> Privacy & Security -> Accessibility -> WinTab
```

这个权限用于拦截 `Command+Tab`、读取窗口状态并聚焦选中的窗口。  
This permission is required for keyboard interception, window state reading, and focusing the selected window.

## 使用 / Usage

窗口切换：

```text
Hold Command -> press Tab -> release Command to switch
Hold Command -> press Shift+Tab to move backward
Press Esc to cancel
```

设置入口：

```text
Menu Bar WinTab Icon -> 设置...
```

可在设置中开启：

- Chrome 右键关闭标签页
- Dock 当前应用单击隐藏
- 调试日志
- 应用黑名单 / 白名单

## 构建 / Build

```bash
cd WinTab
./script/build_and_run.sh
```

验证启动：

```bash
./script/build_and_run.sh --verify
```

打包发布：

```bash
./script/build_and_run.sh --package
```

输出文件：

```text
WinTab/release/WinTab-0.1.1-macOS.zip
```

## 系统要求 / Requirements

- macOS 14 or later
- Apple Silicon Mac
- Xcode / Swift toolchain for local builds

## 分发说明 / Distribution Notes

当前版本是本地 ad-hoc 签名，尚未使用 Apple Developer ID 签名和 notarization。  
The current build is ad-hoc signed and not notarized with Apple Developer ID.

如果你把它分享给其他人，macOS 可能会显示 Gatekeeper 安全提示。正式公开分发前，建议完成 Developer ID 签名和公证。  
When shared with others, macOS may show a Gatekeeper warning. Developer ID signing and notarization are recommended for public distribution.

## Logo

Logo 源文件：  
Logo source:

```text
WinTab/Design/WinTabLogo.svg
```

## Repository Topics 建议

为了让 GitHub 更容易搜到，建议给仓库添加这些 topics：

```text
macos
swift
appkit
alt-tab
alttab
window-switcher
command-tab
chrome-tabs
dock
productivity
```
