import AppKit
import CoreGraphics

final class SettingsWindowController: NSWindowController {
    private struct AppItem {
        let key: String
        let name: String
        let subtitle: String
        let icon: NSImage?
        let isBlacklisted: Bool
        let priority: Int
    }

    private let preferences: PreferencesStore
    private let scrollView = NSScrollView()
    private let rowsView = NSView()
    private let summaryLabel = NSTextField(labelWithString: "")
    private let searchField = NSSearchField(frame: .zero)
    private let winTabCheckbox = NSButton(checkboxWithTitle: "启用 WinTab 窗口切换", target: nil, action: #selector(toggleSetting))
    private let chromeCheckbox = NSButton(checkboxWithTitle: "Chrome 标签栏右键关闭当前标签", target: nil, action: #selector(toggleSetting))
    private let dockCheckbox = NSButton(checkboxWithTitle: "Dock 图标单击隐藏 / 恢复", target: nil, action: #selector(toggleSetting))
    private let debugCheckbox = NSButton(checkboxWithTitle: "调试日志", target: nil, action: #selector(toggleSetting))
    private let dockModePopup = NSPopUpButton(frame: .zero, pullsDown: false)

    init(preferences: PreferencesStore) {
        self.preferences = preferences

        let content = NSView(frame: NSRect(x: 0, y: 0, width: 620, height: 650))

        let titleLabel = NSTextField(labelWithString: "WinTab 设置")
        titleLabel.font = .systemFont(ofSize: 21, weight: .semibold)
        titleLabel.frame = NSRect(x: 22, y: 610, width: 220, height: 26)
        content.addSubview(titleLabel)

        let featureBox = NSBox(frame: NSRect(x: 18, y: 472, width: 584, height: 92))
        featureBox.title = "功能"
        content.addSubview(featureBox)

        winTabCheckbox.identifier = NSUserInterfaceItemIdentifier("winTab")
        chromeCheckbox.identifier = NSUserInterfaceItemIdentifier("chrome")
        dockCheckbox.identifier = NSUserInterfaceItemIdentifier("dock")
        debugCheckbox.identifier = NSUserInterfaceItemIdentifier("debug")

        winTabCheckbox.frame = NSRect(x: 34, y: 532, width: 210, height: 20)
        chromeCheckbox.frame = NSRect(x: 34, y: 505, width: 260, height: 20)
        dockCheckbox.frame = NSRect(x: 314, y: 532, width: 220, height: 20)
        debugCheckbox.frame = NSRect(x: 314, y: 505, width: 110, height: 20)
        content.addSubview(winTabCheckbox)
        content.addSubview(chromeCheckbox)
        content.addSubview(dockCheckbox)
        content.addSubview(debugCheckbox)

        let modeLabel = NSTextField(labelWithString: "Dock 行为")
        modeLabel.font = .systemFont(ofSize: 12)
        modeLabel.textColor = .secondaryLabelColor
        modeLabel.frame = NSRect(x: 34, y: 480, width: 72, height: 18)
        content.addSubview(modeLabel)

        dockModePopup.addItem(withTitle: "隐藏应用")
        dockModePopup.addItem(withTitle: "最小化窗口")
        dockModePopup.frame = NSRect(x: 106, y: 476, width: 132, height: 26)
        content.addSubview(dockModePopup)

        let blacklistTitle = NSTextField(labelWithString: "切换器黑名单")
        blacklistTitle.font = .systemFont(ofSize: 17, weight: .semibold)
        blacklistTitle.frame = NSRect(x: 22, y: 428, width: 180, height: 22)
        content.addSubview(blacklistTitle)

        summaryLabel.font = .systemFont(ofSize: 12)
        summaryLabel.textColor = .secondaryLabelColor
        summaryLabel.frame = NSRect(x: 22, y: 406, width: 320, height: 18)
        content.addSubview(summaryLabel)

        searchField.placeholderString = "搜索应用名称或 bundle id"
        searchField.frame = NSRect(x: 370, y: 410, width: 232, height: 28)
        content.addSubview(searchField)

        scrollView.frame = NSRect(x: 18, y: 68, width: 584, height: 336)
        scrollView.borderType = .lineBorder
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        scrollView.documentView = rowsView
        content.addSubview(scrollView)

        let refreshButton = NSButton(title: "刷新列表", target: nil, action: #selector(refreshRows))
        refreshButton.bezelStyle = .rounded
        refreshButton.frame = NSRect(x: 22, y: 22, width: 96, height: 30)
        content.addSubview(refreshButton)

        let pruneButton = NSButton(title: "清理未运行项", target: nil, action: #selector(pruneStoppedApps))
        pruneButton.bezelStyle = .rounded
        pruneButton.frame = NSRect(x: 128, y: 22, width: 128, height: 30)
        content.addSubview(pruneButton)

        let clearButton = NSButton(title: "全部取消", target: nil, action: #selector(clearBlacklist))
        clearButton.bezelStyle = .rounded
        clearButton.frame = NSRect(x: 266, y: 22, width: 96, height: 30)
        content.addSubview(clearButton)

        let closeButton = NSButton(title: "完成", target: nil, action: #selector(closeWindow))
        closeButton.bezelStyle = .rounded
        closeButton.keyEquivalent = "\r"
        closeButton.frame = NSRect(x: 520, y: 22, width: 80, height: 30)
        content.addSubview(closeButton)

        let window = NSWindow(
            contentRect: content.frame,
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "WinTab 设置"
        window.contentView = content
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)

        winTabCheckbox.target = self
        chromeCheckbox.target = self
        dockCheckbox.target = self
        debugCheckbox.target = self
        dockModePopup.target = self
        dockModePopup.action = #selector(changeDockMode)
        searchField.target = self
        searchField.action = #selector(refreshRows)
        refreshButton.target = self
        pruneButton.target = self
        clearButton.target = self
        closeButton.target = self

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshRows),
            name: PreferencesStore.blacklistDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(syncControls),
            name: PreferencesStore.settingsDidChange,
            object: nil
        )

        syncControls()
        refreshRows()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func syncControls() {
        winTabCheckbox.state = preferences.enableWinTabSwitching ? .on : .off
        chromeCheckbox.state = preferences.enableChromeRightClickClosing ? .on : .off
        dockCheckbox.state = preferences.enableDockClickToggle ? .on : .off
        debugCheckbox.state = preferences.enableDebugLogging ? .on : .off
        dockModePopup.selectItem(at: preferences.dockClickMode == .hide ? 0 : 1)
    }

    @objc private func toggleSetting(_ sender: NSButton) {
        switch sender.identifier?.rawValue {
        case "winTab":
            preferences.enableWinTabSwitching = sender.state == .on
        case "chrome":
            preferences.enableChromeRightClickClosing = sender.state == .on
        case "dock":
            preferences.enableDockClickToggle = sender.state == .on
        case "debug":
            preferences.enableDebugLogging = sender.state == .on
        default:
            break
        }
    }

    @objc private func changeDockMode() {
        preferences.dockClickMode = dockModePopup.indexOfSelectedItem == 0 ? .hide : .minimize
    }

    @objc private func refreshRows() {
        let items = filteredItems()
        summaryLabel.stringValue = "\(preferences.blacklistedAppKeys.count) 个黑名单项 · \(items.count) 个匹配应用"
        rowsView.subviews.forEach { $0.removeFromSuperview() }

        let rowHeight: CGFloat = 54
        let width = max(scrollView.contentSize.width, scrollView.frame.width - 16)
        let totalHeight = max(CGFloat(items.count) * rowHeight, scrollView.contentSize.height)
        rowsView.frame = NSRect(x: 0, y: 0, width: width, height: totalHeight)

        for (index, item) in items.enumerated() {
            let y = totalHeight - CGFloat(index + 1) * rowHeight
            rowsView.addSubview(makeRow(for: item, frame: NSRect(x: 0, y: y, width: width, height: rowHeight)))
        }
    }

    @objc private func toggleBlacklist(_ sender: NSButton) {
        guard let key = sender.identifier?.rawValue else { return }
        preferences.setBlacklisted(sender.state == .on, key: key)
    }

    @objc private func pruneStoppedApps() {
        _ = preferences.removeBlacklistedAppsNotCurrentlyRunning(from: runningApps())
        refreshRows()
    }

    @objc private func clearBlacklist() {
        preferences.removeAllBlacklist()
        refreshRows()
    }

    @objc private func closeWindow() {
        close()
    }

    private func filteredItems() -> [AppItem] {
        let query = searchField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let items = makeItems()
        guard !query.isEmpty else { return items }
        return items.filter {
            $0.name.lowercased().contains(query) || $0.subtitle.lowercased().contains(query)
        }
    }

    private func makeItems() -> [AppItem] {
        let apps = runningApps()
        var runningKeys = Set<String>()

        var items = apps.compactMap { app -> AppItem? in
            guard let key = preferences.primaryKey(for: app, appName: app.localizedName) else { return nil }
            runningKeys.insert(key)
            let name = app.localizedName ?? preferences.displayName(for: key)
            let subtitle = app.bundleIdentifier ?? "pid \(app.processIdentifier)"
            return AppItem(
                key: key,
                name: name,
                subtitle: subtitle,
                icon: app.icon,
                isBlacklisted: preferences.blacklistedAppKeys.contains(key),
                priority: priority(for: app)
            )
        }

        let stoppedKeys = preferences.blacklistedAppKeys.subtracting(runningKeys).sorted()
        items.append(contentsOf: stoppedKeys.map { key in
            AppItem(
                key: key,
                name: preferences.displayName(for: key),
                subtitle: "未运行",
                icon: nil,
                isBlacklisted: true,
                priority: 3
            )
        })

        return items.sorted { lhs, rhs in
            if lhs.isBlacklisted != rhs.isBlacklisted {
                return lhs.isBlacklisted && !rhs.isBlacklisted
            }
            if lhs.priority != rhs.priority {
                return lhs.priority < rhs.priority
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    private func runningApps() -> [NSRunningApplication] {
        let ownPID = getpid()
        var byKey: [String: NSRunningApplication] = [:]

        for app in NSWorkspace.shared.runningApplications {
            guard app.processIdentifier != ownPID, app.activationPolicy != .prohibited else { continue }
            guard let key = preferences.primaryKey(for: app, appName: app.localizedName) else { continue }
            if shouldPrefer(app, over: byKey[key]) {
                byKey[key] = app
            }
        }

        return Array(byKey.values)
    }

    private func shouldPrefer(_ app: NSRunningApplication, over current: NSRunningApplication?) -> Bool {
        guard let current else { return true }
        return priority(for: app) < priority(for: current)
    }

    private func priority(for app: NSRunningApplication) -> Int {
        if app.activationPolicy == .regular { return 0 }
        if app.bundleIdentifier?.hasPrefix("com.apple.") == false { return 1 }
        return 2
    }

    private func makeRow(for item: AppItem, frame: NSRect) -> NSView {
        let row = NSView(frame: frame)

        let iconView = NSImageView(frame: NSRect(x: 10, y: 9, width: 36, height: 36))
        iconView.image = item.icon ?? NSImage(systemSymbolName: "app.dashed", accessibilityDescription: nil)
        iconView.imageScaling = .scaleProportionallyUpOrDown
        row.addSubview(iconView)

        let nameLabel = NSTextField(labelWithString: item.name)
        nameLabel.font = .systemFont(ofSize: 14, weight: .medium)
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.frame = NSRect(x: 58, y: 27, width: frame.width - 138, height: 18)
        row.addSubview(nameLabel)

        let subtitleLabel = NSTextField(labelWithString: item.subtitle)
        subtitleLabel.font = .systemFont(ofSize: 11)
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.frame = NSRect(x: 58, y: 10, width: frame.width - 138, height: 14)
        row.addSubview(subtitleLabel)

        let checkbox = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggleBlacklist))
        checkbox.identifier = NSUserInterfaceItemIdentifier(item.key)
        checkbox.state = item.isBlacklisted ? .on : .off
        checkbox.frame = NSRect(x: frame.width - 42, y: 16, width: 24, height: 24)
        row.addSubview(checkbox)

        let separator = NSBox(frame: NSRect(x: 58, y: 0, width: frame.width - 76, height: 1))
        separator.boxType = .separator
        row.addSubview(separator)

        return row
    }
}
