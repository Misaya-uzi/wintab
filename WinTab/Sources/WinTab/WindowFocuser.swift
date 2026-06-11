import AppKit
import ApplicationServices
import Foundation
import OSLog

final class WindowFocuser {
    private let logger = Logger(subsystem: "com.sunshine.wintab", category: "focus")
    private let preferences: PreferencesStore

    init(preferences: PreferencesStore) {
        self.preferences = preferences
    }

    func focus(_ window: WindowInfo, releaseTime: CFAbsoluteTime? = nil) {
        let start = releaseTime ?? CFAbsoluteTimeGetCurrent()
        // 白名单中未启动的 App → 启动它
        if window.pid == -1, let bundleID = window.bundleIdentifier {
            logger.info("launching whitelisted app \(bundleID, privacy: .public)")
            NSWorkspace.shared.launchApplication(withBundleIdentifier: bundleID, options: [], additionalEventParamDescriptor: nil, launchIdentifier: nil)
            return
        }

        guard let app = NSRunningApplication(processIdentifier: window.pid) else {
            return
        }

        if app.isHidden {
            app.unhide()
        }

        // 先恢复 AX 窗口状态（未最小化 + 设为焦点）
        if let axWindow = window.axWindow {
            AXUIElementSetAttributeValue(axWindow, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
            let appElement = AXUIElementCreateApplication(window.pid)
            AXUIElementSetAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, axWindow)
            AXUIElementPerformAction(axWindow, kAXRaiseAction as CFString)
        }

        // 激活 App：优先用 NSWorkspace.open（macOS 26 兼容），备用 activate
        if let bundleURL = app.bundleURL {
            NSWorkspace.shared.open(bundleURL)
        } else {
            app.activate(options: [])
        }

        let details = "app=\(window.appName) title=\(window.displayTitle)"
        if preferences.enableDebugLogging {
            let latencyMs = PerformanceLog.elapsedMilliseconds(since: start)
            logger.info("focusApplied latencyMs=\(latencyMs, privacy: .public) \(details, privacy: .public)")
        } else {
            PerformanceLog.logIfSlow(
                logger,
                operation: "focusApplied",
                start: start,
                thresholdMs: 80,
                details: details
            )
        }
    }
}
