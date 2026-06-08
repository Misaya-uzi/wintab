import AppKit
import ApplicationServices

struct WindowInfo: Identifiable {
    let id: String
    let windowID: CGWindowID?
    let pid: pid_t
    let bundleIdentifier: String?
    let appName: String
    let title: String
    let icon: NSImage?
    let isMinimized: Bool
    let isHidden: Bool
    let axWindow: AXUIElement?

    var displayTitle: String {
        title.isEmpty ? appName : title
    }
}
