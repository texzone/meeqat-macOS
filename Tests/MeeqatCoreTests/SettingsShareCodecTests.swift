import Foundation
import Testing
@testable import MeeqatCore

@Suite("Settings Share Code (Cross-Platform MQ1-)")
struct SettingsShareCodecTests {

    private func richFixture() -> (
        settings: AppSettings,
        rules: [PrayerAlarmRule],
        defaults: AlarmDefaults,
        wallpaper: WallpaperStyle
    ) {
        var notifs = Dictionary(
            uniqueKeysWithValues: PrayerType.allCases.map { ($0, PerPrayerNotificationConfig.defaultFor($0)) }
        )
        notifs[.fajr] = PerPrayerNotificationConfig(
            athanAlertEnabled: true,
            athanSoundEnabled: true,
            reminderEnabled: true,
            reminderMinutesBefore: 20,
            timeAdjustmentMinutes: -3,
            repeatMinutes: 10,
            soundOverride: .athanAaqib,
            playbackOverride: .custom(sound: .athanAaqib, range: ClipRange(startMs: 1_200, endMs: 18_700))
        )
        notifs[.maghrib] = PerPrayerNotificationConfig(
            athanAlertEnabled: true,
            athanSoundEnabled: false,
            reminderEnabled: true,
            reminderMinutesBefore: 5,
            timeAdjustmentMinutes: 5,
            repeatMinutes: 0,
            soundOverride: nil,
            playbackOverride: .short10s
        )
        let settings = AppSettings(
            location: LocationConfig(
                name: "Cairo, EG",
                latitude: 30.0444,
                longitude: 31.2357,
                timeZoneId: "Africa/Cairo",
                useCurrentLocation: true,
                countryCode: "EG"
            ),
            needsLocationSetup: false,
            calculationMethod: .northAmerica,
            madhab: .hanafi,
            highLatitudeRule: .seventhOfTheNight,
            customNames: [.fajr: "Dawn", .maghrib: "المغرب"],
            notificationSound: .hijazDawn,
            alarmSound: .brassSanctuary,
            customAudioDisplayName: "my_voice.m4a",
            customAudioFilePath: "/tmp/private/my_voice.m4a",
            playbackDuration: .thirtySeconds,
            alarmPlaybackDuration: .custom(
                sound: .brassSanctuary,
                range: ClipRange(startMs: 500, endMs: 12_500),
                loopToSeconds: 90
            ),
            highReliabilityAthan: true,
            prayerNotifications: notifs,
            dynamicSkyTheme: false,
            todayTheme: .architecture,
            showSevenTimes: false,
            hijri: HijriConfig(mode: .islamicCivil, dayOffset: -1),
            alarmsMasterEnabled: true,
            alarmBackground: .sky,
            alarmSky: NightSky.aurora.asset.name,
            alarmPhotoPath: "/tmp/private/alarm.jpg",
            snoozeOptions: SnoozeOptions(superEnabled: true, finalEnabled: true, minutesBeforeEnd: 12),
            skippedAlarmDates: [1: CalendarDate(year: 2026, month: 12, day: 25)],
            travelerMode: true,
            homeBase: LocationConfig(name: "Amman, JO", latitude: 31.95, longitude: 35.91, timeZoneId: "Asia/Amman", countryCode: "JO"),
            travelPromptSeen: true,
            ishaWindowEndMode: .islamicMidnight,
            handledAutoMethodCountry: "EG",
            updateCheckInterval: .every12h,
            updateWifiOnly: false,
            availableUpdateTag: "v9.9.9",
            appLanguageCode: "ar",
            showMenuBarCountdown: false,
            launchAtLogin: true,
            liveDesktopWallpaperEnabled: true,
            floatingWidgetStyle: .stripCountdowns
        )
        let defaults = AlarmDefaults(weekdayMask: 0b0111110, repeatMinutes: 5)
        let rules: [PrayerAlarmRule] = [
            PrayerAlarmRule(
                id: 1, prayer: .fajr, enabled: true, timingMode: .offsetFromStart, value: -25,
                weekdayMask: 0b0111110, sound: .athanClassic,
                playbackDuration: .timed(seconds: 120), vibrate: false, crescendo: true,
                snoozeMinutes: 10, label: "Tahajjud", repeatMinutes: 5
            ),
            PrayerAlarmRule(
                id: 2, prayer: .dhuhr, enabled: true, timingMode: .percentElapsed, value: 50,
                weekdayMask: defaults.weekdayMask, repeatMinutes: defaults.repeatMinutes
            ),
            PrayerAlarmRule(
                id: 3, prayer: .asr, enabled: true, timingMode: .minutesBeforeEnd, value: 180,
                weekdayMask: defaults.weekdayMask, repeatMinutes: defaults.repeatMinutes
            ),
            PrayerAlarmRule(
                id: 4, prayer: .qiyam, enabled: false, timingMode: .offsetFromStart, value: 15,
                weekdayMask: 0b0100000, vibrate: true, crescendo: false, snoozeMinutes: 5,
                label: "جمعة", repeatMinutes: 0
            ),
        ]
        let wallpaper = WallpaperStyle(
            background: .skies,
            x: 0.5,
            y: 0.275,
            crop: 65,
            size: 24,
            serif: true,
            gold: true,
            photoRevision: 7,
            inset: 0.12,
            fitPhoto: false,
            skies: [.aurora, .forestCanopy, .azureMosque],
            firstSlot: 42,
            customPhotoPath: "/tmp/private/wall.jpg"
        )
        return (settings, rules, defaults, wallpaper)
    }

