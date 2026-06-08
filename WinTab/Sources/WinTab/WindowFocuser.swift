import AppKit
import ApplicationServices
import Foundation
import OSLog

final class WindowFocuser {
    private let logger = Logger(subsystem: "com.sunshine.wintab", category: "focus")

    func focus(_ window: WindowInfo, releaseTime: CFAbsoluteTime? = nil) {
        guard let app = NSRunningApplication(processIdentifier: window.pid) else {
            return
        }

        if app.isHidden {
            app.unhide()
        }

        if let axWindow = window.axWindow {
            AXUIElementSetAttributeValue(axWindow, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
            app.activate(options: [.activateIgnoringOtherApps])

            let appElement = AXUIElementCreateApplication(window.pid)
            AXUIElementSetAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, axWindow)
            AXUIElementPerformAction(axWindow, kAXRaiseAction as CFString)
        } else {
            app.activate(options: [.activateIgnoringOtherApps])
        }

        if let releaseTime {
            let latencyMs = (CFAbsoluteTimeGetCurrent() - releaseTime) * 1000
            logger.info("focusApplied latencyMs=\(latencyMs, privacy: .public) app=\(window.appName, privacy: .public) title=\(window.displayTitle, privacy: .public)")
        }
    }
}
