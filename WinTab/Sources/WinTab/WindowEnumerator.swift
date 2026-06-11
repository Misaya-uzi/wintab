import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import OSLog

final class WindowEnumerator {
    private let ownPID = getpid()
    private let logger = Logger(subsystem: "com.sunshine.wintab", category: "enum")
    private let preferences: PreferencesStore

    init(preferences: PreferencesStore) {
        self.preferences = preferences
    }

    func currentDesktopWindows() -> [WindowInfo] {
        let start = CFAbsoluteTimeGetCurrent()
        let runningApps = NSWorkspace.shared.runningApplications
        let runningBundleIDs = Set(runningApps.compactMap(\.bundleIdentifier))
        let visibleWindows = visibleCGWindows()
        var visibleIDs = Set<CGWindowID>()
        var seenPIDs = Set<pid_t>()
        var seenKeys = Set<String>()
        var axWindowCache = [pid_t: [AXUIElement]]()
        var result: [WindowInfo] = []
        defer {
            PerformanceLog.logIfSlow(
                logger,
                operation: "enumerateWindows",
                start: start,
                thresholdMs: 80,
                details: "visibleCG=\(visibleWindows.count) result=\(result.count) axApps=\(axWindowCache.count)"
            )
        }

        for cgWindow in visibleWindows {
            guard let info = makeVisibleWindow(from: cgWindow, axWindowCache: &axWindowCache) else { continue }
            if let windowID = info.windowID {
                visibleIDs.insert(windowID)
            }
            seenPIDs.insert(info.pid)
            appendUnique(info, to: &result, seenKeys: &seenKeys)
        }

        for info in restorableAXWindows(
            excluding: visibleIDs,
            appsOnCurrentSpace: seenPIDs,
            runningApps: runningApps,
            axWindowCache: &axWindowCache
        ) {
            if info.windowID != nil || info.axWindow != nil {
                seenPIDs.insert(info.pid)
            }
            appendUnique(info, to: &result, seenKeys: &seenKeys)
        }

        // 第三轮：仍在运行但没窗口的 App 补一个占位项
        for app in runningApps {
            guard app.processIdentifier != ownPID, app.activationPolicy == .regular else { continue }
            guard !seenPIDs.contains(app.processIdentifier) else { continue }
            let name = app.localizedName ?? "Unknown"
            guard !preferences.isBlacklisted(app: app, appName: name) else { continue }

            let info = WindowInfo(
                id: "bg-\(app.processIdentifier)",
                windowID: nil,
                pid: app.processIdentifier,
                bundleIdentifier: app.bundleIdentifier,
                appName: name,
                title: name,
                icon: app.icon,
                isMinimized: false,
                isHidden: app.isHidden,
                axWindow: nil
            )
            seenPIDs.insert(app.processIdentifier)
            result.append(info)
        }

        // 第四轮：白名单中未启动的 App 预加载占位项
        for whitelistKey in preferences.whitelistedAppKeys {
            let bundleID = whitelistKey.replacingOccurrences(of: "bundle:", with: "")
            guard !bundleID.isEmpty else { continue }
            guard !runningBundleIDs.contains(bundleID) else { continue }
            guard !preferences.isBlacklisted(bundleIdentifier: bundleID) else { continue }

            let name = preferences.displayName(for: whitelistKey)
            let icon: NSImage? = {
                if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                    return NSWorkspace.shared.icon(forFile: url.path)
                }
                return nil
            }()

            let info = WindowInfo(
                id: "wl-\(bundleID)",
                windowID: nil,
                pid: -1,
                bundleIdentifier: bundleID,
                appName: name,
                title: name,
                icon: icon ?? NSImage(systemSymbolName: "app", accessibilityDescription: nil),
                isMinimized: false,
                isHidden: false,
                axWindow: nil
            )
            result.append(info)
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

    private func makeVisibleWindow(from dictionary: [String: Any], axWindowCache: inout [pid_t: [AXUIElement]]) -> WindowInfo? {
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
        let axWindow = matchingAXWindow(pid: pid, windowID: windowID, title: title, axWindowCache: &axWindowCache)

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

    private func restorableAXWindows(
        excluding visibleIDs: Set<CGWindowID>,
        appsOnCurrentSpace: Set<pid_t>,
        runningApps: [NSRunningApplication],
        axWindowCache: inout [pid_t: [AXUIElement]]
    ) -> [WindowInfo] {
        runningApps.flatMap { app -> [WindowInfo] in
            guard app.processIdentifier != ownPID, app.activationPolicy == .regular else { return [] }
            let appName = app.localizedName ?? "Unknown"
            guard !preferences.isBlacklisted(app: app, appName: appName) else { return [] }

            let isOnCurrentSpace = appsOnCurrentSpace.contains(app.processIdentifier)

            let windows = cachedAXWindows(forPID: app.processIdentifier, cache: &axWindowCache)
            PerformanceLog.logDebug(logger, enabled: preferences.enableDebugLogging && windows.isEmpty, "AX windows empty for \(appName)")
            return windows.compactMap { axWindow in
                let isMinimized = AXHelpers.boolAttribute(axWindow, kAXMinimizedAttribute)

                let windowNumber = AXHelpers.intAttribute(axWindow, "AXWindowNumber").map { CGWindowID($0) }
                if let windowNumber, visibleIDs.contains(windowNumber) {
                    return nil
                }

                if isOnCurrentSpace {
                    guard isMinimized || app.isHidden else { return nil }
                }

                let title = AXHelpers.stringAttribute(axWindow, kAXTitleAttribute)
                guard !title.isEmpty || isMinimized || app.isHidden else { return nil }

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

    private func matchingAXWindow(
        pid: pid_t,
        windowID: CGWindowID,
        title: String,
        axWindowCache: inout [pid_t: [AXUIElement]]
    ) -> AXUIElement? {
        let windows = cachedAXWindows(forPID: pid, cache: &axWindowCache)
        if let exact = windows.first(where: { AXHelpers.intAttribute($0, "AXWindowNumber") == Int(windowID) }) {
            return exact
        }
        guard !title.isEmpty else { return nil }
        return windows.first { AXHelpers.stringAttribute($0, kAXTitleAttribute) == title }
    }

    private func cachedAXWindows(forPID pid: pid_t, cache: inout [pid_t: [AXUIElement]]) -> [AXUIElement] {
        if let cached = cache[pid] {
            return cached
        }
        let start = CFAbsoluteTimeGetCurrent()
        let windows = AXHelpers.windows(forPID: pid)
        cache[pid] = windows
        PerformanceLog.logIfSlow(
            logger,
            operation: "axWindows",
            start: start,
            thresholdMs: 35,
            details: "pid=\(pid) count=\(windows.count)"
        )
        return windows
    }

    private func appendUnique(_ info: WindowInfo, to result: inout [WindowInfo], seenKeys: inout Set<String>) {
        let key = info.windowID.map { "\(info.pid)-\($0)" } ?? info.id
        guard !seenKeys.contains(key) else { return }
        seenKeys.insert(key)
        result.append(info)
    }
}
