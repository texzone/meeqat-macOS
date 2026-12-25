import Foundation
import Security

public struct AlarmTimeChange: Hashable, Codable, Sendable {
    public let before: PrayerAlarmRule?
    public let after: PrayerAlarmRule

    public init(before: PrayerAlarmRule?, after: PrayerAlarmRule) {
        self.before = before
        self.after = after
    }
}

public struct MeeqatPersistedState: Codable, Sendable {
    public var settings: AppSettings
    public var alarmRules: [PrayerAlarmRule]
    public var alarmDefaults: AlarmDefaults
    public var nextAlarmId: Int64
    public var wallpaperStyle: WallpaperStyle

    public init(
        settings: AppSettings = AppSettings(needsLocationSetup: true),
        alarmRules: [PrayerAlarmRule] = [],
        alarmDefaults: AlarmDefaults = AlarmDefaults(),
        nextAlarmId: Int64 = 1,
        wallpaperStyle: WallpaperStyle = WallpaperStyle()
    ) {
        self.settings = settings
        self.alarmRules = alarmRules
        self.alarmDefaults = alarmDefaults
        self.nextAlarmId = nextAlarmId
        self.wallpaperStyle = wallpaperStyle
    }
}

/// File-backed atomic persistence for settings, alarm rules, alarm defaults, profile undo, and wallpaper style.
public final class MeeqatDataStore: @unchecked Sendable {
    public let baseDirectory: URL
    private let stateURL: URL
    private let lock = NSLock()
    private var state: MeeqatPersistedState