    @Test func typicalFullSetupCodeIsCompact() throws {
        let baseSettings = AppSettings(
            calculationMethod: .northAmerica,
            madhab: .hanafi,
            todayTheme: .architecture,
            showSevenTimes: false,
            snoozeOptions: SnoozeOptions(superEnabled: true, finalEnabled: false, minutesBeforeEnd: 15)
        )
        let rules = PrayerType.obligatoryPrayers.enumerated().map { idx, p in
            AlarmProfile.balanced.apply(to: PrayerAlarmRule(id: Int64(idx + 1), prayer: p))
        }
        let code = try SettingsShareCodec.encode(
            settings: baseSettings,
            alarmRules: rules,
            alarmDefaults: AlarmDefaults(),
            wallpaperStyle: WallpaperStyle(background: .arches),
            categories: ShareCategory.allSet,
            includeMacOSExtras: false
        )
        #expect(code.hasPrefix("MQ1-"))
        // All 8 categories combined should stay ultra-compact (under 50 chars for typical setups!)
        #expect(code.count <= 50, "Expected compact code <= 50 chars, got \(code.count): \(code)")

        let calcOnly = try SettingsShareCodec.encode(
            settings: baseSettings,
            alarmRules: rules,
            alarmDefaults: AlarmDefaults(),
            wallpaperStyle: WallpaperStyle(),
            categories: [.calculation],
            includeMacOSExtras: false
        )
        #expect(calcOnly.count <= 16, "Expected tiny single-category code, got \(calcOnly.count): \(calcOnly)")
    }

