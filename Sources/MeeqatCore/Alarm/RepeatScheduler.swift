import Foundation

public struct RepeatSpec: Hashable, Codable, Sendable {
    public let key: String
    public let minutes: Int
    public let endMillis: Int64
    public let windowStartMillis: Int64

    public var isAlarm: Bool { key.hasPrefix("alarm/") }

    public init(key: String, minutes: Int, endMillis: Int64, windowStartMillis: Int64 = 0) {
        self.key = key
        self.minutes = minutes
        self.endMillis = endMillis
        self.windowStartMillis = windowStartMillis
    }

    private enum CodingKeys: String, CodingKey {
        case key, minutes, endMillis, windowStartMillis
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.key = try c.decode(String.self, forKey: .key)
        self.minutes = try c.decode(Int.self, forKey: .minutes)
        self.endMillis = try c.decode(Int64.self, forKey: .endMillis)
        self.windowStartMillis = try c.decodeIfPresent(Int64.self, forKey: .windowStartMillis) ?? 0
    }

    public static func alarm(id: Int64, start: Date, minutes: Int, end: Date, windowStart: Date? = nil) -> RepeatSpec {
        let startMs = Int64((start.timeIntervalSince1970 * 1000.0).rounded())
        let endMs = Int64((end.timeIntervalSince1970 * 1000.0).rounded())
        let winStartMs = windowStart.map { Int64(($0.timeIntervalSince1970 * 1000.0).rounded()) } ?? 0
        return RepeatSpec(key: "alarm/\(id)/\(startMs)", minutes: minutes, endMillis: endMs, windowStartMillis: winStartMs)
    }

    public static func notification(prayer: PrayerType, start: Date, minutes: Int, end: Date) -> RepeatSpec {
        let startMs = Int64((start.timeIntervalSince1970 * 1000.0).rounded())
        let endMs = Int64((end.timeIntervalSince1970 * 1000.0).rounded())
        return RepeatSpec(key: "notification/\(prayer.storageKey)/\(startMs)", minutes: minutes, endMillis: endMs, windowStartMillis: startMs)
    }
}

public struct PendingRepeat: Hashable, Codable, Identifiable, Sendable {
    public let key: String
    public let dueMillis: Int64
    public let snoozed: Bool
    public let spec: RepeatSpec

    public var id: String { key }
    public var at: Date { Date(timeIntervalSince1970: Double(dueMillis) / 1000.0) }

    public init(key: String, dueMillis: Int64, snoozed: Bool = false, spec: RepeatSpec) {
        self.key = key
        self.dueMillis = dueMillis
        self.snoozed = snoozed
        self.spec = spec
    }

    public func forRule(_ id: Int64) -> Bool {
        key.hasPrefix("alarm/\(id)/")
    }

    public func forNotification(_ prayer: PrayerType) -> Bool {
        key.hasPrefix("notification/\(prayer.storageKey)/")
    }
}

public struct ActiveAlarmPayload: Hashable, Codable, Sendable {
    public let ruleId: Int64
    public let prayer: PrayerType
    public let prayerName: String
    public let ruleDescription: String
    public let customLabel: String
    public let progressDisplay: AlertProgressDisplay
    public let isSnoozed: Bool
    public let sound: MeeqatSound
    public let playbackDuration: AlarmPlaybackDuration
    public let crescendo: Bool
    public let snoozeMinutes: Int
    public let snoozeOptions: SnoozeOptions
    public let background: AlarmBackground
    public let alarmSky: String?
    public let alarmPhotoPath: String?
    public let todayTheme: TodayTheme
    public let dynamicSkyTheme: Bool
    public let customAudioFilePath: String?
    public let occurrence: RepeatSpec
    public let isTest: Bool
    public let triggeredAtMillis: Int64

    public init(
        ruleId: Int64,
        prayer: PrayerType,
        prayerName: String,
        ruleDescription: String,
        customLabel: String = "",
        progressDisplay: AlertProgressDisplay = .both,
        isSnoozed: Bool = false,
        sound: MeeqatSound,
        playbackDuration: AlarmPlaybackDuration,
        crescendo: Bool,
        snoozeMinutes: Int,
        snoozeOptions: SnoozeOptions,
        background: AlarmBackground,
        alarmSky: String?,
        alarmPhotoPath: String?,
        todayTheme: TodayTheme,
        dynamicSkyTheme: Bool,
        customAudioFilePath: String?,
        occurrence: RepeatSpec,
        isTest: Bool = false,
        triggeredAtMillis: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.ruleId = ruleId
        self.prayer = prayer
        self.prayerName = prayerName
        self.ruleDescription = ruleDescription
        self.customLabel = customLabel
        self.progressDisplay = progressDisplay
        self.isSnoozed = isSnoozed
        self.sound = sound
        self.playbackDuration = playbackDuration
        self.crescendo = crescendo
        self.snoozeMinutes = snoozeMinutes
        self.snoozeOptions = snoozeOptions
        self.background = background
        self.alarmSky = alarmSky
        self.alarmPhotoPath = alarmPhotoPath
        self.todayTheme = todayTheme
        self.dynamicSkyTheme = dynamicSkyTheme
        self.customAudioFilePath = customAudioFilePath
        self.occurrence = occurrence
        self.isTest = isTest
        self.triggeredAtMillis = triggeredAtMillis
    }

    public var isRepeating: Bool {
        occurrence.minutes > 0
    }

