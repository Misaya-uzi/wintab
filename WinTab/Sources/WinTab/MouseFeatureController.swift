import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Foundation
import OSLog

final class MouseFeatureController {
    private struct PendingDockClick {
        let app: NSRunningApplication
        let startedAt: CFAbsoluteTime
    }

    private let preferences: PreferencesStore
    private let logger = Logger(subsystem: "com.sunshine.wintab", category: "mouse")
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var lastChromeCloseTime: CFAbsoluteTime = 0
    private var lastDockToggleTime: CFAbsoluteTime = 0
    private var pendingDockClick: PendingDockClick?

    init(preferences: PreferencesStore) {
        self.preferences = preferences
    }

    func start() -> Bool {
        if eventTap != nil {
            return true
        }

        let eventMask =
            (CGEventMask(1) << CGEventMask(CGEventType.rightMouseDown.rawValue)) |
            (CGEventMask(1) << CGEventMask(CGEventType.leftMouseDown.rawValue)) |
            (CGEventMask(1) << CGEventMask(CGEventType.leftMouseUp.rawValue))

        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let controller = Unmanaged<MouseFeatureController>.fromOpaque(userInfo).takeUnretainedValue()

            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                controller.enableEventTap()
                return Unmanaged.passUnretained(event)
            }

            return controller.handle(type: type, event: event)
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            logger.error("Failed to create mouse event tap")
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        eventTap = tap
        runLoopSource = source
        enableEventTap()
        logger.info("Mouse feature event tap started")
        return true
    }

    func stop() {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        if let eventTap {
            CFMachPortInvalidate(eventTap)
        }
        runLoopSource = nil
        eventTap = nil
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .rightMouseDown:
            if handleChromeRightMouseDown(event) {
                return nil
            }
        case .leftMouseDown:
            if handleDockLeftMouseDown(event) {
                return nil
            }
        case .leftMouseUp:
            if handleDockLeftMouseUp(event) {
                return nil
            }
        default:
            break
        }
        return Unmanaged.passUnretained(event)
    }

    private func handleChromeRightMouseDown(_ event: CGEvent) -> Bool {
        guard preferences.enableChromeRightClickClosing else { return false }
        guard let app = NSWorkspace.shared.frontmostApplication, isChrome(app) else { return false }

        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastChromeCloseTime > 0.28 else {
            logDebug("Chrome right click ignored by debounce")
            return true
        }

        let point = event.location
        guard isInChromeTabStrip(point: point, pid: app.processIdentifier) else { return false }

        lastChromeCloseTime = now
        sendCommandW()
        logDebug("Chrome tab close triggered")
        return true
    }

    private func handleDockLeftMouseDown(_ event: CGEvent) -> Bool {
        pendingDockClick = nil
        guard preferences.enableDockClickToggle else { return false }

        let points = candidatePoints(for: event)
        guard points.contains(where: isNearScreenEdge(_:)) else { return false }
        guard let targetApp = dockTargetApp(at: points) else { return false }
        guard shouldInterceptDockClick(for: targetApp) else {
            logDebug("Dock click passed through for \(targetApp.localizedName ?? "unknown")")
            return false
        }

        pendingDockClick = PendingDockClick(app: targetApp, startedAt: CFAbsoluteTimeGetCurrent())
        logDebug("Dock click captured for \(targetApp.localizedName ?? "unknown")")
        return true
    }

    private func handleDockLeftMouseUp(_ event: CGEvent) -> Bool {
        guard preferences.enableDockClickToggle else {
            pendingDockClick = nil
            return false
        }

        guard let pendingDockClick else {
            return false
        }
        self.pendingDockClick = nil

        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastDockToggleTime > 0.32 else {
            logDebug("Dock click ignored by debounce")
            return true
        }

        guard now - pendingDockClick.startedAt < 1.2 else {
            logDebug("Dock click ignored because press duration was too long")
            return true
        }

        lastDockToggleTime = now
        toggle(app: pendingDockClick.app)
        logDebug("Dock toggle triggered for \(pendingDockClick.app.localizedName ?? "unknown")")
        return true
    }

    private func shouldInterceptDockClick(for app: NSRunningApplication) -> Bool {
        app.isActive && hasVisibleWindow(app: app)
    }

    private func isChrome(_ app: NSRunningApplication) -> Bool {
        switch app.bundleIdentifier {
        case "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.dev", "com.google.Chrome.canary":
            return true
        default:
            return false
        }
    }

    private func isInChromeTabStrip(point: CGPoint, pid: pid_t) -> Bool {
        guard let bounds = frontWindowBounds(for: pid) else { return false }
        let topInset: CGFloat = 6
        let tabStripHeight: CGFloat = 46
        let trafficLightWidth: CGFloat = 86

        let minX = bounds.minX + trafficLightWidth
        let maxX = bounds.maxX - 8
        let minY = bounds.minY + topInset
        let maxY = bounds.minY + tabStripHeight

        return point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
    }

    private func frontWindowBounds(for pid: pid_t) -> CGRect? {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }

        for item in list {
            guard
                let ownerPID = item[kCGWindowOwnerPID as String] as? NSNumber,
                let layer = item[kCGWindowLayer as String] as? NSNumber,
                ownerPID.int32Value == pid,
                layer.intValue == 0,
                let boundsDict = item[kCGWindowBounds as String] as? [String: Any]
            else {
                continue
            }

            let x = boundsDict["X"] as? CGFloat ?? 0
            let y = boundsDict["Y"] as? CGFloat ?? 0
            let width = boundsDict["Width"] as? CGFloat ?? 0
            let height = boundsDict["Height"] as? CGFloat ?? 0
            guard width > 100, height > 100 else { continue }
            return CGRect(x: x, y: y, width: width, height: height)
        }
        return nil
    }

    private func sendCommandW() {
        let source = CGEventSource(stateID: .hidSystemState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_W), keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_W), keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }

    private func candidatePoints(for event: CGEvent) -> [CGPoint] {
        var points = [event.location, NSEvent.mouseLocation]
        if let mainHeight = NSScreen.screens.map(\.frame.maxY).max() {
            points.append(CGPoint(x: event.location.x, y: mainHeight - event.location.y))
        }

        var seen = Set<String>()
        return points.filter { point in
            let key = "\(Int(point.x))-\(Int(point.y))"
            if seen.contains(key) { return false }
            seen.insert(key)
            return true
        }
    }

    private func isNearScreenEdge(_ point: CGPoint) -> Bool {
        let band: CGFloat = 110
        return NSScreen.screens.contains { screen in
            let frame = screen.frame
            guard frame.insetBy(dx: -2, dy: -2).contains(point) else { return false }
            return point.y <= frame.minY + band ||
                point.y >= frame.maxY - band ||
                point.x <= frame.minX + band ||
                point.x >= frame.maxX - band
        }
    }

    private func dockTargetApp(at points: [CGPoint]) -> NSRunningApplication? {
        let systemWide = AXUIElementCreateSystemWide()

        for point in points {
            var element: AXUIElement?
            let result = AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(point.y), &element)
            guard result == .success, let element else { continue }

            if let app = runningApp(fromDockElement: element) {
                return app
            }
        }
        return nil
    }

    private func runningApp(fromDockElement element: AXUIElement) -> NSRunningApplication? {
        var current: AXUIElement? = element
        for _ in 0..<5 {
            guard let candidate = current else { break }

            if let url = AXHelpers.attribute(candidate, "AXURL") as? URL,
               let app = runningApp(forBundleURL: url) {
                return app
            }

            let names = [
                AXHelpers.stringAttribute(candidate, kAXTitleAttribute),
                AXHelpers.stringAttribute(candidate, kAXDescriptionAttribute),
                AXHelpers.stringAttribute(candidate, kAXHelpAttribute)
            ]

            for name in names.map(cleanDockTitle(_:)) where !name.isEmpty {
                if let app = runningApp(named: name) {
                    return app
                }
            }

            guard let parent = AXHelpers.attribute(candidate, kAXParentAttribute) else { break }
            current = (parent as! AXUIElement)
        }
        return nil
    }

    private func runningApp(forBundleURL url: URL) -> NSRunningApplication? {
        let bundleIdentifier = Bundle(url: url)?.bundleIdentifier
        return NSWorkspace.shared.runningApplications.first { app in
            if let bundleIdentifier, app.bundleIdentifier == bundleIdentifier {
                return true
            }
            return app.bundleURL == url
        }
    }

    private func runningApp(named name: String) -> NSRunningApplication? {
        NSWorkspace.shared.runningApplications.first { app in
            app.activationPolicy == .regular && app.localizedName == name
        }
    }

    private func cleanDockTitle(_ value: String) -> String {
        value
            .replacingOccurrences(of: "，", with: ",")
            .components(separatedBy: ",")
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private func toggle(app: NSRunningApplication) {
        if app.isActive && hasVisibleWindow(app: app) {
            switch preferences.dockClickMode {
            case .hide:
                app.hide()
            case .minimize:
                minimizeWindows(app: app)
            }
            return
        }

        app.unhide()
        restoreFirstMinimizedWindow(app: app)
        app.activate(options: [.activateIgnoringOtherApps])
    }

    private func hasVisibleWindow(app: NSRunningApplication) -> Bool {
        guard !app.isHidden else { return false }
        return AXHelpers.windows(forPID: app.processIdentifier).contains { window in
            !AXHelpers.boolAttribute(window, kAXMinimizedAttribute)
        }
    }

    private func minimizeWindows(app: NSRunningApplication) {
        for window in AXHelpers.windows(forPID: app.processIdentifier) {
            AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
        }
    }

    private func restoreFirstMinimizedWindow(app: NSRunningApplication) {
        for window in AXHelpers.windows(forPID: app.processIdentifier) {
            if AXHelpers.boolAttribute(window, kAXMinimizedAttribute) {
                AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
                AXUIElementPerformAction(window, kAXRaiseAction as CFString)
                return
            }
        }
    }

    private func enableEventTap() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: true)
        }
    }

    private func logDebug(_ message: String) {
        guard preferences.enableDebugLogging else { return }
        logger.info("\(message, privacy: .public)")
    }
}