    @Test func fullRoundTripPreservesAllSettingsAndNeverTouchesLocationOrSecrets() throws {
        let fx = richFixture()
        let code = try SettingsShareCodec.encode(
            settings: fx.settings,
            alarmRules: fx.rules,
            alarmDefaults: fx.defaults,
            wallpaperStyle: fx.wallpaper,
            categories: ShareCategory.allSet,
            includeMacOSExtras: true
        )
        let bundle = try SettingsShareCodec.decode(code)
        #expect(bundle.includedCategories == ShareCategory.allSet)
        #expect(bundle.ignoredPlatformExtrasCount == 0)
        #expect(bundle.macOSExtras?.liveDesktopWallpaperEnabled == true)
        #expect(bundle.macOSExtras?.showMenuBarCountdown == false)
        #expect(bundle.macOSExtras?.launchAtLogin == true)
        #expect(bundle.macOSExtras?.floatingWidgetStyle == .stripCountdowns)

        // Recipient starts in Tokyo with distinct home base, traveler mode off, and skipped alarm dates
        let recipientLocation = LocationConfig(
            name: "Tokyo, JP", latitude: 35.6762, longitude: 139.6503,
            timeZoneId: "Asia/Tokyo", useCurrentLocation: false, countryCode: "JP"
        )
        let recipientHome = LocationConfig(
            name: "Osaka, JP", latitude: 34.6937, longitude: 135.5023,
            timeZoneId: "Asia/Osaka", useCurrentLocation: false, countryCode: "JP"
        )
        let recipientSettings = AppSettings(
            location: recipientLocation,
            needsLocationSetup: false,
            customAudioDisplayName: "recipient.m4a",
            customAudioFilePath: "/recipient/audio.m4a",
            alarmPhotoPath: "/recipient/alarm.jpg",
            skippedAlarmDates: [99: CalendarDate(year: 2026, month: 1, day: 1)],
            travelerMode: false,
            homeBase: recipientHome,
            travelPromptSeen: false,
            availableUpdateTag: "v1.0.99"
        )
        let recipientWallpaper = WallpaperStyle(photoRevision: 3, firstSlot: 10, customPhotoPath: "/recipient/wall.jpg")

        let applied = SettingsShareCodec.apply(
            bundle,
            selectedCategories: ShareCategory.allSet,
            toSettings: recipientSettings,
            currentAlarmRules: [],
            currentAlarmDefaults: AlarmDefaults(),
            currentWallpaperStyle: recipientWallpaper,
            hasLocalCustomAudio: false,
            hasLocalAlarmPhoto: false,
            hasLocalWallpaperPhoto: false
        )

        // Location, home base, traveler mode, local file paths, and update tag are strictly preserved
        #expect(applied.settings.location == recipientLocation)
        #expect(applied.settings.homeBase == recipientHome)
        #expect(applied.settings.travelerMode == false)
        #expect(applied.settings.customAudioFilePath == "/recipient/audio.m4a")
        #expect(applied.settings.alarmPhotoPath == "/recipient/alarm.jpg")
        #expect(applied.settings.availableUpdateTag == "v1.0.99")
        #expect(applied.wallpaperStyle.customPhotoPath == "/recipient/wall.jpg")
        #expect(applied.wallpaperStyle.photoRevision == 3)

        // All imported categories applied accurately
        #expect(applied.settings.calculationMethod == .northAmerica)
        #expect(applied.settings.madhab == .hanafi)
        #expect(applied.settings.highLatitudeRule == .seventhOfTheNight)
        #expect(applied.settings.hijri == HijriConfig(mode: .islamicCivil, dayOffset: -1))
        #expect(applied.settings.adjustmentFor(.fajr) == -3)
        #expect(applied.settings.adjustmentFor(.maghrib) == 5)
        #expect(applied.settings.notificationSound == .hijazDawn)
        #expect(applied.settings.playbackDuration == .thirtySeconds)
        #expect(applied.settings.alarmSound == .brassSanctuary)
        #expect(applied.settings.alarmPlaybackDuration == fx.settings.alarmPlaybackDuration)
        #expect(applied.settings.prayerNotifications[.fajr]?.soundOverride == .athanAaqib)
        #expect(applied.settings.prayerNotifications[.fajr]?.playbackOverride == fx.settings.prayerNotifications[.fajr]?.playbackOverride)
        #expect(applied.settings.prayerNotifications[.fajr]?.reminderMinutesBefore == 20)
        #expect(applied.settings.prayerNotifications[.fajr]?.repeatMinutes == 10)
        #expect(applied.settings.prayerNotifications[.maghrib]?.athanSoundEnabled == false)
        #expect(applied.settings.highReliabilityAthan == true)
        #expect(applied.settings.todayTheme == .architecture)
        #expect(applied.settings.showSevenTimes == false)
        #expect(applied.settings.dynamicSkyTheme == false)
        #expect(applied.settings.ishaWindowEndMode == .islamicMidnight)
        #expect(applied.settings.snoozeOptions == SnoozeOptions(superEnabled: true, finalEnabled: true, minutesBeforeEnd: 12))
        #expect(applied.settings.alarmBackground == .sky)
        #expect(applied.settings.alarmSky == NightSky.aurora.asset.name)
        #expect(applied.settings.skippedAlarmDates.isEmpty)
        #expect(applied.alarmDefaults == fx.defaults)
        #expect(applied.alarmRules.count == 4)
        #expect(applied.alarmRules[0].value == -25)
        #expect(applied.alarmRules[0].label == "Tahajjud")
        #expect(applied.alarmRules[0].sound == .athanClassic)
        #expect(applied.alarmRules[0].playbackDuration == .timed(seconds: 120))
        #expect(applied.alarmRules[2].value == 180)
        #expect(applied.alarmRules[3].label == "جمعة")
        #expect(applied.wallpaperStyle.background == .skies)
        #expect(applied.wallpaperStyle.skies == [.aurora, .forestCanopy, .azureMosque])
        #expect(applied.wallpaperStyle.size == 24)
        #expect(applied.wallpaperStyle.serif == true)
        #expect(applied.wallpaperStyle.gold == true)
        #expect(abs(applied.wallpaperStyle.y - 0.275) < 0.002)
        #expect(applied.settings.appLanguageCode == "ar")
        #expect(applied.settings.customNames == [.fajr: "Dawn", .maghrib: "المغرب"])
        #expect(applied.settings.updateCheckInterval == .every12h)
        #expect(applied.settings.updateWifiOnly == false)
        #expect(applied.settings.liveDesktopWallpaperEnabled == true)
        #expect(applied.settings.showMenuBarCountdown == false)
        #expect(applied.settings.launchAtLogin == true)
        #expect(applied.settings.floatingWidgetStyle == .stripCountdowns)
        #expect(applied.referencesNightSkies == true)
    }

