import Foundation
@testable import MeeqatCore
import Testing

@Suite("Prayer Alarm Calculator")
struct PrayerAlarmCalculatorTests {
    private let nySettings = AppSettings(
        location: LocationConfig(
            name: "New York, NY",
            latitude: 40.7128,
            longitude: -74.0060,
            timeZoneId: "America/New_York",
            countryCode: "US"
        ),
        calculationMethod: .northAmerica,
        alarmsMasterEnabled: true
    )

    @Test func skipUsesPrayerDateForWeeklyIshaAlarmThatRingsAfterMidnight() throws {
        let friday = CalendarDate(year: 2026, month: 12, day: 18)
        let rule = PrayerAlarmRule(
            id: 91, prayer: .isha, enabled: true, timingMode: .minutesBeforeEnd, value: 30,
            weekdayMask: WeekdayMask.bitFor(sundayZeroIndex: friday.sundayZeroWeekdayIndex)
        )
        let midnight = friday.startOfDay(in: nySettings.location.timeZone)
        let original = try #require(PrayerAlarmCalculator.findNextOccurrence(rule: rule, settings: nySettings, now: midnight))
        #expect(original.prayerLocalDate == friday.addingDays(-1))
        #expect(original.ringLocalDate == friday)

        var skippedSettings = nySettings
        skippedSettings.skippedAlarmDates = [rule.id: original.prayerLocalDate]
        let next = try #require(PrayerAlarmCalculator.findNextOccurrence(rule: rule, settings: skippedSettings, now: midnight))
        #expect(next.ringLocalDate == friday.addingDays(7))
        #expect(PrayerAlarmCalculator.findNextOccurrence(rule: rule, settings: skippedSettings, now: midnight, includeSkipped: true) == original)
    }

    @Test func minutesBeforeEndComputesExactInstantAndClampsShortWindows() {
        let date = CalendarDate(year: 2026, month: 12, day: 21)
        let day = PrayerCalculationEngine.calculateDay(date: date, settings: nySettings)
        let next = PrayerCalculationEngine.calculateDay(date: date.addingDays(1), settings: nySettings)

        let normalRule = PrayerAlarmRule(id: 1, prayer: .fajr, enabled: true, timingMode: .minutesBeforeEnd, value: 20)
        let normalOcc = PrayerAlarmCalculator.evaluateForDay(rule: normalRule, dayTimes: day, nextDayTimes: next, ishaEndMode: .nextFajr)
        #expect(!normalOcc.wasClampedToStart)
        #expect(Int(day.sunrise.timeIntervalSince(normalOcc.triggerAt) / 60.0) == 20)

        var clampedRule = normalRule
        clampedRule.value = 300
        let clampedOcc = PrayerAlarmCalculator.evaluateForDay(rule: clampedRule, dayTimes: day, nextDayTimes: next, ishaEndMode: .nextFajr)
        #expect(clampedOcc.wasClampedToStart)
        #expect(clampedOcc.triggerAt == day.fajr)
    }

    @Test func percentElapsedComputesExact70PercentOfPrayerWindow() {
        let date = CalendarDate(year: 2026, month: 6, day: 15)
        let day = PrayerCalculationEngine.calculateDay(date: date, settings: nySettings)
        let next = PrayerCalculationEngine.calculateDay(date: date.addingDays(1), settings: nySettings)

        let rule = PrayerAlarmRule(id: 2, prayer: .dhuhr, enabled: true, timingMode: .percentElapsed, value: 70)
        let occ = PrayerAlarmCalculator.evaluateForDay(rule: rule, dayTimes: day, nextDayTimes: next, ishaEndMode: .nextFajr)
        let total = day.asr.timeIntervalSince(day.dhuhr)
        let elapsed = occ.triggerAt.timeIntervalSince(day.dhuhr)
        let pct = (elapsed / total) * 100.0
        #expect(abs(pct - 70.0) < 0.5)
    }

    @Test func percentElapsedAcrossDstFallBack25HourNightUsesTrueUtcDuration() {
        let satDate = CalendarDate(year: 2026, month: 10, day: 31)
        let sat = PrayerCalculationEngine.calculateDay(date: satDate, settings: nySettings)
        let sun = PrayerCalculationEngine.calculateDay(date: satDate.addingDays(1), settings: nySettings)

        let realNightMin = sun.fajr.timeIntervalSince(sat.isha) / 60.0
        #expect(realNightMin > 600)

        let rule = PrayerAlarmRule(id: 3, prayer: .isha, enabled: true, timingMode: .percentElapsed, value: 50)
        let occ = PrayerAlarmCalculator.evaluateForDay(rule: rule, dayTimes: sat, nextDayTimes: sun, ishaEndMode: .nextFajr)
        let halfMin = occ.triggerAt.timeIntervalSince(sat.isha) / 60.0
        #expect(abs(halfMin - realNightMin / 2.0) <= 1.0)
    }