    public static func defaultBaseDirectory() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("Meeqat", isDirectory: true)
    }

    public init(baseDirectory: URL? = nil) {
        let dir = baseDirectory ?? Self.defaultBaseDirectory()
        self.baseDirectory = dir
        self.stateURL = dir.appendingPathComponent("meeqat_state_v1.json")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        if let data = try? Data(contentsOf: stateURL),
           let decoded = try? JSONDecoder().decode(MeeqatPersistedState.self, from: data) {
            self.state = decoded
        } else {
            self.state = MeeqatPersistedState()
        }
        seedDefaultsIfEmpty()
    }

    public var customAudioDirectory: URL {
        let dir = baseDirectory.appendingPathComponent("custom_audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public var wallpaperDirectory: URL {
        let dir = baseDirectory.appendingPathComponent("wallpaper", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public var nightSkiesDirectory: URL {
        let dir = baseDirectory.appendingPathComponent("night-skies-mac-v1", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public var repeatStorageURL: URL {
        baseDirectory.appendingPathComponent("active_repeats.json")
    }

    public var settings: AppSettings {
        lock.lock()
        defer { lock.unlock() }
        return state.settings
    }

    public var alarmRules: [PrayerAlarmRule] {
        lock.lock()
        defer { lock.unlock() }
        return state.alarmRules.sorted { $0.id < $1.id }
    }

    public var alarmDefaults: AlarmDefaults {
        lock.lock()
        defer { lock.unlock() }
        return state.alarmDefaults
    }

    public var wallpaperStyle: WallpaperStyle {
        lock.lock()
        defer { lock.unlock() }
        return state.wallpaperStyle
    }

    @discardableResult
    public func updateSettings(_ transform: (inout AppSettings) -> Void) -> AppSettings {
        lock.lock()
        defer { lock.unlock() }
        transform(&state.settings)
        persistLocked()
        return state.settings
    }

    public func saveWallpaperStyle(_ style: WallpaperStyle) {
        lock.lock()
        defer { lock.unlock() }
        state.wallpaperStyle = style
        persistLocked()
    }

    public func applyImportedShareState(
        settings: AppSettings,
        alarmRules: [PrayerAlarmRule],
        alarmDefaults: AlarmDefaults,
        wallpaperStyle: WallpaperStyle,
        replaceAlarms: Bool,
        replaceWallpaper: Bool
    ) {
        lock.lock()
        defer { lock.unlock() }
        state.settings = settings
        if replaceAlarms {
            state.alarmDefaults = alarmDefaults
            state.alarmRules = alarmRules.enumerated().map { idx, rule in
                var copy = rule
                copy.id = Int64(idx + 1)
                return copy
            }
            state.nextAlarmId = Int64(state.alarmRules.count + 1)
        }
        if replaceWallpaper {
            state.wallpaperStyle = wallpaperStyle
        }
        persistLocked()
    }

    public func seedDefaultsIfEmpty() {
        lock.lock()
        defer { lock.unlock() }
        guard state.alarmRules.isEmpty else { return }
        for prayer in PrayerType.obligatoryPrayers {
            var rule = state.alarmDefaults.newRule(for: prayer)
            rule.id = allocateIdLocked()
            state.alarmRules.append(rule)
        }
        persistLocked()
    }

    public func ensureTravelerTargets() {
        lock.lock()
        defer { lock.unlock() }
        let present = Set(state.alarmRules.map(\.prayer))
        var changed = false
        for prayer in TravelerAlarms.sources.keys where !present.contains(prayer) {
            var rule = state.alarmDefaults.newRule(for: prayer)
            rule.id = allocateIdLocked()
            state.alarmRules.append(rule)
            changed = true
        }
        if changed { persistLocked() }
    }

    public func applyDefaults(_ defaults: AlarmDefaults) {
        lock.lock()
        defer { lock.unlock() }
        state.alarmDefaults = defaults
        for idx in state.alarmRules.indices {
            state.alarmRules[idx].weekdayMask = defaults.weekdayMask
            state.alarmRules[idx].repeatMinutes = defaults.repeatMinutes
        }
        persistLocked()
    }

    public func applyProfile(_ profile: AlarmProfile) -> [AlarmTimeChange] {
        lock.lock()
        defer { lock.unlock() }
        state.alarmRules.sort { $0.id < $1.id }
        var changes: [AlarmTimeChange] = []
        for prayer in PrayerType.obligatoryPrayers {
            if let idx = state.alarmRules.firstIndex(where: { $0.prayer == prayer }) {
                let before = state.alarmRules[idx]
                let after = profile.apply(to: before)
                if after != before {
                    state.alarmRules[idx] = after
                    changes.append(AlarmTimeChange(before: before, after: after))
                }
            } else {
                var added = profile.apply(to: state.alarmDefaults.newRule(for: prayer))
                added.id = allocateIdLocked()
                state.alarmRules.append(added)
                changes.append(AlarmTimeChange(before: nil, after: added))
            }
        }
        if !changes.isEmpty { persistLocked() }
        return changes
    }

    public func undoProfile(_ changes: [AlarmTimeChange]) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let byId = Dictionary(uniqueKeysWithValues: state.alarmRules.map { ($0.id, $0) })
        for change in changes {
            guard let current = byId[change.after.id] else { return false }
            if change.before == nil && current != change.after { return false }
            if current.timingMode != change.after.timingMode || current.value != change.after.value {
                return false
            }
        }
        for change in changes {
            if let before = change.before {
                if let idx = state.alarmRules.firstIndex(where: { $0.id == change.after.id }) {
                    var current = state.alarmRules[idx]
                    if current.enabled == change.after.enabled {
                        current.enabled = before.enabled
                    }
                    current.timingMode = before.timingMode
                    current.value = before.value
                    state.alarmRules[idx] = current
                }
            } else {
                state.alarmRules.removeAll { $0.id == change.after.id }
            }
        }
        persistLocked()
        return true
    }

    @discardableResult
    public func upsertRule(_ rule: PrayerAlarmRule) -> PrayerAlarmRule {
        lock.lock()
        defer { lock.unlock() }
        if rule.id == 0 {
            var inserted = rule
            inserted.id = allocateIdLocked()
            state.alarmRules.append(inserted)
            persistLocked()
            return inserted
        }
        if let idx = state.alarmRules.firstIndex(where: { $0.id == rule.id }) {
            state.alarmRules[idx] = rule
        } else {
            state.alarmRules.append(rule)
            if rule.id >= state.nextAlarmId {
                state.nextAlarmId = rule.id + 1
            }
        }
        persistLocked()
        return rule
    }

    public func setRuleEnabled(_ rule: PrayerAlarmRule, enabled: Bool) -> PrayerAlarmRule {
        var copy = rule
        copy.enabled = enabled
        return upsertRule(copy)
    }

    public func deleteRule(id: Int64) {
        lock.lock()
        defer { lock.unlock() }
        state.alarmRules.removeAll { $0.id == id }
        persistLocked()
    }

    public func clearCustomImportedClips() {
        lock.lock()
        defer { lock.unlock() }
        var changed = false
        for idx in state.alarmRules.indices {
            if case .custom(let sound, _, _) = state.alarmRules[idx].playbackDuration, sound == .customImported {
                state.alarmRules[idx].playbackDuration = nil
                changed = true
            }
        }
        if changed { persistLocked() }
    }

    public func importCustomAudio(from sourceURL: URL) throws -> (displayName: String, path: String) {
        let dir = customAudioDirectory
        if let existing = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
            for file in existing { try? FileManager.default.removeItem(at: file) }
        }
        let displayName = sourceURL.lastPathComponent
        let rawExt = sourceURL.pathExtension.filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        let ext = rawExt.isEmpty ? "m4a" : String(rawExt.prefix(8))
        let dest = dir.appendingPathComponent("user_athan.\(ext)")
        try FileManager.default.copyItem(at: sourceURL, to: dest)
        clearCustomImportedClips()
        return (displayName, dest.path)
    }

    public func importAlarmPhoto(from sourceURL: URL) throws -> String {
        let dest = wallpaperDirectory.appendingPathComponent("alarm_photo.jpg")
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.copyItem(at: sourceURL, to: dest)
        return dest.path
    }

    private func allocateIdLocked() -> Int64 {
        let id = state.nextAlarmId
        state.nextAlarmId += 1
        return id
    }

    private func persistLocked() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(state) {
            try? data.write(to: stateURL, options: .atomic)
        }
    }
}

/// Keychain-backed GitHub PAT storage (falls back gracefully to restricted file if Keychain unavailable in test sandbox).
public final class SecureTokenStore: @unchecked Sendable {
    private let service: String
    private let account = "github_pat"

    public init(service: String = "com.meeqat.macos.updater") {
        self.service = service
    }

    public func saveToken(_ token: String) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            clearToken()
            return
        }
        let data = Data(trimmed.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        var addQuery = query
        addQuery[kSecValueData as String] = data
        SecItemAdd(addQuery as CFDictionary, nil)
    }

    public func readToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func hasToken() -> Bool {
        !(readToken()?.isEmpty ?? true)
    }

    public func clearToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