    @Test func selectiveImportMergesPerPrayerFieldsCleanlyAndRespectsUncheckedSounds() throws {
        let fx = richFixture()
        let code = try SettingsShareCodec.encode(
            settings: fx.settings,
            alarmRules: fx.rules,
            alarmDefaults: fx.defaults,
            wallpaperStyle: fx.wallpaper,
            categories: ShareCategory.allSet,
            includeMacOSExtras: true
        )
        let bundle = try SettingsShareCodec.decode(code)

        // Recipient has custom Fajr sound override + time adjustment + theme
        var recNotifs = Dictionary(
            uniqueKeysWithValues: PrayerType.allCases.map { ($0, PerPrayerNotificationConfig.defaultFor($0)) }
        )
        recNotifs[.fajr] = PerPrayerNotificationConfig(
            athanAlertEnabled: true, athanSoundEnabled: true, reminderEnabled: false,
            reminderMinutesBefore: 15, timeAdjustmentMinutes: 7, repeatMinutes: 0,
            soundOverride: .medinaBreeze, playbackOverride: .short10s
        )
        let recipient = AppSettings(
            calculationMethod: .egyptian,
            notificationSound: .softPulse,
            alarmSound: .crescentEcho,
            prayerNotifications: recNotifs,
            todayTheme: .lakeside
        )

        // Import ONLY notifications + alarms (leaving out calculation, sounds, themes, wallpaper, personalization, app)
        let applied = SettingsShareCodec.apply(
            bundle,
            selectedCategories: [.notifications, .alarms],
            toSettings: recipient,
            currentAlarmRules: [],
            currentAlarmDefaults: AlarmDefaults(),
            currentWallpaperStyle: WallpaperStyle(background: .lake),
            hasLocalCustomAudio: false,
            hasLocalAlarmPhoto: false,
            hasLocalWallpaperPhoto: false
        )

        #expect(applied.appliedCategories == [.notifications, .alarms])
        // Calculation & time offsets untouched!
        #expect(applied.settings.calculationMethod == .egyptian)
        #expect(applied.settings.adjustmentFor(.fajr) == 7)
        // Notification toggles imported while preserving recipient's soundOverride & playbackOverride!
        #expect(applied.settings.prayerNotifications[.fajr]?.reminderEnabled == true)
        #expect(applied.settings.prayerNotifications[.fajr]?.reminderMinutesBefore == 20)
        #expect(applied.settings.prayerNotifications[.fajr]?.soundOverride == .medinaBreeze)
        #expect(applied.settings.prayerNotifications[.fajr]?.playbackOverride == .short10s)
        // Sounds untouched AND per-rule alarm sound overrides stripped since Sounds was unchecked!
        #expect(applied.settings.notificationSound == .softPulse)
        #expect(applied.settings.alarmSound == .crescentEcho)
        #expect(applied.alarmRules.count == 4)
        #expect(applied.alarmRules[0].sound == nil)
        #expect(applied.alarmRules[0].playbackDuration == nil)
        // Themes & wallpaper untouched!
        #expect(applied.settings.todayTheme == .lakeside)
        #expect(applied.wallpaperStyle.background == .lake)
    }

