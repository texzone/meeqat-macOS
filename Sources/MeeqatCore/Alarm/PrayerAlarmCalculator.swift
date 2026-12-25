import Foundation

public enum PrayerAlarmCalculator {
    public struct PrayerWindow: Hashable, Sendable {
        public let start: Date
        public let end: Date
        public let usedFallbackIshaEnd: Bool

        public init(start: Date, end: Date, usedFallbackIshaEnd: Bool = false) {
            self.start = start
            self.end = end
            self.usedFallbackIshaEnd = usedFallbackIshaEnd
        }
    }

    public static func resolveWindow(
        prayer: PrayerType,
        dayTimes: DailyPrayerTimes,
        nextDayTimes: DailyPrayerTimes,
        ishaEndMode: IshaWindowEndMode
    ) -> PrayerWindow {
        switch prayer {
        case .fajr:
            return PrayerWindow(start: dayTimes.fajr, end: dayTimes.sunrise)
        case .sunrise:
            return PrayerWindow(start: dayTimes.sunrise, end: dayTimes.dhuhr)
        case .dhuhr:
            return PrayerWindow(start: dayTimes.dhuhr, end: dayTimes.asr)
        case .asr:
            return PrayerWindow(start: dayTimes.asr, end: dayTimes.maghrib)
        case .maghrib:
            return PrayerWindow(start: dayTimes.maghrib, end: dayTimes.isha)
        case .qiyam:
            return PrayerWindow(start: dayTimes.lastThirdOfTheNight, end: nextDayTimes.fajr)
        case .isha:
            if ishaEndMode == .islamicMidnight {
                let midnight = dayTimes.middleOfTheNight
                if midnight > dayTimes.isha {
                    return PrayerWindow(start: dayTimes.isha, end: midnight, usedFallbackIshaEnd: false)
                } else {
                    return PrayerWindow(start: dayTimes.isha, end: nextDayTimes.fajr, usedFallbackIshaEnd: true)
                }
            } else {
                return PrayerWindow(start: dayTimes.isha, end: nextDayTimes.fajr, usedFallbackIshaEnd: false)
            }
        }
    }

    public static func evaluateForDay(
        rule: PrayerAlarmRule,
        dayTimes: DailyPrayerTimes,
        nextDayTimes: DailyPrayerTimes,
        ishaEndMode: IshaWindowEndMode,
        timeZone: TimeZone? = nil
    ) -> ResolvedAlarmOccurrence {
        let tz = timeZone ?? dayTimes.timeZone
        let window = resolveWindow(prayer: rule.prayer, dayTimes: dayTimes, nextDayTimes: nextDayTimes, ishaEndMode: ishaEndMode)
        let startMs = Int64((window.start.timeIntervalSince1970 * 1000.0).rounded())
        let endMs = max(startMs, Int64((window.end.timeIntervalSince1970 * 1000.0).rounded()))
        let durationMs = max(Int64(0), endMs - startMs)

        var clamped = false
        let triggerMs: Int64
        switch rule.timingMode {
        case .minutesBeforeEnd:
            let minutes = min(max(1, rule.value), 360)
            let raw = endMs - Int64(minutes) * 60_000
            if raw < startMs {
                clamped = true
                triggerMs = startMs
            } else {
                triggerMs = raw
            }

        case .percentElapsed:
            let pct = min(max(1, rule.value), 99)
            let offsetMs = (Double(durationMs) * Double(pct)) / 100.0
            let roundedOffsetMs = Int64((offsetMs / 60_000.0).rounded()) * 60_000
            triggerMs = min(max(startMs, startMs + roundedOffsetMs), endMs)

        case .offsetFromStart:
            let signedMinutes = min(max(-180, rule.value), 180)
            triggerMs = startMs + Int64(signedMinutes) * 60_000
        }

        let lastMinute = max(startMs, endMs - 60_000)
        let bounded: Int64
        if rule.prayer == .fajr && AlarmProfile.allCases.contains(where: { $0.matches(rule) }) {
            bounded = min(max(startMs, triggerMs), lastMinute)
        } else if rule.prayer == .qiyam {
            bounded = min(triggerMs, lastMinute)
        } else {
            bounded = triggerMs
        }

        let triggerAt = Date(timeIntervalSince1970: Double(bounded) / 1000.0)
        let ringLocalDate = CalendarDate.today(in: tz, now: triggerAt)

        return ResolvedAlarmOccurrence(
            rule: rule,
            triggerAt: triggerAt,
            windowStart: window.start,
            windowEnd: window.end,
            prayerLocalDate: dayTimes.localDate,
            ringLocalDate: ringLocalDate,
            wasClampedToStart: clamped,
            usedFallbackIshaEnd: window.usedFallbackIshaEnd
        )
    }

    public static func findNextOccurrence(
        rule: PrayerAlarmRule,
        settings: AppSettings,
        now: Date = Date(),
        maxDaysAhead: Int = 14,
        dayTimesCache: inout [CalendarDate: DailyPrayerTimes],
        includeSkipped: Bool = false
    ) -> ResolvedAlarmOccurrence? {
        guard rule.enabled, rule.weekdayMask != WeekdayMask.empty else { return nil }
        let tz = settings.location.timeZone
        let today = CalendarDate.today(in: tz, now: now)

        func dayFor(_ date: CalendarDate) -> DailyPrayerTimes {
            if let cached = dayTimesCache[date] { return cached }
            let computed = PrayerCalculationEngine.calculateDay(date: date, settings: settings)
            dayTimesCache[date] = computed
            return computed
        }

        for offset in -1...maxDaysAhead {
            let prayerDate = today.addingDays(offset)
            if !includeSkipped && settings.skippedAlarmDates[rule.id] == prayerDate {
                continue
            }
            let dayTimes = dayFor(prayerDate)
            let nextDayTimes = dayFor(prayerDate.addingDays(1))
            let occ = evaluateForDay(
                rule: rule,
                dayTimes: dayTimes,
                nextDayTimes: nextDayTimes,
                ishaEndMode: settings.ishaWindowEndMode,
                timeZone: tz
            )
            if occ.triggerAt > now && WeekdayMask.isEnabled(rule.weekdayMask, date: occ.ringLocalDate) {
                return occ
            }
        }
        return nil
    }

    public static func findNextOccurrence(
        rule: PrayerAlarmRule,
        settings: AppSettings,
        now: Date = Date(),
        maxDaysAhead: Int = 14,
        includeSkipped: Bool = false
    ) -> ResolvedAlarmOccurrence? {
        var cache: [CalendarDate: DailyPrayerTimes] = [:]
        return findNextOccurrence(
            rule: rule,
            settings: settings,
            now: now,
            maxDaysAhead: maxDaysAhead,
            dayTimesCache: &cache,
            includeSkipped: includeSkipped
        )
    }

    public static func findNextOccurrences(
        rules: [PrayerAlarmRule],
        settings: AppSettings,
        now: Date = Date()
    ) -> [ResolvedAlarmOccurrence] {
        guard settings.alarmsMasterEnabled else { return [] }
        var cache: [CalendarDate: DailyPrayerTimes] = [:]
        return rules
            .filter { $0.enabled && $0.weekdayMask != WeekdayMask.empty }
            .compactMap { findNextOccurrence(rule: $0, settings: settings, now: now, dayTimesCache: &cache) }
            .sorted { $0.triggerAt < $1.triggerAt }
    }
}
