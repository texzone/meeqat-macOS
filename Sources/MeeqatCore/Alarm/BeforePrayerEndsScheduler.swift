import Foundation

/// How scheduled prayer alarms are presented when they trigger.
public enum AlarmDeliveryMode: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case fullScreenAlarm = "alarm"
    case popupNotification = "notification"

    public var id: String { rawValue }
    public var storageKey: String { rawValue }

    public var labelKey: String {
        switch self {
        case .fullScreenAlarm: return "alarm_delivery_fullscreen"
        case .popupNotification: return "alarm_delivery_notification"
        }
    }

    public var descriptionKey: String {
        switch self {
        case .fullScreenAlarm: return "alarm_delivery_fullscreen_desc"
        case .popupNotification: return "alarm_delivery_notification_desc"
        }
    }

    public static func fromStorageKey(_ key: String?) -> AlarmDeliveryMode {
        guard let key, let match = AlarmDeliveryMode(rawValue: key) else { return .fullScreenAlarm }
        return match
    }
}

/// Prayer boundaries eligible for "Before Prayer Ends" pop-up reminders (matching Athan-Utility#17).
public enum BeforePrayerEndsTarget: Int, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case fajr = 0
    case sunrise = 1    // Fajr ends
    case dhuhr = 2
    case asr = 3        // Dhuhr ends
    case maghrib = 4    // Asr ends
    case isha = 5       // Maghrib ends
    case midnight = 6   // Isha ends (Islamic midnight)

    public var id: Int { rawValue }
    public var bitMask: Int { 1 << rawValue }

    public static let allMask: Int = 0b1111111

    public var storageKey: String {
        switch self {
        case .fajr: return "fajr"
        case .sunrise: return "sunrise"
        case .dhuhr: return "dhuhr"
        case .asr: return "asr"
        case .maghrib: return "maghrib"
        case .isha: return "isha"
        case .midnight: return "midnight"
        }
    }

    /// The incoming prayer if this target is a daily prayer, or `nil` for Islamic Midnight.
    public var incomingPrayer: PrayerType? {
        switch self {
        case .fajr: return .fajr
        case .sunrise: return .sunrise
        case .dhuhr: return .dhuhr
        case .asr: return .asr
        case .maghrib: return .maghrib
        case .isha: return .isha
        case .midnight: return nil
        }
    }

    /// The obligatory prayer whose window is ending at this boundary, or `nil` for non-ending incoming boundaries (Fajr, Dhuhr).
    public var endingPrayer: PrayerType? {
        switch self {
        case .sunrise: return .fajr
        case .asr: return .dhuhr
        case .maghrib: return .asr
        case .isha: return .maghrib
        case .midnight: return .isha
        case .fajr, .dhuhr: return nil
        }
    }
}

/// Configurable repeating pop-up reminders before a prayer window ends (inspired by Athan-Utility PR #17).
public struct BeforePrayerEndsConfig: Hashable, Codable, Sendable {
    public static let leadRange = 1...120
    public static let repeatRange = 1...60
    public static let leadPresets = [15, 20, 25, 30]
    public static let repeatPresets = [5, 10, 15]

    public var enabled: Bool
    public var leadMinutes: Int
    public var repeatEnabled: Bool
    public var repeatIntervalMinutes: Int
    public var enabledTargetsMask: Int
    public var playSound: Bool

    public init(
        enabled: Bool = false,
        leadMinutes: Int = 15,
        repeatEnabled: Bool = false,
        repeatIntervalMinutes: Int = 5,
        enabledTargetsMask: Int = BeforePrayerEndsTarget.allMask,
        playSound: Bool = true
    ) {
        self.enabled = enabled
        self.leadMinutes = min(max(Self.leadRange.lowerBound, leadMinutes), Self.leadRange.upperBound)
        self.repeatEnabled = repeatEnabled
        self.repeatIntervalMinutes = min(max(Self.repeatRange.lowerBound, repeatIntervalMinutes), Self.repeatRange.upperBound)
        self.enabledTargetsMask = enabledTargetsMask & BeforePrayerEndsTarget.allMask
        self.playSound = playSound
    }

    public func isTargetEnabled(_ target: BeforePrayerEndsTarget) -> Bool {
        (enabledTargetsMask & target.bitMask) != 0
    }

    public mutating func setTarget(_ target: BeforePrayerEndsTarget, enabled isOn: Bool) {
        if isOn {
            enabledTargetsMask |= target.bitMask
        } else {
            enabledTargetsMask &= ~target.bitMask
        }
        if enabledTargetsMask == 0 {
            enabled = false
        }
    }

    public var effectiveRepeatInterval: Int {
        repeatEnabled ? repeatIntervalMinutes : 0
    }

    public var previewOffsets: [Int] {
        BeforePrayerEndsScheduler.reminderOffsets(
            leadMinutes: leadMinutes,
            repeatIntervalMinutes: effectiveRepeatInterval,
            maxGapMinutes: nil
        )
    }
}

public struct BeforePrayerEndsEvent: Hashable, Sendable {
    public let target: BeforePrayerEndsTarget
    public let prayerLocalDate: CalendarDate
    public let fireAt: Date
    public let targetTime: Date
    public let minutesRemaining: Int
    public let windowStart: Date?

    public init(
        target: BeforePrayerEndsTarget,
        prayerLocalDate: CalendarDate,
        fireAt: Date,
        targetTime: Date,
        minutesRemaining: Int,
        windowStart: Date? = nil
    ) {
        self.target = target
        self.prayerLocalDate = prayerLocalDate
        self.fireAt = fireAt
        self.targetTime = targetTime
        self.minutesRemaining = minutesRemaining
        self.windowStart = windowStart
    }