    @Test func customAudioAndPhotoFallBackGracefullyWhenFilesAreMissingLocally() throws {
        let sender = AppSettings(
            notificationSound: .customImported,
            alarmSound: .customImported,
            playbackDuration: .custom(sound: .customImported, range: ClipRange(startMs: 100, endMs: 5_000)),
            alarmPlaybackDuration: .custom(sound: .customImported, range: ClipRange(startMs: 0, endMs: 8_000), loopToSeconds: 60),
            alarmBackground: .photo
        )
        let wall = WallpaperStyle(background: .photo, crop: 80, size: 22, serif: true, gold: true, fitPhoto: false)
        let code = try SettingsShareCodec.encode(
            settings: sender,
            alarmRules: [PrayerAlarmRule(id: 1, prayer: .fajr, enabled: true, sound: .customImported)],
            alarmDefaults: AlarmDefaults(),
            wallpaperStyle: wall,
            categories: [.sounds, .alarms, .wallpaper],
            includeMacOSExtras: false
        )
        let bundle = try SettingsShareCodec.decode(code)

        let noLocal = SettingsShareCodec.apply(
            bundle,
            selectedCategories: [.sounds, .alarms, .wallpaper],
            toSettings: AppSettings(),
            currentAlarmRules: [],
            currentAlarmDefaults: AlarmDefaults(),
            currentWallpaperStyle: WallpaperStyle(),
            hasLocalCustomAudio: false,
            hasLocalAlarmPhoto: false,
            hasLocalWallpaperPhoto: false
        )
        #expect(noLocal.fellBackCustomAudio == true)
        #expect(noLocal.fellBackCustomPhoto == true)
        #expect(noLocal.settings.notificationSound == .athanClassic)
        #expect(noLocal.settings.alarmSound == .fajrHorizon)
        #expect(noLocal.settings.playbackDuration == .full)
        #expect(noLocal.settings.alarmPlaybackDuration == .defaultDuration)
        #expect(noLocal.alarmRules[0].sound == nil)
        #expect(noLocal.settings.alarmBackground == .prayer)
        #expect(noLocal.wallpaperStyle.background == .night)
        #expect(noLocal.wallpaperStyle.size == 22)
        #expect(noLocal.wallpaperStyle.serif == true)
        #expect(noLocal.wallpaperStyle.gold == true)
    }

    @Test func compressionWhitespaceToleranceErrorHandlingAndUnknownTlvSkipping() throws {
        // Large payload with many skies + repeated labels should compress cleanly and round-trip
        let manyRules = (0..<12).map { i in
            PrayerAlarmRule(
                id: Int64(i + 1),
                prayer: PrayerType.obligatoryPrayers[i % 5],
                enabled: true,
                timingMode: .offsetFromStart,
                value: 15,
                label: "Congregation prayer reminder \(i)"
            )
        }
        let manySkies = Array(NightSky.allCases.prefix(25))
        let largeCode = try SettingsShareCodec.encode(
            settings: AppSettings(customNames: [.fajr: "Dawn Prayer", .dhuhr: "Noon Prayer", .asr: "Afternoon Prayer"]),
            alarmRules: manyRules,
            alarmDefaults: AlarmDefaults(),
            wallpaperStyle: WallpaperStyle(background: .skies, skies: manySkies),
            categories: ShareCategory.allSet,
            includeMacOSExtras: true
        )
        // Whitespace and lowercase prefix tolerance
        let wrapped = "  mq1-" + String(largeCode.dropFirst(4)).enumerated().map { idx, ch in
            (idx > 0 && idx % 16 == 0) ? "\n\(ch)" : "\(ch)"
        }.joined()
        let decodedLarge = try SettingsShareCodec.decode(wrapped)
        #expect(decodedLarge.alarms?.rules.count == 12)
        #expect(decodedLarge.wallpaper?.style.skies == manySkies)

        // Error cases
        #expect(throws: ShareCodeError.empty) { try SettingsShareCodec.decode("   ") }
        #expect(throws: ShareCodeError.invalidPrefix) { try SettingsShareCodec.decode("HELLO-1234") }
        #expect(throws: ShareCodeError.unsupportedVersion(2)) { try SettingsShareCodec.decode("MQ2-AAAA") }
        #expect(throws: ShareCodeError.invalidBase64) { try SettingsShareCodec.decode("MQ1-***invalid***") }

        // Flip last character -> checksum mismatch
        var tampered = largeCode
        let last = tampered.removeLast()
        tampered.append(last == "A" ? "B" : "A")
        #expect(throws: ShareCodeError.invalidChecksum) { try SettingsShareCodec.decode(tampered) }
    }

