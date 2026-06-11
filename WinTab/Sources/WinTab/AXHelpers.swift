import ApplicationServices
import Foundation

enum AXHelpers {
    private static let messagingTimeout: Float = 0.35

    static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        guard result == .success else { return nil }
        return value
    }

    static func stringAttribute(_ element: AXUIElement, _ name: String) -> String {
        attribute(element, name) as? String ?? ""
    }

    static func boolAttribute(_ element: AXUIElement, _ name: String) -> Bool {
        attribute(element, name) as? Bool ?? false
    }

    static func intAttribute(_ element: AXUIElement, _ name: String) -> Int? {
        if let number = attribute(element, name) as? NSNumber {
            return number.intValue
        }
        return nil
    }

    static func windows(forPID pid: pid_t) -> [AXUIElement] {
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElement, messagingTimeout)
        guard let value = attribute(appElement, kAXWindowsAttribute) else { return [] }
        let windows = value as? [AXUIElement] ?? []
        for window in windows {
            AXUIElementSetMessagingTimeout(window, messagingTimeout)
        }
        return windows
    }
}
