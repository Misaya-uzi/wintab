import AppKit
import ApplicationServices

final class PermissionsWindowController: NSWindowController, NSWindowDelegate {
    private let statusIconView = NSImageView(frame: .zero)
    private let statusLabel = NSTextField(labelWithString: "")
    private let messageLabel = NSTextField(labelWithString: "")
    private var checkTimer: Timer?
    private var lastTrustedState: Bool?

    init() {
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 420, height: 240))

        // Title
        let titleLabel = NSTextField(labelWithString: "WinTab 权限状态")
        titleLabel.font = .systemFont(ofSize: 18, weight: .semibold)
        titleLabel.alignment = .center
        titleLabel.frame = NSRect(x: 24, y: 204, width: 372, height: 24)
        content.addSubview(titleLabel)

        // Status icon (SF Symbol)
        statusIconView.frame = NSRect(x: 30, y: 148, width: 40, height: 40)
        statusIconView.imageScaling = .scaleProportionallyUpOrDown
        content.addSubview(statusIconView)

        // Status label
        statusLabel.font = .systemFont(ofSize: 15, weight: .medium)
        statusLabel.frame = NSRect(x: 82, y: 156, width: 310, height: 24)
        statusLabel.lineBreakMode = .byTruncatingTail
        content.addSubview(statusLabel)

        // Message label
        messageLabel.font = .systemFont(ofSize: 12)
        messageLabel.textColor = .secondaryLabelColor
        messageLabel.alignment = .center
        messageLabel.lineBreakMode = .byWordWrapping
        messageLabel.maximumNumberOfLines = 3
        messageLabel.frame = NSRect(x: 34, y: 88, width: 352, height: 48)
        content.addSubview(messageLabel)

        // Check again button
        let checkButton = NSButton(title: "重新检测", target: nil, action: #selector(checkNow))
        checkButton.bezelStyle = .rounded
        checkButton.frame = NSRect(x: 80, y: 28, width: 108, height: 30)
        content.addSubview(checkButton)

        // Open settings button
        let settingsButton = NSButton(title: "打开系统设置", target: nil, action: #selector(openAccessibilitySettings))
        settingsButton.bezelStyle = .rounded
        settingsButton.keyEquivalent = "\r"
        settingsButton.frame = NSRect(x: 228, y: 28, width: 124, height: 30)
        content.addSubview(settingsButton)

        let window = NSWindow(
            contentRect: content.frame,
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "WinTab 权限状态"
        window.contentView = content
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)
        window.delegate = self

        checkButton.target = self
        settingsButton.target = self

        updateStatus(force: true)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        stopChecking()
    }

    override func showWindow(_ sender: Any?) {
        updateStatus(force: true)
        startChecking()
        super.showWindow(sender)
    }

    override func close() {
        stopChecking()
        super.close()
    }

    func windowWillClose(_ notification: Notification) {
        stopChecking()
    }

    @objc private func checkNow() {
        updateStatus(force: true)
    }

    @objc private func openAccessibilitySettings() {
        AXIsProcessTrustedWithOptions([
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
        ] as CFDictionary)

        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func startChecking() {
        guard checkTimer == nil else { return }
        checkTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.updateStatus()
        }
    }

    private func stopChecking() {
        checkTimer?.invalidate()
        checkTimer = nil
    }

    private func updateStatus(force: Bool = false) {
        let trusted = AXIsProcessTrusted()
        guard force || lastTrustedState != trusted else { return }
        lastTrustedState = trusted

        let config = trusted ? trustedConfig() : untrustedConfig()

        if #available(macOS 11.0, *) {
            statusIconView.image = NSImage(systemSymbolName: config.symbolName, accessibilityDescription: config.helpText)
            statusIconView.contentTintColor = config.color
        }
        statusLabel.stringValue = config.statusText
        messageLabel.stringValue = config.messageText
    }

    private func trustedConfig() -> (symbolName: String, color: NSColor, statusText: String, messageText: String, helpText: String) {
        (
            "checkmark.circle.fill",
            .systemGreen,
            "辅助功能权限已授予",
            "WinTab 可以正常拦截键盘和鼠标事件。如果功能异常，请尝试重新启动应用。",
            "已授权"
        )
    }

    private func untrustedConfig() -> (symbolName: String, color: NSColor, statusText: String, messageText: String, helpText: String) {
        (
            "xmark.circle.fill",
            .systemRed,
            "辅助功能权限未授予",
            "请在「系统设置 > 隐私与安全性 > 辅助功能」中允许 WinTab 控制你的 Mac。",
            "未授权"
        )
    }
}
