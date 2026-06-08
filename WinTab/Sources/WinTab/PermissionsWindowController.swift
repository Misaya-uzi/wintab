import AppKit
import ApplicationServices

final class PermissionsWindowController: NSWindowController {
    init() {
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 420, height: 190))

        let title = NSTextField(labelWithString: "WinTab 需要辅助功能权限")
        title.font = .systemFont(ofSize: 18, weight: .semibold)
        title.alignment = .center
        title.frame = NSRect(x: 24, y: 138, width: 372, height: 24)
        content.addSubview(title)

        let message = NSTextField(labelWithString: "请在系统设置中允许 WinTab 控制你的 Mac。这个权限用于拦截 Command+Tab 并聚焦选中的窗口。")
        message.font = .systemFont(ofSize: 13)
        message.textColor = .secondaryLabelColor
        message.alignment = .center
        message.lineBreakMode = .byWordWrapping
        message.maximumNumberOfLines = 3
        message.frame = NSRect(x: 34, y: 78, width: 352, height: 52)
        content.addSubview(message)

        let button = NSButton(title: "打开系统设置", target: nil, action: #selector(openAccessibilitySettings))
        button.bezelStyle = .rounded
        button.keyEquivalent = "\r"
        button.frame = NSRect(x: 148, y: 28, width: 124, height: 32)
        content.addSubview(button)

        let window = NSWindow(
            contentRect: content.frame,
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "WinTab"
        window.contentView = content
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)
        button.target = self
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func openAccessibilitySettings() {
        AXIsProcessTrustedWithOptions([
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
        ] as CFDictionary)

        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
