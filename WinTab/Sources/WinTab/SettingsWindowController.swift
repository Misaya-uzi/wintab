import AppKit
import CoreGraphics

final class SettingsWindowController: NSWindowController {
    private enum Tab: String {
        case blacklist = "黑名单"
        case whitelist = "白名单"
    }

    private struct AppItem {
        let key: String
        let name: String
        let subtitle: String
        let icon: NSImage?
        let isListed: Bool  // isBlacklisted or isWhitelisted
        let hasBundleID: Bool
        let priority: Int
    }

    private let preferences: PreferencesStore
    private var selectedTab: Tab = .blacklist

    private let scrollView = NSScrollView()
    private let rowsView = NSView()
    private let tabControl = NSSegmentedControl(labels: ["黑名单", "白名单"], trackingMode: .selectOne, target: nil, action: #selector(switchTab))
    private let tabTitle = NSTextField(labelWithString: "")
    private let summaryLabel = NSTextField(labelWithString: "")
    private let searchField = NSSearchField(frame: .zero)
    private let winTabCheckbox = NSButton(checkboxWithTitle: "启用 WinTab 窗口切换", target: nil, action: #selector(toggleSetting))
    private let chromeCheckbox = NSButton(checkboxWithTitle: "Chrome 标签栏右键关闭当前标签", target: nil, action: #selector(toggleSetting))
    private let dockCheckbox = NSButton(checkboxWithTitle: "Dock 单击隐藏/恢复当前应用", target: nil, action: #selector(toggleSetting))
    private let debugCheckbox = NSButton(checkboxWithTitle: "调试日志", target: nil, action: #selector(toggleSetting))

    init(preferences: PreferencesStore) {
        self.preferences = preferences

        let content = NSView(frame: NSRect(x: 0, y: 0, width: 620, height: 670))

        // ── Title ──
        let titleLabel = NSTextField(labelWithString: "WinTab 设置")
        titleLabel.font = .systemFont(ofSize: 21, weight: .semibold)
        titleLabel.frame = NSRect(x: 22, y: 630, width: 220, height: 26)
        content.addSubview(titleLabel)

        // ── Feature box ──
        let featureBox = NSBox(frame: NSRect(x: 18, y: 492, width: 584, height: 92))
        featureBox.title = "功能"
        content.addSubview(featureBox)

        winTabCheckbox.identifier = NSUserInterfaceItemIdentifier("winTab")
        chromeCheckbox.identifier = NSUserInterfaceItemIdentifier("chrome")
        dockCheckbox.identifier = NSUserInterfaceItemIdentifier("dock")
        debugCheckbox.identifier = NSUserInterfaceItemIdentifier("debug")

        winTabCheckbox.frame = NSRect(x: 34, y: 552, width: 210, height: 20)
        chromeCheckbox.frame = NSRect(x: 34, y: 525, width: 260, height: 20)
        dockCheckbox.frame = NSRect(x: 314, y: 552, width: 230, height: 20)
        debugCheckbox.frame = NSRect(x: 314, y: 525, width: 110, height: 20)
        content.addSubview(winTabCheckbox)
        content.addSubview(chromeCheckbox)
        content.addSubview(dockCheckbox)
        content.addSubview(debugCheckbox)

        // ── Tab control ──
        tabControl.frame = NSRect(x: 210, y: 455, width: 200, height: 28)
        tabControl.selectedSegment = 0
        content.addSubview(tabControl)

        // ── List title ──
        tabTitle.font = .systemFont(ofSize: 17, weight: .semibold)
        tabTitle.frame = NSRect(x: 22, y: 425, width: 200, height: 22)
        content.addSubview(tabTitle)

        // ── Summary ──
        summaryLabel.font = .systemFont(ofSize: 12)
        summaryLabel.textColor = .secondaryLabelColor
        summaryLabel.frame = NSRect(x: 22, y: 403, width: 320, height: 18)
        content.addSubview(summaryLabel)

        // ── Search ──
        searchField.placeholderString = "搜索应用名称或 bundle id"
        searchField.frame = NSRect(x: 370, y: 407, width: 232, height: 28)
        content.addSubview(searchField)

        // ── Scroll view ──
        scrollView.frame = NSRect(x: 18, y: 68, width: 584, height: 335)
        scrollView.borderType = .lineBorder
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        scrollView.documentView = rowsView
        content.addSubview(scrollView)

        // ── Bottom buttons ──
        let refreshButton = NSButton(title: "刷新列表", target: nil, action: #selector(refreshRows))
        refreshButton.bezelStyle = .rounded
        refreshButton.frame = NSRect(x: 22, y: 22, width: 96, height: 30)
        content.addSubview(refreshButton)

        let pruneButton = NSButton(title: "清理无效项", target: nil, action: #selector(pruneItems))
        pruneButton.bezelStyle = .rounded
        pruneButton.frame = NSRect(x: 128, y: 22, width: 110, height: 30)
        content.addSubview(pruneButton)

        let clearButton = NSButton(title: "全部取消", target: nil, action: #selector(clearList))
        clearButton.bezelStyle = .rounded
        clearButton.frame = NSRect(x: 248, y: 22, width: 96, height: 30)
        content.addSubview(clearButton)

        let closeButton = NSButton(title: "完成", target: nil, action: #selector(closeWindow))
        closeButton.bezelStyle = .rounded
        closeButton.keyEquivalent = "\r"
        closeButton.frame = NSRect(x: 520, y: 22, width: 80, height: 30)
        content.addSubview(closeButton)

        // ── Window ──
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

        // ── Targets ──
        winTabCheckbox.target = self
        chromeCheckbox.target = self
        dockCheckbox.target = self
        debugCheckbox.target = self
        tabControl.target = self
        searchField.target = self
        searchField.action = #selector(refreshRows)
        refreshButton.target = self
        pruneButton.target = self
        clearButton.target = self
        closeButton.target = self

        NotificationCenter.default.addObserver(
            self, selector: #selector(refreshRows),
            name: PreferencesStore.blacklistDidChange, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(refreshRows),
            name: PreferencesStore.whitelistDidChange, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(syncControls),
            name: PreferencesStore.settingsDidChange, object: nil
        )

        syncControls()
        refreshRows()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit { NotificationCenter.default.removeObserver(self) }

    // MARK: - Actions

    @objc private func switchTab() {
        selectedTab = tabControl.selectedSegment == 0 ? .blacklist : .whitelist
        searchField.stringValue = ""
        refreshRows()
    }

    @objc private func syncControls() {
        winTabCheckbox.state = preferences.enableWinTabSwitching ? .on : .off
        chromeCheckbox.state = preferences.enableChromeRightClickClosing ? .on : .off
        dockCheckbox.state = preferences.enableDockClickToggle ? .on : .off
        debugCheckbox.state = preferences.enableDebugLogging ? .on : .off
    }

    @objc private func toggleSetting(_ sender: NSButton) {
        switch sender.identifier?.rawValue {
        case "winTab": preferences.enableWinTabSwitching = sender.state == .on
        case "chrome": preferences.enableChromeRightClickClosing = sender.state == .on
        case "dock": preferences.enableDockClickToggle = sender.state == .on
        case "debug": preferences.enableDebugLogging = sender.state == .on
        default: break
        }
    }

    @objc private func refreshRows() {
        let items = filteredItems()
        let listCount = selectedTab == .blacklist
            ? preferences.blacklistedAppKeys.count
            : preferences.whitelistedAppKeys.count
        summaryLabel.stringValue = "\(listCount) 个\(selectedTab.rawValue)项 · \(items.count) 个匹配应用"
        tabTitle.stringValue = "切换器\(selectedTab.rawValue)"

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

    @objc private func toggleItem(_ sender: NSButton) {
        guard let key = sender.identifier?.rawValue else { return }

        if selectedTab == .blacklist {
            preferences.setBlacklisted(sender.state == .on, key: key)
        } else {
            let bundleID = key.replacingOccurrences(of: "bundle:", with: "")
            preferences.setWhitelisted(bundleIdentifier: bundleID, isWhitelisted: sender.state == .on)
        }
    }

    @objc private func pruneItems() {
        if selectedTab == .blacklist {
            _ = preferences.removeBlacklistedAppsNotCurrentlyRunning(from: runningApps())
        } else {
            _ = preferences.removeWhitelistedAppsNotInstalled()
        }
        refreshRows()
    }

    @objc private func clearList() {
        if selectedTab == .blacklist {
            preferences.removeAllBlacklist()
        } else {
            preferences.removeAllWhitelist()
        }
        refreshRows()
    }

    @objc private func closeWindow() { close() }

    // MARK: - Items

    private func filteredItems() -> [AppItem] {
        let query = searchField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let items = makeItems()
        guard !query.isEmpty else { return items }
        return items.filter {
            $0.name.lowercased().contains(query) || $0.subtitle.lowercased().contains(query)
        }
    }

    private func makeItems() -> [AppItem] {
        switch selectedTab {
        case .blacklist: return makeBlacklistItems()
        case .whitelist: return makeWhitelistItems()
        }
    }

    private func makeBlacklistItems() -> [AppItem] {
        let apps = runningApps()
        var runningKeys = Set<String>()

        var items = apps.compactMap { app -> AppItem? in
            guard let key = preferences.primaryKey(for: app, appName: app.localizedName) else { return nil }
            runningKeys.insert(key)
            let name = app.localizedName ?? preferences.displayName(for: key)
            let subtitle = app.bundleIdentifier ?? "pid \(app.processIdentifier)"
            return AppItem(
                key: key, name: name, subtitle: subtitle, icon: app.icon,
                isListed: preferences.blacklistedAppKeys.contains(key),
                hasBundleID: app.bundleIdentifier != nil,
                priority: priority(for: app)
            )
        }

        let stoppedKeys = preferences.blacklistedAppKeys.subtracting(runningKeys).sorted()
        items.append(contentsOf: stoppedKeys.map { key in
            AppItem(
                key: key, name: preferences.displayName(for: key),
                subtitle: "未运行", icon: nil,
                isListed: true, hasBundleID: key.hasPrefix("bundle:"), priority: 3
            )
        })

        return items.sorted { lhs, rhs in
            if lhs.isListed != rhs.isListed { return lhs.isListed }
            if lhs.priority != rhs.priority { return lhs.priority < rhs.priority }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    private func makeWhitelistItems() -> [AppItem] {
        let apps = runningApps()
        var runningKeys = Set<String>()

        var items = apps.compactMap { app -> AppItem? in
            guard let bundleID = app.bundleIdentifier, !bundleID.isEmpty else { return nil }
            let key = "bundle:\(bundleID)"
            runningKeys.insert(key)
            let name = app.localizedName ?? bundleID
            return AppItem(
                key: key, name: name, subtitle: bundleID, icon: app.icon,
                isListed: preferences.whitelistedAppKeys.contains(key),
                hasBundleID: true,
                priority: priority(for: app)
            )
        }

        let wlKeys = preferences.whitelistedAppKeys
        let stoppedKeys = wlKeys.subtracting(runningKeys).sorted()
        items.append(contentsOf: stoppedKeys.map { key in
            let bundleID = key.replacingOccurrences(of: "bundle:", with: "")
            let name = preferences.displayName(for: key)
            let installed = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil
            return AppItem(
                key: key, name: name,
                subtitle: installed ? "未运行" : "未安装",
                icon: nil,
                isListed: true, hasBundleID: true, priority: 3
            )
        })

        return items.sorted { lhs, rhs in
            if lhs.isListed != rhs.isListed { return lhs.isListed }
            if lhs.priority != rhs.priority { return lhs.priority < rhs.priority }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    private func runningApps() -> [NSRunningApplication] {
        let ownPID = getpid()
        var byKey: [String: NSRunningApplication] = [:]

        for app in NSWorkspace.shared.runningApplications {
            guard app.processIdentifier != ownPID, app.activationPolicy != .prohibited else { continue }

            if selectedTab == .whitelist {
                guard app.bundleIdentifier != nil else { continue }
            }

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

    // MARK: - Row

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

        let checkbox = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggleItem))
        checkbox.identifier = NSUserInterfaceItemIdentifier(item.key)
        checkbox.state = item.isListed ? .on : .off
        checkbox.frame = NSRect(x: frame.width - 42, y: 16, width: 24, height: 24)
        row.addSubview(checkbox)

        let separator = NSBox(frame: NSRect(x: 58, y: 0, width: frame.width - 76, height: 1))
        separator.boxType = .separator
        row.addSubview(separator)

        return row
    }
}
