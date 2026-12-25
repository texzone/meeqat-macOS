import Foundation
@testable import MeeqatCore
import Testing

@Suite("Alarm Profiles, Persistence & Traveler Mode")
struct AlarmProfileAndTravelerTests {
    private let home = LocationConfig(name: "Home", latitude: 0.0, longitude: 0.0, timeZoneId: "UTC", useCurrentLocation: false, countryCode: "GH")
    private let defaults = AlarmDefaults(weekdayMask: 62, repeatMinutes: 10)

    private func north(_ meters: Double) -> LocationConfig {
        var loc = home
        loc.name = "Away"
        loc.latitude = (meters / 6_371_000.0) * 180.0 / .pi
        return loc
    }

    private func rule(_ prayer: PrayerType) -> PrayerAlarmRule {
        var r = defaults.newRule(for: prayer)
        r.id = Int64(prayer.index + 1)
        return r
    }

    @Test func profilesUseStartAndEndOfEachPrayerWindowAndClampShortFajr() {
        let date = CalendarDate(year: 2026, month: 12, day: 21)
        let day = PrayerCalculationEngine.calculateDay(date: date, settings: AppSettings())
        let tomorrow = PrayerCalculationEngine.calculateDay(date: date.addingDays(1), settings: AppSettings())

        for prayer in PrayerType.obligatoryPrayers {
            for endMode in IshaWindowEndMode.allCases {
                let win = PrayerAlarmCalculator.resolveWindow(prayer: prayer, dayTimes: day, nextDayTimes: tomorrow, ishaEndMode: endMode)
                let durationSec = win.end.timeIntervalSince(win.start)
                for profile in AlarmProfile.allCases {
                    let r = profile.apply(to: PrayerAlarmRule(prayer: prayer))
                    let event = PrayerAlarmCalculator.evaluateForDay(rule: r, dayTimes: day, nextDayTimes: tomorrow, ishaEndMode: endMode)
                    let mins: Int
                    switch profile {
                    case .punctual: mins = 15
                    case .balanced: mins = Int((durationSec * 0.50 / 60.0).rounded())
                    case .delayed: mins = Int((durationSec * 0.80 / 60.0).rounded())
                    }
                    #expect(event.triggerAt == win.start.addingTimeInterval(Double(mins * 60)))
                    if prayer == .fajr {
                        #expect(event.triggerAt > day.fajr)
                        #expect(event.triggerAt < day.sunrise)
                    }
                }
            }
        }

        for mins in [2, 10, 15] {
            let short = DailyPrayerTimes(
                localDate: day.localDate, timeZone: day.timeZone,
                fajr: day.fajr, sunrise: day.fajr.addingTimeInterval(Double(mins * 60)),
                dhuhr: day.dhuhr, asr: day.asr, maghrib: day.maghrib, isha: day.isha,
                middleOfTheNight: day.middleOfTheNight, lastThirdOfTheNight: day.lastThirdOfTheNight
            )
            for profile in AlarmProfile.allCases {
                let r = profile.apply(to: PrayerAlarmRule(prayer: .fajr))
                let ev = PrayerAlarmCalculator.evaluateForDay(rule: r, dayTimes: short, nextDayTimes: tomorrow, ishaEndMode: .nextFajr)
                #expect(ev.triggerAt > short.fajr && ev.triggerAt < short.sunrise)
            }
        }
    }

    @Test func freshInstallDoesNotSendEarlyFajrReminder() {
        let cfg = AppSettings().notificationConfig(for: .fajr)
        #expect(cfg.athanAlertEnabled)
        #expect(!cfg.reminderEnabled)
    }

    @Test func exactly80KmSuggestsTravelerModeAndBypassesGpsFilter() {
        let initial = AppSettings().withPrayerLocation(home)
        let near = initial.withPrayerLocation(north(79_999.0))
        #expect(!near.suggestTravelerMode)
        #expect(!near.shouldRefreshLocation(north(79_990.0)))
        #expect(near.shouldRefreshLocation(north(80_000.0)))

        let at = near.withPrayerLocation(north(80_000.0))
        #expect(at.suggestTravelerMode)
        #expect(at.shouldRefreshLocation(near.location))
        #expect(!at.travelerMode)
        var active = at
        active.travelerMode = true
        #expect(!active.suggestTravelerMode)
        #expect(active.withPrayerLocation(home).travelerMode)
    }

    @Test func blankTargetsBorrowSettingsAndCustomTargetsKeepSchedules() {
        var earlier = rule(.dhuhr)
        earlier.enabled = true
        earlier.timingMode = .percentElapsed
        earlier.value = 73
        earlier.weekdayMask = 22
        earlier.sound = .fajrHorizon
        earlier.vibrate = false
        earlier.crescendo = false
        earlier.snoozeMinutes = 12
        earlier.label = "Midday"
        earlier.repeatMinutes = 26

        var evening = rule(.maghrib)
        evening.value = 44
        evening.repeatMinutes = 6

        let saved = [earlier, rule(.asr), evening, rule(.isha)]
        let effective = TravelerAlarms.effective(saved: saved, defaults: defaults, enabled: true)
        var expectedDhuhr = earlier; expectedDhuhr.enabled = false
        #expect(effective[0] == expectedDhuhr)

        var expectedAsr = earlier; expectedAsr.prayer = .asr; expectedAsr.id = rule(.asr).id
        #expect(effective[1] == expectedAsr)
        #expect(!effective[2].enabled)

        var expectedIsha = evening; expectedIsha.prayer = .isha; expectedIsha.id = rule(.isha).id; expectedIsha.enabled = true
        #expect(effective[3] == expectedIsha)
        #expect(TravelerAlarms.effective(saved: saved, defaults: defaults, enabled: false) == saved)
    }

    @Test func dataStorePersistsProfilesUndoAndTravelerTargets() {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("meeqat-store-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let store = MeeqatDataStore(baseDirectory: tmpDir)
        #expect(store.alarmRules.count == 5)
        #expect(store.alarmRules.allSatisfy { !$0.enabled })

        let changes = store.applyProfile(.balanced)
        #expect(changes.count == 5)
        #expect(AlarmProfile.selected(from: store.alarmRules) == .balanced)

        #expect(store.undoProfile(changes))
        #expect(store.alarmRules.allSatisfy { !$0.enabled })

        let changes2 = store.applyProfile(.delayed)
        var fajr = store.alarmRules.first { $0.prayer == .fajr }!
        fajr.value = 42
        _ = store.upsertRule(fajr)
        #expect(!store.undoProfile(changes2))

        for r in store.alarmRules where r.prayer == .asr || r.prayer == .isha {
            store.deleteRule(id: r.id)
        }
        store.ensureTravelerTargets()
        #expect(store.alarmRules.contains { $0.prayer == .asr })
        #expect(store.alarmRules.contains { $0.prayer == .isha })

        let reloaded = MeeqatDataStore(baseDirectory: tmpDir)
        #expect(reloaded.alarmRules == store.alarmRules)
    }
}