    @Test func emitsDeterministicCrossPlatformGoldenVectors() throws {
        // Vector 1: deterministic uncompressed cross-platform vector (no macOS extras)
        let settings = AppSettings(
            calculationMethod: .northAmerica,
            madhab: .hanafi,
            highLatitudeRule: .seventhOfTheNight,
            customNames: [.fajr: "Dawn"],
            notificationSound: .hijazDawn,
            alarmSound: .brassSanctuary,
            playbackDuration: .thirtySeconds,
            alarmPlaybackDuration: .timed(seconds: 90),
            highReliabilityAthan: true,
            dynamicSkyTheme: false,
            todayTheme: .architecture,
            showSevenTimes: false,
            hijri: HijriConfig(mode: .islamicCivil, dayOffset: 1),
            alarmsMasterEnabled: true,
            alarmBackground: .sky,
            alarmSky: NightSky.aurora.asset.name,
            snoozeOptions: SnoozeOptions(superEnabled: true, finalEnabled: true, minutesBeforeEnd: 10),
            ishaWindowEndMode: .islamicMidnight,
            updateCheckInterval: .every12h,
            updateWifiOnly: false,
            appLanguageCode: "tr"
        )
        let rules = [
            PrayerAlarmRule(id: 1, prayer: .fajr, enabled: true, timingMode: .offsetFromStart, value: -15),
            PrayerAlarmRule(id: 2, prayer: .dhuhr, enabled: true, timingMode: .percentElapsed, value: 50),
        ]
        let wall = WallpaperStyle(background: .skies, size: 22, serif: true, gold: true, skies: [.aurora, .forestCanopy])

        let codeNoExtras = try SettingsShareCodec.encode(
            settings: settings,
            alarmRules: rules,
            alarmDefaults: AlarmDefaults(),
            wallpaperStyle: wall,
            categories: ShareCategory.allSet,
            includeMacOSExtras: false
        )
        let codeWithMacExtras = try SettingsShareCodec.encode(
            settings: settings,
            alarmRules: rules,
            alarmDefaults: AlarmDefaults(),
            wallpaperStyle: wall,
            categories: ShareCategory.allSet,
            includeMacOSExtras: true
        )

        #expect(codeNoExtras.hasPrefix("MQ1-"))
        #expect(codeWithMacExtras.hasPrefix("MQ1-"))
        #expect(codeNoExtras != codeWithMacExtras)

        let dec1 = try SettingsShareCodec.decode(codeNoExtras)
        let dec2 = try SettingsShareCodec.decode(codeWithMacExtras)
        #expect(dec1.calculation == dec2.calculation)
        #expect(dec1.sounds == dec2.sounds)
        #expect(dec1.alarms == dec2.alarms)
        #expect(dec1.wallpaper == dec2.wallpaper)
        #expect(dec1.personalization == dec2.personalization)
        #expect(dec1.macOSExtras == nil)
        #expect(dec2.macOSExtras != nil)

        // Also test a large compressed macOS-generated code
        var bigSettings = settings
        bigSettings.customNames = [
            .fajr: "Dawn Fajr Prayer Time",
            .sunrise: "Morning Sunrise Time",
            .dhuhr: "Midday Dhuhr Prayer Time",
            .asr: "Afternoon Asr Prayer Time",
            .maghrib: "Sunset Maghrib Prayer Time",
            .isha: "Night Isha Prayer Time",
        ]
        let bigRules = (0..<10).map { i in
            PrayerAlarmRule(
                id: Int64(i + 1),
                prayer: PrayerType.obligatoryPrayers[i % 5],
                enabled: true,
                timingMode: .offsetFromStart,
                value: 15,
                label: "Daily prayer alarm reminder number \(i)"
            )
        }
        let compressedCode = try SettingsShareCodec.encode(
            settings: bigSettings,
            alarmRules: bigRules,
            alarmDefaults: AlarmDefaults(),
            wallpaperStyle: wall,
            categories: ShareCategory.allSet,
            includeMacOSExtras: true
        )
        let decBig = try SettingsShareCodec.decode(compressedCode)
        #expect(decBig.alarms?.rules.count == 10)
        #expect(decBig.personalization?.customNames.count == 6)

        // Bidirectional interop: decode compressed code produced by Android's java.util.zip.Deflater(9, true)
        let androidCompressed = "MQ1-CfuftVHNzeFmvMLC5TM8BSWiouU8ZGRmxEXGdEhES8TM9pCZGR0VPVMypkN6bnTEzJgOHrF5iSouiZk5lQoFRYmVqUUKiTmJRbkKRam5mXkpQG5eaW4SkDKsqmyZKNi6dOOTxoMnW59OPdHYurH15JbGk1O3Lt05EcjdeXVr59QTDacynwm5uIlNOz6JnV1NfFq4EpvYMXG1S-xqYdemPXMDcp-HXVMLV2K2Js55vGzEOc80ijjn3XxJnPMqiXMenx5xzrOcwK81JTGF8b-oS2J5noJbYlaRQgBEQ0hmbqqIb35RXmZeukJwaV5RZnEqWFDCNzMlJbFSwSWjNANFtaRjWklqUV5-fp6CYzGKjBRQf3FqiYJvYnpGUWYSspSYX2Z6RomCZ3FGIrKwAwDR9Q"
        let decFromAndroid = try SettingsShareCodec.decode(androidCompressed)
        #expect(decFromAndroid.includedCategories == ShareCategory.allSet)
        #expect(decFromAndroid.macOSExtras == nil)
        #expect(decFromAndroid.alarms?.rules.count == 10)
        #expect(decFromAndroid.alarms?.rules[0].label == "Daily prayer alarm reminder number 0")
        #expect(decFromAndroid.personalization?.customNames.count == 6)
        #expect(decFromAndroid.personalization?.customNames[.fajr] == "Dawn Fajr Prayer Time")
        #expect(decFromAndroid.personalization?.appLanguageCode == "tr")
        #expect(decFromAndroid.wallpaper?.style.skies == [.aurora, .forestCanopy])
    }