    public var identifier: String {
        "meeqat_bpe_\(target.storageKey)_\(prayerLocalDate.year)-\(String(format: "%02d", prayerLocalDate.month))-\(String(format: "%02d", prayerLocalDate.day))_\(minutesRemaining)"
    }
}

/// Deterministic scheduler for "Before Prayer Ends" single or repeating pop-up reminders.
public enum BeforePrayerEndsScheduler {

    /// Computes reminder offsets (minutes before target boundary) starting at `leadMinutes`
    /// and stepping down by `repeatIntervalMinutes` until reaching 0. `repeatIntervalMinutes <= 0` fires once.
    public static func reminderOffsets(
        leadMinutes: Int,
        repeatIntervalMinutes: Int,
        maxGapMinutes: Int?
    ) -> [Int] {
        guard leadMinutes > 0 else { return [] }
        var effectiveLead = min(max(BeforePrayerEndsConfig.leadRange.lowerBound, leadMinutes), BeforePrayerEndsConfig.leadRange.upperBound)
        if let gap = maxGapMinutes, gap > 0, effectiveLead >= gap {
            effectiveLead = max(1, gap - 1)
        }
        guard repeatIntervalMinutes > 0 else { return [effectiveLead] }
        let step = min(max(BeforePrayerEndsConfig.repeatRange.lowerBound, repeatIntervalMinutes), BeforePrayerEndsConfig.repeatRange.upperBound)
        var offsets: [Int] = []
        var current = effectiveLead
        while current > 0 {
            offsets.append(current)
            current -= step
        }
        return offsets
    }

    /// Generates upcoming chronological notification events across yesterday (for post-midnight Islamic midnight)
    /// through `horizonDays` ahead, capped at `maxEvents` to respect OS pending-notification limits.
    public static func upcomingEvents(
        config: BeforePrayerEndsConfig,
        settings: AppSettings,
        now: Date = Date(),
        horizonDays: Int = 3,
        maxEvents: Int = 48
    ) -> [BeforePrayerEndsEvent] {
        guard config.enabled, config.enabledTargetsMask != 0, settings.location.isConfigured else {
            return []
        }

        let tz = settings.location.timeZone
        let today = CalendarDate.today(in: tz, now: now)
        var events: [BeforePrayerEndsEvent] = []
        let repeatInterval = config.effectiveRepeatInterval

        // Start at dayOffset = -1 so yesterday's Islamic midnight falling after 12:00 AM today is included.
        for dayOffset in -1...max(0, horizonDays) {
            let date = today.addingDays(dayOffset)
            let dayTimes = PrayerCalculationEngine.calculateDay(date: date, settings: settings)

            for target in BeforePrayerEndsTarget.allCases where config.isTargetEnabled(target) {
                let targetTime: Date
                let maxGapMinutes: Int?
                let windowStart: Date?

                switch target {
                case .fajr:
                    targetTime = dayTimes.fajr
                    maxGapMinutes = nil
                    windowStart = nil
                case .sunrise:
                    targetTime = dayTimes.sunrise
                    maxGapMinutes = Int(dayTimes.sunrise.timeIntervalSince(dayTimes.fajr) / 60.0)
                    windowStart = dayTimes.fajr
                case .dhuhr:
                    targetTime = dayTimes.dhuhr
                    maxGapMinutes = Int(dayTimes.dhuhr.timeIntervalSince(dayTimes.sunrise) / 60.0)
                    windowStart = nil
                case .asr:
                    targetTime = dayTimes.asr
                    maxGapMinutes = Int(dayTimes.asr.timeIntervalSince(dayTimes.dhuhr) / 60.0)
                    windowStart = dayTimes.dhuhr
                case .maghrib:
                    targetTime = dayTimes.maghrib
                    maxGapMinutes = Int(dayTimes.maghrib.timeIntervalSince(dayTimes.asr) / 60.0)
                    windowStart = dayTimes.asr
                case .isha:
                    targetTime = dayTimes.isha
                    maxGapMinutes = Int(dayTimes.isha.timeIntervalSince(dayTimes.maghrib) / 60.0)
                    windowStart = dayTimes.maghrib
                case .midnight:
                    targetTime = dayTimes.middleOfTheNight
                    maxGapMinutes = targetTime > dayTimes.isha
                        ? Int(targetTime.timeIntervalSince(dayTimes.isha) / 60.0)
                        : nil
                    windowStart = targetTime > dayTimes.isha ? dayTimes.isha : nil
                }

                guard targetTime > now else { continue }
                let positiveGap = maxGapMinutes.flatMap { $0 > 0 ? $0 : nil }
                let offsets = reminderOffsets(
                    leadMinutes: config.leadMinutes,
                    repeatIntervalMinutes: repeatInterval,
                    maxGapMinutes: positiveGap
                )
                for minutes in offsets {
                    let fireAt = targetTime.addingTimeInterval(-Double(minutes * 60))
                    guard fireAt > now else { continue }
                    events.append(BeforePrayerEndsEvent(
                        target: target,
                        prayerLocalDate: date,
                        fireAt: fireAt,
                        targetTime: targetTime,
                        minutesRemaining: minutes,
                        windowStart: windowStart
                    ))
                }
            }
        }

        events.sort { lhs, rhs in
            if lhs.fireAt != rhs.fireAt { return lhs.fireAt < rhs.fireAt }
            return lhs.target.rawValue < rhs.target.rawValue
        }
        if events.count > maxEvents {
            return Array(events.prefix(maxEvents))
        }
        return events
    }
}
