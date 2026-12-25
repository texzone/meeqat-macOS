import Foundation

public enum AlarmBackground: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case prayer = "PRAYER"
    case classic = "CLASSIC"
    case photo = "PHOTO"
    case sky = "SKY"

    public var id: String { rawValue }

    public var labelKey: String {
        switch self {
        case .prayer: return "alarm_prayer_theme"
        case .classic: return "alarm_classic"
        case .photo: return "wall_photo"
        case .sky: return "alarm_choose_sky"
        }
    }

    public static func fromKey(_ key: String?) -> AlarmBackground {
        guard let key, let match = AlarmBackground(rawValue: key) else { return .prayer }
        return match
    }
}

public enum AlarmTimingMode: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case minutesBeforeEnd = "minutes_before_end"
    case percentElapsed = "percent_elapsed"
    case offsetFromStart = "offset_from_start"

    public var id: String { rawValue }
    public var storageKey: String { rawValue }

    public var labelKey: String {
        switch self {
        case .minutesBeforeEnd: return "alarm_mode_before_end"
        case .percentElapsed: return "alarm_mode_percent_elapsed"
        case .offsetFromStart: return "alarm_mode_from_start"
        }
    }

    public static func fromStorageKey(_ key: String?) -> AlarmTimingMode {
        guard let key, let match = AlarmTimingMode(rawValue: key) else { return .minutesBeforeEnd }
        return match
    }
}

public enum AlarmProfile: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case punctual
    case balanced
    case delayed

    public var id: String { rawValue }
    public var titleKey: String { rawValue }

    public var mode: AlarmTimingMode {
        switch self {
        case .punctual: return .offsetFromStart
        case .balanced, .delayed: return .percentElapsed
        }
    }

    public var value: Int {
        switch self {
        case .punctual: return 15
        case .balanced: return 50
        case .delayed: return 80
        }
    }

    public func apply(to rule: PrayerAlarmRule) -> PrayerAlarmRule {
        guard rule.prayer.isObligatory else { return rule }
        var copy = rule
        copy.enabled = true
        copy.timingMode = mode
        copy.value = value
        return copy
    }

    public func matches(_ rule: PrayerAlarmRule) -> Bool {
        rule.timingMode == mode && rule.value == value
    }

    public static func selected(from rules: [PrayerAlarmRule]) -> AlarmProfile? {
        var primaries: [PrayerAlarmRule] = []
        for prayer in PrayerType.obligatoryPrayers {
            guard let first = rules.first(where: { $0.prayer == prayer }) else { return nil }
            primaries.append(first)
        }
        return allCases.first { profile in primaries.allSatisfy(profile.matches) }
    }
}

public enum IshaWindowEndMode: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case nextFajr = "next_fajr"
    case islamicMidnight = "islamic_midnight"

    public var id: String { rawValue }
    public var storageKey: String { rawValue }

    public var labelKey: String {
        switch self {
        case .nextFajr: return "isha_end_next_fajr"
        case .islamicMidnight: return "isha_end_midnight"
        }
    }

    public static func fromStorageKey(_ key: String?) -> IshaWindowEndMode {
        guard let key, let match = IshaWindowEndMode(rawValue: key) else { return .nextFajr }
        return match
    }
}

public enum WeekdayMask {
    public static let all: Int = 0b1111111
    public static let empty: Int = 0

    /// sundayZeroIndex: 0 = Sunday ... 6 = Saturday
    public static func bitFor(sundayZeroIndex: Int) -> Int {
        guard (0...6).contains(sundayZeroIndex) else { return 0 }
        return 1 << sundayZeroIndex
    }

    /// Foundation weekday: 1 = Sunday ... 7 = Saturday
    public static func bitFor(foundationWeekday: Int) -> Int {
        bitFor(sundayZeroIndex: foundationWeekday - 1)
    }

    public static func isEnabled(_ mask: Int, sundayZeroIndex: Int) -> Bool {
        (0...6).contains(sundayZeroIndex) && (mask & (1 << sundayZeroIndex)) != 0
    }

    public static func isEnabled(_ mask: Int, date: CalendarDate) -> Bool {
        isEnabled(mask, sundayZeroIndex: date.sundayZeroWeekdayIndex)
    }

    public static func toggle(_ mask: Int, sundayZeroIndex: Int) -> Int {
        guard (0...6).contains(sundayZeroIndex) else { return mask }
        return mask ^ (1 << sundayZeroIndex)
    }
}

public let defaultRepeatMinutes = 5
public let maxRepeatMinutes = 1440

public struct AlarmDefaults: Hashable, Codable, Sendable {
    public var weekdayMask: Int
    public var repeatMinutes: Int