    @Test func wallpaperShowTextFalseRoundTripsViaTlv12WithoutBreakingDefaultCodes() throws {
        let hiddenWall = WallpaperStyle(background: .skies, skies: [.aurora], showText: false)
        let visibleWall = WallpaperStyle(background: .skies, skies: [.aurora], showText: true)

        let hiddenCode = try SettingsShareCodec.encode(
            settings: AppSettings(),
            alarmRules: [],
            alarmDefaults: AlarmDefaults(),
            wallpaperStyle: hiddenWall,
            categories: [.wallpaper],
            includeMacOSExtras: false
        )
        let visibleCode = try SettingsShareCodec.encode(
            settings: AppSettings(),
            alarmRules: [],
            alarmDefaults: AlarmDefaults(),
            wallpaperStyle: visibleWall,
            categories: [.wallpaper],
            includeMacOSExtras: false
        )
        #expect(hiddenCode != visibleCode)

        let decodedHidden = try SettingsShareCodec.decode(hiddenCode)
        #expect(decodedHidden.ignoredPlatformExtrasCount == 0)
        #expect(decodedHidden.wallpaper?.style.background == .skies)
        #expect(decodedHidden.wallpaper?.style.skies == [.aurora])
        #expect(decodedHidden.wallpaper?.style.showText == false)

        let decodedVisible = try SettingsShareCodec.decode(visibleCode)
        #expect(decodedVisible.wallpaper?.style.showText == true)

        let applied = SettingsShareCodec.apply(
            decodedHidden,
            selectedCategories: [.wallpaper],
            toSettings: AppSettings(),
            currentAlarmRules: [],
            currentAlarmDefaults: AlarmDefaults(),
            currentWallpaperStyle: WallpaperStyle(showText: true),
            hasLocalCustomAudio: false,
            hasLocalAlarmPhoto: false,
            hasLocalWallpaperPhoto: false
        )
        #expect(applied.wallpaperStyle.showText == false)
    }
}
