import AppKit
import ApplicationServices
import OSLog

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let logger = Logger(subsystem: "com.sunshine.wintab", category: "app")
    private let preferences = PreferencesStore()
    private lazy var enumerator = WindowEnumerator(preferences: preferences)
    private let panel = SwitcherPanel()
    private lazy var focuser = WindowFocuser(preferences: preferences)
    private var keyboardController: KeyboardController?
    private var mouseFeatureController: MouseFeatureController?
    private var permissionWindowController: PermissionsWindowController?
    private var settingsWindowController: SettingsWindowController?
    private var statusItem: NSStatusItem?
    private var permissionTimer: Timer?
    private var permissionPromptShown = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NSApp.applicationIconImage = WinTabLogo.appIconImage()
        setupStatusItem()
        startWhenTrusted(showPrompt: true)
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.startWhenTrusted(showPrompt: false)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = WinTabLogo.statusBarImage()
        item.button?.imagePosition = .imageOnly
        item.button?.toolTip = "WinTab"

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "WinTab 正在运行", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "设置...", action: #selector(showSettingsWindow), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "检查辅助功能权限", action: #selector(showPermissionWindow), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "退出", action: #selector(quit), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
    }

    private func startWhenTrusted(showPrompt: Bool) {
        guard AXIsProcessTrusted() else {
            if showPrompt {
                showPermissionWindow()
            }
            return
        }

        permissionWindowController?.close()
        permissionTimer?.invalidate()
        permissionTimer = nil

        if keyboardController == nil {
            keyboardController = KeyboardController(preferences: preferences, enumerator: enumerator, panel: panel, focuser: focuser)
        }
        if mouseFeatureController == nil {
            mouseFeatureController = MouseFeatureController(preferences: preferences)
        }

        let keyboardStarted = keyboardController?.start() != false
        let mouseStarted = mouseFeatureController?.start() != false
        if !keyboardStarted || !mouseStarted {
            if showPrompt {
                showPermissionWindow()
            }
        } else {
            logger.info("WinTab ready")
        }
    }

    @objc private func showPermissionWindow() {
        if permissionPromptShown, permissionWindowController?.window?.isVisible == true {
            return
        }
        permissionPromptShown = true
        if permissionWindowController == nil {
            permissionWindowController = PermissionsWindowController()
        }
        permissionWindowController?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func showSettingsWindow() {
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(preferences: preferences)
        }
        settingsWindowController?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quit() {
        keyboardController?.stop()
        mouseFeatureController?.stop()
        NSApp.terminate(nil)
    }
}