    public func deadline(kind: SnoozeKind, nowMs: Int64) -> Int64? {
        snoozeOptions.deadline(kind: kind, nowMs: nowMs, snoozeMinutes: snoozeMinutes, endMs: occurrence.endMillis)
    }

    public func dynamicStatusText(at nowMs: Int64, language: String? = nil) -> String {
        let liveProgress = AlertProgressFormatter.formatWindow(
            windowStartMillis: occurrence.windowStartMillis,
            windowEndMillis: occurrence.endMillis,
            nowMillis: nowMs,
            display: progressDisplay,
            language: language
        )
        var parts: [String] = []
        let trimmedLabel = customLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        if let liveProgress {
            if !trimmedLabel.isEmpty { parts.append(trimmedLabel) }
            parts.append(liveProgress)
        } else if !ruleDescription.isEmpty {
            parts.append(ruleDescription)
        }
        if isSnoozed {
            parts.append(MeeqatLocalizer.shared.string("snoozed", language: language))
        }
        return parts.joined(separator: " · ")
    }
}

/// Deterministic repeat & snooze tracker (direct port of Android RepeatScheduler).
public final class RepeatStateManager: @unchecked Sendable {
    public static let minQuietGapMs: Int64 = 15_000

    private let lock = NSLock()
    private var entries: [String: PendingRepeat] = [:]
    private let storageURL: URL?

    public init(storageURL: URL? = nil) {
        self.storageURL = storageURL
        loadFromDisk()
    }

    public var pendingRepeats: [PendingRepeat] {
        lock.lock()
        defer { lock.unlock() }
        return entries.values.sorted { $0.dueMillis < $1.dueMillis }
    }

    public func entry(forKey key: String) -> PendingRepeat? {
        lock.lock()
        defer { lock.unlock() }
        return entries[key]
    }

    /// Reject canceled, duplicate, or expired deliveries; schedule next repeat when valid.
    @discardableResult
    public func onDelivery(spec: RepeatSpec, expectedDueMillis: Int64?, nowMillis: Int64) -> Bool {
        lock.lock()
        defer { lock.unlock() }

        let isFollowUp = expectedDueMillis != nil
        if let expectedDueMillis {
            guard entries[spec.key]?.dueMillis == expectedDueMillis else { return false }
        } else if entries[spec.key] != nil {
            // Initial delivery while already active is a duplicate.
            return false
        }

        if nowMillis >= spec.endMillis {
            entries.removeValue(forKey: spec.key)
            saveLocked()
            return !isFollowUp
        }

        if spec.minutes == 0 {
            if isFollowUp {
                entries.removeValue(forKey: spec.key)
                saveLocked()
            }
            return true
        }

        let nextDue = nowMillis + Int64(spec.minutes) * 60_000
        if nextDue >= spec.endMillis {
            entries.removeValue(forKey: spec.key)
        } else {
            entries[spec.key] = PendingRepeat(key: spec.key, dueMillis: nextDue, snoozed: false, spec: spec)
        }
        saveLocked()
        return true
    }

    @discardableResult
    public func snooze(spec: RepeatSpec, dueMillis: Int64) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard dueMillis < spec.endMillis else { return false }
        entries[spec.key] = PendingRepeat(key: spec.key, dueMillis: dueMillis, snoozed: true, spec: spec)
        saveLocked()
        return true
    }

    /// Prevents a repeating alarm's next trigger from cutting off the active ring mid-playback.
    public func ensureQuietGapAfter(spec: RepeatSpec, ringEndMillis: Int64) {
        lock.lock()
        defer { lock.unlock() }
        guard spec.minutes > 0, let current = entries[spec.key], !current.snoozed else { return }
        if current.dueMillis >= ringEndMillis + Self.minQuietGapMs { return }
        let deferred = ringEndMillis + Int64(spec.minutes) * 60_000
        if deferred >= spec.endMillis {
            entries.removeValue(forKey: spec.key)
        } else {
            entries[spec.key] = PendingRepeat(key: spec.key, dueMillis: deferred, snoozed: false, spec: spec)
        }
        saveLocked()
    }

    public func dismissSnooze(key: String, dueMillis: Int64) {
        lock.lock()
        defer { lock.unlock() }
        if let entry = entries[key], entry.snoozed, entry.dueMillis == dueMillis {
            entries.removeValue(forKey: key)
            saveLocked()
        }
    }

    public func cancelForRule(_ id: Int64) {
        lock.lock()
        defer { lock.unlock() }
        let prefix = "alarm/\(id)/"
        let keys = entries.keys.filter { $0.hasPrefix(prefix) }
        for k in keys { entries.removeValue(forKey: k) }
        if !keys.isEmpty { saveLocked() }
    }

    public func acknowledge(key: String) {
        lock.lock()
        defer { lock.unlock() }
        if entries.removeValue(forKey: key) != nil {
            saveLocked()
        }
    }

    public func pruneExpired(nowMillis: Int64) {
        lock.lock()
        defer { lock.unlock() }
        let expired = entries.filter { $0.value.spec.endMillis <= nowMillis }.map(\.key)
        for k in expired { entries.removeValue(forKey: k) }
        if !expired.isEmpty { saveLocked() }
    }

    private func loadFromDisk() {
        guard let url = storageURL,
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([PendingRepeat].self, from: data)
        else { return }
        entries = Dictionary(uniqueKeysWithValues: decoded.map { ($0.key, $0) })
    }

    private func saveLocked() {
        guard let url = storageURL else { return }
        let values = Array(entries.values)
        if let data = try? JSONEncoder().encode(values) {
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: url, options: .atomic)
        }
    }
}
