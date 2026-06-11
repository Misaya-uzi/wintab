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
    private var activeEventMask: CGEventMask = 0
    private var lastChromeCloseTime: CFAbsoluteTime = 0
    private var lastDockToggleTime: CFAbsoluteTime = 0
    private var pendingDockClick: PendingDockClick?

    init(preferences: PreferencesStore) {
        self.preferences = preferences
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(settingsDidChange),
            name: PreferencesStore.settingsDidChange,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        stop()
    }

    func start() -> Bool {
        start(restartIfNeeded: false)
    }

    private func start(restartIfNeeded: Bool) -> Bool {
        let eventMask = desiredEventMask()
        guard eventMask != 0 else {
            stop()
            logger.info("Mouse feature event tap skipped because all mouse features are disabled")
            return true
        }

        if eventTap != nil {
            if activeEventMask == eventMask {
                return true
            }
            guard restartIfNeeded else {
                return true
            }
            stop()
        }

        if eventTap != nil {
            return true
        }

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
        activeEventMask = eventMask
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
        activeEventMask = 0
    }

    @objc private func settingsDidChange() {
        _ = start(restartIfNeeded: true)
    }

    private func desiredEventMask() -> CGEventMask {
        var eventMask: CGEventMask = 0
        if preferences.enableChromeRightClickClosing {
            eventMask |= CGEventMask(1) << CGEventMask(CGEventType.rightMouseDown.rawValue)
        }
        if preferences.enableDockClickToggle {
            eventMask |= CGEventMask(1) << CGEventMask(CGEventType.leftMouseDown.rawValue)
            eventMask |= CGEventMask(1) << CGEventMask(CGEventType.leftMouseUp.rawValue)
        }
        return eventMask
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

        let frontmostApp = NSWorkspace.shared.frontmostApplication
        let points = candidatePoints(for: event)
        guard isNearDock(points: points) else {
            logDebug("Dock click ignored outside Dock points=\(points.map { "\(Int($0.x)),\(Int($0.y))" }.joined(separator: ";"))")
            return false
        }

        let startedAt = CFAbsoluteTimeGetCurrent()
        let targetApp = dockTargetApp(at: points)
        let targetName = targetApp?.localizedName ?? "none"
        let frontmostName = frontmostApp?.localizedName ?? "none"
        PerformanceLog.logIfSlow(
            logger,
            operation: "dockHitTest",
            start: startedAt,
            thresholdMs: 35,
            details: "target=\(targetName) frontmost=\(frontmostName)"
        )

        guard let targetApp else { return false }
        guard shouldHideDockTarget(targetApp, frontmostApp: frontmostApp) else {
            logDebug("Dock click passed through for \(targetName) frontmost=\(frontmostName)")
            return false
        }
        pendingDockClick = PendingDockClick(app: targetApp, startedAt: startedAt)
        logDebug("Dock click captured for \(targetName) frontmost=\(frontmostName)")
        return true
    }

    private func handleDockLeftMouseUp(_ event: CGEvent) -> Bool {
        guard preferences.enableDockClickToggle else {
            pendingDockClick = nil
            return false
        }

        guard let click = pendingDockClick else {
            return false
        }
        self.pendingDockClick = nil

        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastDockToggleTime > 0.32 else {
            logDebug("Dock click ignored by debounce")
            return true
        }

        guard now - click.startedAt < 1.2 else {
            logDebug("Dock click ignored because press duration was too long")
            return true
        }

        lastDockToggleTime = now
        DispatchQueue.main.async { [weak self] in
            self?.hide(app: click.app)
        }
        logDebug("Dock hide triggered for \(click.app.localizedName ?? "unknown")")
        return true
    }

    private func shouldHideDockTarget(_ targetApp: NSRunningApplication, frontmostApp: NSRunningApplication?) -> Bool {
        guard let frontmostApp, !targetApp.isHidden else { return false }
        if targetApp.processIdentifier == frontmostApp.processIdentifier {
            return true
        }
        if let targetBundle = targetApp.bundleIdentifier,
           let frontmostBundle = frontmostApp.bundleIdentifier,
           targetBundle == frontmostBundle {
            return true
        }
        return false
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
        let start = CFAbsoluteTimeGetCurrent()
        var result: CGRect?
        defer {
            PerformanceLog.logIfSlow(
                logger,
                operation: "chromeFrontWindowBounds",
                start: start,
                thresholdMs: 20,
                details: "pid=\(pid) found=\(result != nil)"
            )
        }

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
            result = CGRect(x: x, y: y, width: width, height: height)
            return result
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

    private func isNearDock(points: [CGPoint]) -> Bool {
        for screen in NSScreen.screens {
            let bottomMargin: CGFloat = 120
            for point in points {
                if point.x >= screen.frame.minX, point.x <= screen.frame.maxX,
                   point.y >= screen.frame.maxY - bottomMargin, point.y <= screen.frame.maxY {
                    return true
                }
            }
        }
        return false
    }

    private func candidatePoints(for event: CGEvent) -> [CGPoint] {
        [event.location]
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
            guard isDockElement(candidate) else {
                guard let parent = AXHelpers.attribute(candidate, kAXParentAttribute) else { break }
                current = (parent as! AXUIElement)
                continue
            }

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

    private func isDockElement(_ element: AXUIElement) -> Bool {
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success else { return false }
        return NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == "com.apple.dock"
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

    private func hide(app: NSRunningApplication) {
        app.hide()
    }

    private func enableEventTap() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: true)
        }
    }

    private func logDebug(_ message: String) {
        PerformanceLog.logDebug(logger, enabled: preferences.enableDebugLogging, message)
    }
}
