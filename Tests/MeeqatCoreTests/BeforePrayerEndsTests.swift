import Foundation
import Testing
@testable import MeeqatCore

@Suite("Before Prayer Ends & Pop-Up Notification Mode")
struct BeforePrayerEndsTests {

    @Test func reminderOffsetsMatchSingleRepeatingAndGapClamping() {
        #expect(BeforePrayerEndsScheduler.reminderOffsets(leadMinutes: 15, repeatIntervalMinutes: 0, maxGapMinutes: nil) == [15])
        #expect(BeforePrayerEndsScheduler.reminderOffsets(leadMinutes: 30, repeatIntervalMinutes: 5, maxGapMinutes: nil) == [30, 25, 20, 15, 10, 5])
        #expect(BeforePrayerEndsScheduler.reminderOffsets(leadMinutes: 20, repeatIntervalMinutes: 7, maxGapMinutes: nil) == [20, 13, 6])
        // Clamps lead time below the previous prayer window gap
        #expect(BeforePrayerEndsScheduler.reminderOffsets(leadMinutes: 90, repeatIntervalMinutes: 15, maxGapMinutes: 45) == [44, 29, 14])
        #expect(BeforePrayerEndsScheduler.reminderOffsets(leadMinutes: 0, repeatIntervalMinutes: 5, maxGapMinutes: nil).isEmpty)
    }

    @Test func upcomingEventsIncludePostMidnightIslamicMidnightAndCapChronologically() {
        let nyc = LocationConfig(
            name: "New York, US",
            latitude: 40.7128,
            longitude: -74.0060,
            timeZoneId: "America/New_York",
            useCurrentLocation: false,
            countryCode: "US"
        )
        let config = BeforePrayerEndsConfig(
            enabled: true,
            leadMinutes: 30,
            repeatEnabled: true,
            repeatIntervalMinutes: 5,
            enabledTargetsMask: BeforePrayerEndsTarget.allMask,
            playSound: true
        )
        let settings = AppSettings(
            location: nyc,
            calculationMethod: .northAmerica,
            beforePrayerEnds: config
        )

        // Summer NYC: yesterday's Islamic midnight falls after 00:00 today (~00:40–01:00 EDT)
        let tz = nyc.timeZone
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let june21 = CalendarDate(year: 2026, month: 6, day: 21)
        let yesterdayTimes = PrayerCalculationEngine.calculateDay(date: june21.addingDays(-1), settings: settings)
        let midnight = yesterdayTimes.middleOfTheNight
        // Pick "now" 20 minutes before yesterday's Islamic midnight (past 00:00 on June 21)
        let now = midnight.addingTimeInterval(-20 * 60)

        let events = BeforePrayerEndsScheduler.upcomingEvents(
            config: config,
            settings: settings,
            now: now,
            horizonDays: 3,
            maxEvents: 48
        )
        #expect(events.count == 48)
        // Strictly chronological
        for i in 1..<events.count {
            #expect(events[i - 1].fireAt <= events[i].fireAt)
        }
        // Yesterday's Islamic midnight reminders at 15, 10, 5 min remain in the future
        let midnightEvents = events.filter {
            $0.target == .midnight && $0.prayerLocalDate == june21.addingDays(-1)
        }
        #expect(midnightEvents.map(\.minutesRemaining) == [15, 10, 5])

        // Disabling targets excludes them; disabling all turns master off
        var toggled = config
        toggled.setTarget(.fajr, enabled: false)
        let noFajr = BeforePrayerEndsScheduler.upcomingEvents(config: toggled, settings: settings, now: now)
        #expect(noFajr.allSatisfy { $0.target != .fajr })

        let disabled = BeforePrayerEndsScheduler.upcomingEvents(
            config: BeforePrayerEndsConfig(enabled: false),
            settings: settings,
            now: now
        )
        #expect(disabled.isEmpty)
    }

