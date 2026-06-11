import AppKit
import Carbon.HIToolbox
import CoreGraphics
import Foundation
import OSLog

final class KeyboardController {
    private let preferences: PreferencesStore
    private let enumerator: WindowEnumerator
    private let panel: SwitcherPanel
    private let focuser: WindowFocuser
    private let logger = Logger(subsystem: "com.sunshine.wintab", category: "keyboard")
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var commandWasDown = false

    init(preferences: PreferencesStore, enumerator: WindowEnumerator, panel: SwitcherPanel, focuser: WindowFocuser) {
        self.preferences = preferences
        self.enumerator = enumerator
        self.panel = panel
        self.focuser = focuser
    }

    func start() -> Bool {
        if eventTap != nil {
            return true
        }

        let eventMask =
            (CGEventMask(1) << CGEventMask(CGEventType.keyDown.rawValue)) |
            (CGEventMask(1) << CGEventMask(CGEventType.flagsChanged.rawValue))

        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let controller = Unmanaged<KeyboardController>.fromOpaque(userInfo).takeUnretainedValue()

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
            logger.error("Failed to create event tap")
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        eventTap = tap
        runLoopSource = source
        enableEventTap()
        logger.info("Keyboard event tap started")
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
        case .keyDown:
            return handleKeyDown(event)
        case .flagsChanged:
            return handleFlagsChanged(event)
        default:
            return Unmanaged.passUnretained(event)
        }
    }

    private func handleKeyDown(_ event: CGEvent) -> Unmanaged<CGEvent>? {
        guard preferences.enableWinTabSwitching else {
            return Unmanaged.passUnretained(event)
        }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags
        let commandDown = flags.contains(.maskCommand)

        if keyCode == UInt16(kVK_Tab), commandDown {
            commandWasDown = true
            advanceSelection(reverse: flags.contains(.maskShift))
            return nil
        }

        if keyCode == UInt16(kVK_Escape), panel.isVisible {
            panel.close()
            commandWasDown = false
            return nil
        }

        return Unmanaged.passUnretained(event)
    }

    private func handleFlagsChanged(_ event: CGEvent) -> Unmanaged<CGEvent>? {
        guard preferences.enableWinTabSwitching else {
            if panel.isVisible {
                panel.close()
            }
            commandWasDown = false
            return Unmanaged.passUnretained(event)
        }

        let commandDown = event.flags.contains(.maskCommand)
        if commandWasDown, !commandDown, panel.isVisible {
            let releaseTime = CFAbsoluteTimeGetCurrent()
            commitSelection(releaseTime: releaseTime)
            commandWasDown = false
        } else if commandDown {
            commandWasDown = true
        }
        return Unmanaged.passUnretained(event)
    }

    private func advanceSelection(reverse: Bool) {
        if panel.isVisible {
            panel.moveSelection(by: reverse ? -1 : 1)
            return
        }

        let start = CFAbsoluteTimeGetCurrent()
        let windows = enumerator.currentDesktopWindows()
        guard !windows.isEmpty else { return }
        panel.show(windows: windows)
        if reverse {
            panel.moveSelection(by: -2)
        }
        PerformanceLog.logIfSlow(
            logger,
            operation: "openSwitcher",
            start: start,
            thresholdMs: 80,
            details: "windows=\(windows.count) reverse=\(reverse)"
        )
    }

    private func commitSelection(releaseTime: CFAbsoluteTime) {
        guard let window = panel.selectedWindow else {
            panel.close()
            return
        }
        panel.close()
        focuser.focus(window, releaseTime: releaseTime)
    }

    private func enableEventTap() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: true)
        }
    }
}