    @Test func ishaWindowEndSwitchesBetweenNextFajrAndIslamicMidnight() {
        let date = CalendarDate(year: 2026, month: 4, day: 15)
        let day = PrayerCalculationEngine.calculateDay(date: date, settings: nySettings)
        let next = PrayerCalculationEngine.calculateDay(date: date.addingDays(1), settings: nySettings)

        let rule = PrayerAlarmRule(id: 4, prayer: .isha, enabled: true, timingMode: .minutesBeforeEnd, value: 15)
        let nextFajrOcc = PrayerAlarmCalculator.evaluateForDay(rule: rule, dayTimes: day, nextDayTimes: next, ishaEndMode: .nextFajr)
        let midnightOcc = PrayerAlarmCalculator.evaluateForDay(rule: rule, dayTimes: day, nextDayTimes: next, ishaEndMode: .islamicMidnight)

        #expect(nextFajrOcc.windowEnd == next.fajr)
        #expect(midnightOcc.windowEnd == day.middleOfTheNight)
        #expect(midnightOcc.triggerAt < nextFajrOcc.triggerAt)
    }

    @Test func overnightScanAt1AmCatchesYesterdaysPendingIshaAlarm() throws {
        let tz = nySettings.location.timeZone
        let now1Am = CalendarDate(year: 2026, month: 10, day: 15).date(hour: 1, minute: 0, in: tz)
        let rule = PrayerAlarmRule(id: 5, prayer: .isha, enabled: true, timingMode: .percentElapsed, value: 80)
        let occ = try #require(PrayerAlarmCalculator.findNextOccurrence(rule: rule, settings: nySettings, now: now1Am))
        #expect(occ.prayerLocalDate == CalendarDate(year: 2026, month: 10, day: 14))
        #expect(occ.ringLocalDate == CalendarDate(year: 2026, month: 10, day: 15))
        #expect(occ.triggerAt > now1Am)
    }

    @Test func qiyamUsesPreviousNightsLastThirdAndRingingWeekdayUntilFajr() throws {
        let friday = CalendarDate(year: 2026, month: 10, day: 16)
        let night = PrayerCalculationEngine.calculateDay(date: friday.addingDays(-1), settings: nySettings)
        let dawn = PrayerCalculationEngine.calculateDay(date: friday, settings: nySettings)
        let rule = PrayerAlarmRule(
            prayer: .qiyam, enabled: true, timingMode: .offsetFromStart, value: 0,
            weekdayMask: WeekdayMask.bitFor(sundayZeroIndex: friday.sundayZeroWeekdayIndex)
        )
        let now = friday.startOfDay(in: nySettings.location.timeZone)
        for mode in IshaWindowEndMode.allCases {
            var s = nySettings
            s.ishaWindowEndMode = mode
            let next = try #require(PrayerAlarmCalculator.findNextOccurrence(rule: rule, settings: s, now: now))
            #expect(next.ringLocalDate == friday)
            #expect(next.triggerAt == night.lastThirdOfTheNight)
            #expect(next.windowEnd == dawn.fajr)

            var beforeFajr = rule
            beforeFajr.timingMode = .minutesBeforeEnd
            beforeFajr.value = 25
            #expect(PrayerAlarmCalculator.findNextOccurrence(rule: beforeFajr, settings: s, now: now)?.triggerAt == dawn.fajr.addingTimeInterval(-25 * 60))
            #expect(PrayerAlarmCalculator.findNextOccurrence(rule: rule, settings: s, now: next.triggerAt)?.ringLocalDate == friday.addingDays(7))
        }
    }

    @Test func multipleSimultaneousAlarmsOnSamePrayerAndWeekdayMaskWorkTogether() {
        let tz = nySettings.location.timeZone
        let monday = CalendarDate(year: 2026, month: 5, day: 11)
        let now = monday.date(hour: 1, minute: 0, in: tz)

        let suhoor = PrayerAlarmRule(id: 10, prayer: .fajr, enabled: true, timingMode: .offsetFromStart, value: -45, weekdayMask: WeekdayMask.all)
        let seventyPct = PrayerAlarmRule(id: 11, prayer: .fajr, enabled: true, timingMode: .percentElapsed, value: 70, weekdayMask: WeekdayMask.all)
        let fridayOnly = PrayerAlarmRule(id: 12, prayer: .fajr, enabled: true, timingMode: .minutesBeforeEnd, value: 10, weekdayMask: WeekdayMask.bitFor(sundayZeroIndex: 5))

        let resolved = PrayerAlarmCalculator.findNextOccurrences(rules: [suhoor, seventyPct, fridayOnly], settings: nySettings, now: now)
        #expect(resolved.count == 3)
        #expect(resolved[0].rule.id == 10)
        #expect(resolved[1].rule.id == 11)
        #expect(resolved[2].rule.id == 12)
        #expect(resolved[2].ringLocalDate.sundayZeroWeekdayIndex == 5)
    }
}
