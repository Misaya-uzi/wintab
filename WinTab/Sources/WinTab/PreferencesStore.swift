import AppKit
import Foundation

final class PreferencesStore {
    static let blacklistDidChange = Notification.Name("WinTabBlacklistDidChange")
    static let whitelistDidChange = Notification.Name("WinTabWhitelistDidChange")
    static let settingsDidChange = Notification.Name("WinTabSettingsDidChange")

    private let defaults: UserDefaults
    private let blacklistKey = "blacklistedAppKeys"
    private let whitelistKey = "whitelistedAppKeys"
    private let winTabSwitchingKey = "enableWinTabSwitching"
    private let chromeRightClickKey = "enableChromeRightClickClosing"
    private let dockClickToggleKey = "enableDockClickToggle"
    private let debugLoggingKey = "enableDebugLogging"
    private let builtInBlacklist: Set<String> = [
        "bundle:com.sunshine.wintab"
    ]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var blacklistedAppKeys: Set<String> {
        Set(defaults.stringArray(forKey: blacklistKey) ?? [])
    }

    var whitelistedAppKeys: Set<String> {
        Set(defaults.stringArray(forKey: whitelistKey) ?? [])
    }

    func isWhitelisted(bundleIdentifier: String) -> Bool {
        whitelistedAppKeys.contains("bundle:\(bundleIdentifier)")
    }

    func setWhitelisted(bundleIdentifier: String, isWhitelisted: Bool) {
        var keys = whitelistedAppKeys
        let key = "bundle:\(bundleIdentifier)"
        if isWhitelisted {
            keys.insert(key)
        } else {
            keys.remove(key)
        }
        defaults.set(Array(keys).sorted(), forKey: whitelistKey)
        NotificationCenter.default.post(name: Self.whitelistDidChange, object: self)
    }

    var enableWinTabSwitching: Bool {
        get { bool(forKey: winTabSwitchingKey, defaultValue: true) }
        set { set(newValue, forKey: winTabSwitchingKey) }
    }

    var enableChromeRightClickClosing: Bool {
        get { bool(forKey: chromeRightClickKey, defaultValue: false) }
        set { set(newValue, forKey: chromeRightClickKey) }
    }

    var enableDockClickToggle: Bool {
        get { bool(forKey: dockClickToggleKey, defaultValue: false) }
        set { set(newValue, forKey: dockClickToggleKey) }
    }

    var enableDebugLogging: Bool {
        get { bool(forKey: debugLoggingKey, defaultValue: false) }
        set { set(newValue, forKey: debugLoggingKey) }
    }

    func isBlacklisted(bundleIdentifier: String) -> Bool {
        let key = "bundle:\(bundleIdentifier)"
        return builtInBlacklist.contains(key) || blacklistedAppKeys.contains(key)
    }

    func isBlacklisted(app: NSRunningApplication, appName: String? = nil) -> Bool {
        let keys = keys(for: app, appName: appName)
        return !builtInBlacklist.isDisjoint(with: keys) || !blacklistedAppKeys.isDisjoint(with: keys)
    }

    func setBlacklisted(_ isBlacklisted: Bool, app: NSRunningApplication, appName: String? = nil) {
        guard let key = primaryKey(for: app, appName: appName) else { return }
        setBlacklisted(isBlacklisted, key: key)
    }

    func setBlacklisted(_ isBlacklisted: Bool, key: String) {
        var keys = blacklistedAppKeys
        if isBlacklisted {
            keys.insert(key)
        } else {
            keys.remove(key)
        }
        save(keys)
    }

    func removeAllBlacklist() {
        save([])
    }

    func removeBlacklistedAppsNotCurrentlyRunning(from apps: [NSRunningApplication]) -> Int {
        let runningKeys = Set(apps.flatMap { keys(for: $0, appName: $0.localizedName) })
        let before = blacklistedAppKeys
        let after = before.filter { runningKeys.contains($0) }
        save(after)
        return before.count - after.count
    }

    func primaryKey(for app: NSRunningApplication, appName: String? = nil) -> String? {
        if let bundleIdentifier = app.bundleIdentifier, !bundleIdentifier.isEmpty {
            return "bundle:\(bundleIdentifier)"
        }
        let resolvedName = appName ?? app.localizedName
        guard let resolvedName, !resolvedName.isEmpty else { return nil }
        return "name:\(resolvedName)"
    }

    func keys(for app: NSRunningApplication, appName: String? = nil) -> Set<String> {
        var keys = Set<String>()
        if let bundleIdentifier = app.bundleIdentifier, !bundleIdentifier.isEmpty {
            keys.insert("bundle:\(bundleIdentifier)")
        }
        if let appName, !appName.isEmpty {
            keys.insert("name:\(appName)")
        } else if let localizedName = app.localizedName, !localizedName.isEmpty {
            keys.insert("name:\(localizedName)")
        }
        return keys
    }

    var whitelistedBundleIDs: [String] {
        whitelistedAppKeys.compactMap { key in
            let bid = key.replacingOccurrences(of: "bundle:", with: "")
            return bid.isEmpty ? nil : bid
        }
    }

    func removeAllWhitelist() {
        defaults.set([] as [String], forKey: whitelistKey)
        NotificationCenter.default.post(name: Self.whitelistDidChange, object: self)
    }

    func removeWhitelistedAppsNotInstalled() -> Int {
        let before = whitelistedAppKeys
        let after = before.filter { key in
            let bid = key.replacingOccurrences(of: "bundle:", with: "")
            return NSWorkspace.shared.urlForApplication(withBundleIdentifier: bid) != nil
        }
        defaults.set(Array(after).sorted(), forKey: whitelistKey)
        if before != after {
            NotificationCenter.default.post(name: Self.whitelistDidChange, object: self)
        }
        return before.count - after.count
    }

    func displayName(for key: String) -> String {
        key
            .replacingOccurrences(of: "bundle:", with: "")
            .replacingOccurrences(of: "name:", with: "")
    }

    private func save(_ keys: Set<String>) {
        defaults.set(Array(keys).sorted(), forKey: blacklistKey)
        NotificationCenter.default.post(name: Self.blacklistDidChange, object: self)
    }

    private func bool(forKey key: String, defaultValue: Bool) -> Bool {
        guard defaults.object(forKey: key) != nil else { return defaultValue }
        return defaults.bool(forKey: key)
    }

    private func set(_ value: Bool, forKey key: String) {
        defaults.set(value, forKey: key)
        NotificationCenter.default.post(name: Self.settingsDidChange, object: self)
    }

    private func set(_ value: String, forKey key: String) {
        defaults.set(value, forKey: key)
        NotificationCenter.default.post(name: Self.settingsDidChange, object: self)
    }
}