    public init(weekdayMask: Int = WeekdayMask.all, repeatMinutes: Int = 0) {
        self.weekdayMask = min(max(1, weekdayMask), WeekdayMask.all)
        self.repeatMinutes = min(max(0, repeatMinutes), maxRepeatMinutes)
    }

    public func newRule(for prayer: PrayerType) -> PrayerAlarmRule {
        PrayerAlarmRule(prayer: prayer, weekdayMask: weekdayMask, repeatMinutes: repeatMinutes)
    }
}

public struct PrayerAlarmRule: Hashable, Codable, Identifiable, Sendable {
    public var id: Int64
    public var prayer: PrayerType
    public var enabled: Bool
    public var timingMode: AlarmTimingMode
    public var value: Int
    public var weekdayMask: Int
    public var sound: MeeqatSound?
    public var playbackDuration: AlarmPlaybackDuration?
    public var vibrate: Bool
    public var crescendo: Bool
    public var snoozeMinutes: Int
    public var label: String
    public var repeatMinutes: Int

    public init(
        id: Int64 = 0,
        prayer: PrayerType,
        enabled: Bool = false,
        timingMode: AlarmTimingMode = .offsetFromStart,
        value: Int? = nil,
        weekdayMask: Int = WeekdayMask.all,
        sound: MeeqatSound? = nil,
        playbackDuration: AlarmPlaybackDuration? = nil,
        vibrate: Bool = true,
        crescendo: Bool = true,
        snoozeMinutes: Int = 5,
        label: String = "",
        repeatMinutes: Int = 0
    ) {
        self.id = id
        self.prayer = prayer
        self.enabled = enabled
        self.timingMode = timingMode
        self.value = value ?? (prayer.isObligatory ? 15 : 0)
        self.weekdayMask = weekdayMask
        self.sound = sound
        self.playbackDuration = playbackDuration
        self.vibrate = vibrate
        self.crescendo = crescendo
        self.snoozeMinutes = snoozeMinutes
        self.label = label
        self.repeatMinutes = repeatMinutes
    }
}

public struct ResolvedAlarmOccurrence: Hashable, Sendable {
    public let rule: PrayerAlarmRule
    public let triggerAt: Date
    public let windowStart: Date
    public let windowEnd: Date
    public let prayerLocalDate: CalendarDate
    public let ringLocalDate: CalendarDate
    public let wasClampedToStart: Bool
    public let usedFallbackIshaEnd: Bool

    public init(
        rule: PrayerAlarmRule,
        triggerAt: Date,
        windowStart: Date,
        windowEnd: Date,
        prayerLocalDate: CalendarDate,
        ringLocalDate: CalendarDate,
        wasClampedToStart: Bool,
        usedFallbackIshaEnd: Bool
    ) {
        self.rule = rule
        self.triggerAt = triggerAt
        self.windowStart = windowStart
        self.windowEnd = windowEnd
        self.prayerLocalDate = prayerLocalDate
        self.ringLocalDate = ringLocalDate
        self.wasClampedToStart = wasClampedToStart
        self.usedFallbackIshaEnd = usedFallbackIshaEnd
    }

    public var windowFraction: Double {
        let total = max(0.001, windowEnd.timeIntervalSince(windowStart))
        let offset = triggerAt.timeIntervalSince(windowStart)
        return min(max(0.0, offset / total), 1.0)
    }
}

public enum SnoozeKind: String, CaseIterable, Codable, Hashable, Sendable {
    case standard
    case superSnooze
    case finalReminder
}

public struct SnoozeOptions: Hashable, Codable, Sendable {
    public static let minutesRange = 1...60

    public var superEnabled: Bool
    public var finalEnabled: Bool
    public var minutesBeforeEnd: Int

    public init(superEnabled: Bool = false, finalEnabled: Bool = false, minutesBeforeEnd: Int = 15) {
        self.superEnabled = superEnabled
        self.finalEnabled = finalEnabled
        self.minutesBeforeEnd = min(max(Self.minutesRange.lowerBound, minutesBeforeEnd), Self.minutesRange.upperBound)
    }

    public func deadline(kind: SnoozeKind, nowMs: Int64, snoozeMinutes: Int, endMs: Int64) -> Int64? {
        let interval = Int64(snoozeMinutes) * 60_000
        switch kind {
        case .standard:
            let due = nowMs + interval
            return due < endMs ? due : nil
        case .superSnooze:
            guard superEnabled else { return nil }
            let due = nowMs + 2 * interval
            return due < endMs ? due : nil
        case .finalReminder:
            guard finalEnabled, endMs - nowMs >= 30 * 60_000 else { return nil }
            let due = endMs - Int64(minutesBeforeEnd) * 60_000
            return due > nowMs ? due : nil
        }
    }
}