    @Test func appSettingsDecodesLegacyV1021JsonCleanly() throws {
        // Minimal legacy JSON without alarmDeliveryMode or beforePrayerEnds keys
        let legacy = AppSettings(calculationMethod: .jordan, madhab: .hanafi)
        let encoded = try JSONEncoder().encode(legacy)
        var obj = try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        obj.removeValue(forKey: "alarmDeliveryMode")
        obj.removeValue(forKey: "beforePrayerEnds")
        let legacyData = try JSONSerialization.data(withJSONObject: obj)

        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyData)
        #expect(decoded.calculationMethod == .jordan)
        #expect(decoded.madhab == .hanafi)
        #expect(decoded.alarmDeliveryMode == .fullScreenAlarm)
        #expect(decoded.beforePrayerEnds == BeforePrayerEndsConfig())
    }

    @Test func shareCodecTlv0x11RoundTripsAlarmDeliveryModeAndBeforePrayerEnds() throws {
        let customBpe = BeforePrayerEndsConfig(
            enabled: true,
            leadMinutes: 25,
            repeatEnabled: true,
            repeatIntervalMinutes: 10,
            enabledTargetsMask: BeforePrayerEndsTarget.sunrise.bitMask
                | BeforePrayerEndsTarget.asr.bitMask
                | BeforePrayerEndsTarget.midnight.bitMask,
            playSound: false
        )
        let sender = AppSettings(
            alarmDeliveryMode: .popupNotification,
            beforePrayerEnds: customBpe
        )
        let code = try SettingsShareCodec.encode(
            settings: sender,
            alarmRules: [PrayerAlarmRule(id: 1, prayer: .fajr, enabled: true)],
            alarmDefaults: AlarmDefaults(),
            wallpaperStyle: WallpaperStyle(),
            categories: [.notifications, .alarms],
            includeMacOSExtras: false
        )
        let bundle = try SettingsShareCodec.decode(code)
        #expect(bundle.alarmDeliveryMode == .popupNotification)
        #expect(bundle.beforePrayerEnds == customBpe)

        // Importing ONLY notifications brings in BeforePrayerEnds without changing alarmDeliveryMode
        let onlyNotifs = SettingsShareCodec.apply(
            bundle,
            selectedCategories: [.notifications],
            toSettings: AppSettings(),
            currentAlarmRules: [],
            currentAlarmDefaults: AlarmDefaults(),
            currentWallpaperStyle: WallpaperStyle(),
            hasLocalCustomAudio: false,
            hasLocalAlarmPhoto: false,
            hasLocalWallpaperPhoto: false
        )
        #expect(onlyNotifs.settings.beforePrayerEnds == customBpe)
        #expect(onlyNotifs.settings.alarmDeliveryMode == .fullScreenAlarm)

        // Importing BOTH brings in both
        let both = SettingsShareCodec.apply(
            bundle,
            selectedCategories: [.notifications, .alarms],
            toSettings: AppSettings(),
            currentAlarmRules: [],
            currentAlarmDefaults: AlarmDefaults(),
            currentWallpaperStyle: WallpaperStyle(),
            hasLocalCustomAudio: false,
            hasLocalAlarmPhoto: false,
            hasLocalWallpaperPhoto: false
        )
        #expect(both.settings.beforePrayerEnds == customBpe)
        #expect(both.settings.alarmDeliveryMode == .popupNotification)
    }

    @Test func dynamicAlertProgressUpdatesOverTimeFormatsAllThreeModesAndSyncsViaTlv13() throws {
        // 58-minute window: 29 min elapsed = 50% elapsed, 29 minutes remaining
        let winStart: Int64 = 1_800_000_000_000
        let winEnd: Int64 = winStart + 58 * 60_000
        let atHalf = winStart + 29 * 60_000
        let atLater = winStart + 39 * 60_000 // 10 min later -> 67% elapsed, 19 minutes remaining

        #expect(
            AlertProgressFormatter.formatWindow(windowStartMillis: winStart, windowEndMillis: winEnd, nowMillis: atHalf, display: .percentElapsed, language: "en")
                == "50% elapsed"
        )
        #expect(
            AlertProgressFormatter.formatWindow(windowStartMillis: winStart, windowEndMillis: winEnd, nowMillis: atHalf, display: .timeRemaining, language: "en")
                == "29 minutes remaining"
        )
        #expect(
            AlertProgressFormatter.formatWindow(windowStartMillis: winStart, windowEndMillis: winEnd, nowMillis: atHalf, display: .both, language: "en")
                == "50% elapsed, 29 minutes remaining"
        )

        // Verify ActiveAlarmPayload updates dynamically instead of staying stuck on static "50% elapsed"
        let spec = RepeatSpec(key: "alarm/1/\(atHalf)", minutes: 10, endMillis: winEnd, windowStartMillis: winStart)
        let payload = ActiveAlarmPayload(
            ruleId: 1,
            prayer: .dhuhr,
            prayerName: "Dhuhr",
            ruleDescription: "50% elapsed",
            customLabel: "",
            progressDisplay: .both,
            isSnoozed: false,
            sound: .fajrHorizon,
            playbackDuration: .defaultDuration,
            crescendo: true,
            snoozeMinutes: 5,
            snoozeOptions: SnoozeOptions(),
            background: .prayer,
            alarmSky: nil,
            alarmPhotoPath: nil,
            todayTheme: .lakeside,
            dynamicSkyTheme: true,
            customAudioFilePath: nil,
            occurrence: spec
        )
        #expect(payload.dynamicStatusText(at: atHalf, language: "en") == "50% elapsed, 29 minutes remaining")
        #expect(payload.dynamicStatusText(at: atLater, language: "en") == "67% elapsed, 19 minutes remaining")

        // Before prayer start falls back cleanly to ruleDescription (e.g. "-15 min before start")
        #expect(payload.dynamicStatusText(at: winStart - 5 * 60_000, language: "en") == "50% elapsed")

        // Custom label and snoozed suffix are preserved alongside live progress
        let labeledSnoozed = ActiveAlarmPayload(
            ruleId: 1,
            prayer: .dhuhr,
            prayerName: "Dhuhr",
            ruleDescription: "50% elapsed",
            customLabel: "Pray before meeting",
            progressDisplay: .timeRemaining,
            isSnoozed: true,
            sound: .fajrHorizon,
            playbackDuration: .defaultDuration,
            crescendo: true,
            snoozeMinutes: 5,
            snoozeOptions: SnoozeOptions(),
            background: .prayer,
            alarmSky: nil,
            alarmPhotoPath: nil,
            todayTheme: .lakeside,
            dynamicSkyTheme: true,
            customAudioFilePath: nil,
            occurrence: spec
        )
        #expect(labeledSnoozed.dynamicStatusText(at: atLater, language: "en") == "Pray before meeting · 19 minutes remaining · Snoozed")

        // Legacy AppSettings JSON without alertProgressDisplay defaults to .both
        let legacyEncoded = try JSONEncoder().encode(AppSettings())
        var legacyObj = try #require(try JSONSerialization.jsonObject(with: legacyEncoded) as? [String: Any])
        legacyObj.removeValue(forKey: "alertProgressDisplay")
        let decodedLegacy = try JSONDecoder().decode(AppSettings.self, from: try JSONSerialization.data(withJSONObject: legacyObj))
        #expect(decodedLegacy.alertProgressDisplay == .both)

        // Share codec TLV 0x13 round-trips non-default AlertProgressDisplay cleanly
        for mode in [AlertProgressDisplay.percentElapsed, .timeRemaining] {
            let code = try SettingsShareCodec.encode(
                settings: AppSettings(alertProgressDisplay: mode),
                alarmRules: [PrayerAlarmRule(id: 1, prayer: .fajr, enabled: true)],
                alarmDefaults: AlarmDefaults(),
                wallpaperStyle: WallpaperStyle(),
                categories: [.alarms],
                includeMacOSExtras: false
            )
            let bundle = try SettingsShareCodec.decode(code)
            #expect(bundle.ignoredPlatformExtrasCount == 0)
            #expect(bundle.alertProgressDisplay == mode)
            let applied = SettingsShareCodec.apply(
                bundle,
                selectedCategories: [.alarms],
                toSettings: AppSettings(),
                currentAlarmRules: [],
                currentAlarmDefaults: AlarmDefaults(),
                currentWallpaperStyle: WallpaperStyle(),
                hasLocalCustomAudio: false,
                hasLocalAlarmPhoto: false,
                hasLocalWallpaperPhoto: false
            )
            #expect(applied.settings.alertProgressDisplay == mode)
        }
    }
}
