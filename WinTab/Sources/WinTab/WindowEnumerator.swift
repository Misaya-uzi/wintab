import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

final class WindowEnumerator {
    private let ownPID = getpid()
    private let preferences: PreferencesStore

    init(preferences: PreferencesStore) {
        self.preferences = preferences
    }

    func currentDesktopWindows() -> [WindowInfo] {
        let visibleWindows = visibleCGWindows()
        var visibleIDs = Set<CGWindowID>()
        var seenKeys = Set<String>()
        var result: [WindowInfo] = []

        for cgWindow in visibleWindows {
            guard let info = makeVisibleWindow(from: cgWindow) else { continue }
            if let windowID = info.windowID {
                visibleIDs.insert(windowID)
            }
            appendUnique(info, to: &result, seenKeys: &seenKeys)
        }

        for info in restorableAXWindows(excluding: visibleIDs) {
            appendUnique(info, to: &result, seenKeys: &seenKeys)
        }
        return result
    }

    private func visibleCGWindows() -> [[String: Any]] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let rawList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        return rawList
    }

    private func makeVisibleWindow(from dictionary: [String: Any]) -> WindowInfo? {
        guard
            let pidNumber = dictionary[kCGWindowOwnerPID as String] as? NSNumber,
            let windowNumber = dictionary[kCGWindowNumber as String] as? NSNumber,
            let layerNumber = dictionary[kCGWindowLayer as String] as? NSNumber
        else {
            return nil
        }

        let pid = pidNumber.int32Value
        guard pid != ownPID, layerNumber.intValue == 0 else { return nil }
        guard let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy == .regular else {
            return nil
        }

        let appName = app.localizedName ?? dictionary[kCGWindowOwnerName as String] as? String ?? "Unknown"
        guard !preferences.isBlacklisted(app: app, appName: appName) else { return nil }

        if let bounds = dictionary[kCGWindowBounds as String] as? [String: Any] {
            let width = bounds["Width"] as? CGFloat ?? 0
            let height = bounds["Height"] as? CGFloat ?? 0
            guard width > 40, height > 40 else { return nil }
        }

        let windowID = CGWindowID(windowNumber.uint32Value)
        let title = dictionary[kCGWindowName as String] as? String ?? ""
        let axWindow = matchingAXWindow(pid: pid, windowID: windowID, title: title)

        return WindowInfo(
            id: "\(pid)-\(windowID)",
            windowID: windowID,
            pid: pid,
            bundleIdentifier: app.bundleIdentifier,
            appName: appName,
            title: title,
            icon: app.icon,
            isMinimized: false,
            isHidden: app.isHidden,
            axWindow: axWindow
        )
    }

    private func restorableAXWindows(excluding visibleIDs: Set<CGWindowID>) -> [WindowInfo] {
        NSWorkspace.shared.runningApplications.flatMap { app -> [WindowInfo] in
            guard app.processIdentifier != ownPID, app.activationPolicy == .regular else { return [] }
            let appName = app.localizedName ?? "Unknown"
            guard !preferences.isBlacklisted(app: app, appName: appName) else { return [] }

            let windows = AXHelpers.windows(forPID: app.processIdentifier)
            return windows.compactMap { axWindow in
                let isMinimized = AXHelpers.boolAttribute(axWindow, kAXMinimizedAttribute)
                guard isMinimized || app.isHidden else { return nil }

                let windowNumber = AXHelpers.intAttribute(axWindow, "AXWindowNumber").map { CGWindowID($0) }
                if let windowNumber, visibleIDs.contains(windowNumber) {
                    return nil
                }

                let title = AXHelpers.stringAttribute(axWindow, kAXTitleAttribute)
                guard !title.isEmpty || app.isHidden || isMinimized else { return nil }

                return WindowInfo(
                    id: "\(app.processIdentifier)-ax-\(windowNumber.map(String.init) ?? title)",
                    windowID: windowNumber,
                    pid: app.processIdentifier,
                    bundleIdentifier: app.bundleIdentifier,
                    appName: appName,
                    title: title,
                    icon: app.icon,
                    isMinimized: isMinimized,
                    isHidden: app.isHidden,
                    axWindow: axWindow
                )
            }
        }
    }

    private func matchingAXWindow(pid: pid_t, windowID: CGWindowID, title: String) -> AXUIElement? {
        let windows = AXHelpers.windows(forPID: pid)
        if let exact = windows.first(where: { AXHelpers.intAttribute($0, "AXWindowNumber") == Int(windowID) }) {
            return exact
        }
        guard !title.isEmpty else { return nil }
        return windows.first { AXHelpers.stringAttribute($0, kAXTitleAttribute) == title }
    }

    private func appendUnique(_ info: WindowInfo, to result: inout [WindowInfo], seenKeys: inout Set<String>) {
        let key = info.windowID.map { "\(info.pid)-\($0)" } ?? info.id
        guard !seenKeys.contains(key) else { return }
        seenKeys.insert(key)
        result.append(info)
    }
}
