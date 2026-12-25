import CoreGraphics
import CoreText
import Foundation
@testable import MeeqatCore
import Testing

@Suite("Edge Cases, Global Coordinates, Wallpaper Parity & Privacy Audit")
struct EdgeCasesAndParityTests {
    @Test func globalAndHighLatitudeCoordinatesComputeCleanly() {
        let cases: [(String, Double, Double, String, HighLatitudeOption)] = [
            ("Oslo Summer", 59.9139, 10.7522, "Europe/Oslo", .seventhOfTheNight),
            ("Reykjavik Summer", 64.1466, -21.9426, "Atlantic/Reykjavik", .seventhOfTheNight),
            ("Tromso Midnight Sun Fallback", 69.6492, 18.9553, "Europe/Oslo", .seventhOfTheNight),
            ("Sydney Winter", -33.8688, 151.2093, "Australia/Sydney", .middleOfTheNight),
            ("Cape Town", -33.9249, 18.4241, "Africa/Johannesburg", .middleOfTheNight),
            ("Auckland", -36.8509, 174.7645, "Pacific/Auckland", .middleOfTheNight),
            ("Honolulu", 21.3069, -157.8583, "Pacific/Honolulu", .middleOfTheNight),
        ]
        let summer = CalendarDate(year: 2026, month: 6, day: 21)
        for (name, lat, lon, tzId, hiLat) in cases {
            let tz = TimeZone(identifier: tzId)!
            let times = PrayerCalculationEngine.calculateDay(
                date: summer, latitude: lat, longitude: lon, timeZone: tz,
                method: .muslimWorldLeague, madhab: .shafi, highLatitudeRule: hiLat
            )
            #expect(times.fajr < times.sunrise, "\(name) fajr < sunrise")
            #expect(times.sunrise < times.dhuhr, "\(name) sunrise < dhuhr")
            #expect(times.dhuhr < times.asr, "\(name) dhuhr < asr")
            #expect(times.asr < times.maghrib, "\(name) asr < maghrib")
            #expect(times.maghrib < times.isha, "\(name) maghrib < isha")
        }
    }

    @Test func edmontonAllSeasonalWindowsProduceOrderedTimes() {
        let tz = TimeZone(identifier: "America/Edmonton")!
        let dates = [
            CalendarDate(year: 2026, month: 1, day: 15),  // Winter standard
            CalendarDate(year: 2026, month: 4, day: 5),   // Spring Isha ramp (3/21..4/20)
            CalendarDate(year: 2026, month: 5, day: 1),   // Early summer Fajr + 75m Isha
            CalendarDate(year: 2026, month: 6, day: 21),  // Solstice Fajr (45°N ref) + 75m Isha
            CalendarDate(year: 2026, month: 8, day: 1),   // Late summer Fajr + 75m Isha
            CalendarDate(year: 2026, month: 9, day: 5),   // Autumn Isha ramp (8/21..9/20)
        ]
        for date in dates {
            let times = PrayerCalculationEngine.calculateDay(
                date: date, latitude: 53.5461, longitude: -113.4938, timeZone: tz,
                method: .edmonton, madhab: .shafi, highLatitudeRule: .seventhOfTheNight
            )
            #expect(times.fajr < times.sunrise)
            #expect(times.sunrise < times.dhuhr)
            #expect(times.dhuhr < times.asr)
            #expect(times.asr < times.maghrib)
            #expect(times.maghrib < times.isha)
            let monthDay = date.month * 100 + date.day
            if (421...820).contains(monthDay) {
                #expect(Int(times.isha.timeIntervalSince(times.maghrib) / 60.0) == 75)
            }
        }
    }

    @Test func fivePrayerSymbolsRenderDistinctGoldGraphicsAndAll9LanguagesFitInBothOrientations() throws {
        // Create solid black 1x1 CGImage
        let cs = CGColorSpaceCreateDeviceRGB()
        let blackCtx = try #require(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        blackCtx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        blackCtx.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        let blackImg = try #require(blackCtx.makeImage())

        let style = WallpaperStyle(background: .photo, x: 0, y: 0.5, size: 24, gold: true)
        var symbolPixelHashes: Set<Data> = []

        for prayer in PrayerType.obligatoryPrayers {
            let label = WallpaperLabel(prayer: prayer, text: "\(prayer.rawValue.capitalized) in 1 minute")
            let res = try #require(WallpaperRenderer.render(style: style, image: blackImg, label: label, width: 390, height: 800))
            let cropRect = CGRect(x: max(0, Int(res.labelBounds.minX)), y: 382, width: 32, height: 36)
            let cropped = try #require(res.image.cropping(to: cropRect))
            var buf = [UInt8](repeating: 0, count: 32 * 36 * 4)
            let readCtx = try #require(CGContext(data: &buf, width: 32, height: 36, bitsPerComponent: 8, bytesPerRow: 32 * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            readCtx.draw(cropped, in: CGRect(x: 0, y: 0, width: 32, height: 36))
            var hasGold = false
            for idx in stride(from: 0, to: buf.count, by: 4) {
                if buf[idx] > 200 && buf[idx + 2] < 180 { hasGold = true; break }
            }
            #expect(hasGold, "Prayer symbol for \(prayer) must draw gold pixels")
            symbolPixelHashes.insert(Data(buf))
        }
        #expect(symbolPixelHashes.count == 5, "All 5 obligatory prayer symbols must be visually distinct")

        // All 9 languages stay inside both desktop landscape and portrait orientations
        let settings = AppSettings(
            location: LocationConfig(name: "New York", latitude: 40.71, longitude: -74.01, timeZoneId: "America/New_York"),
            customNames: [.dhuhr: "Zuhr"]
        )
        let date = CalendarDate(year: 2026, month: 3, day: 7)
        let times = PrayerCalculationEngine.calculateDay(date: date, settings: settings)
        let countdown = WallpaperCountdown(schedule: PrayerSchedule(settings: settings, now: times.dhuhr.addingTimeInterval(-65 * 60)))

        for (w, h) in [(1440, 900), (360, 800)] {
            for lang in MeeqatLanguage.bundledCodes {
                let lbl = countdown.label(language: lang)
                #expect(lbl.text.contains("Zuhr"))
                let base = WallpaperStyle(size: 30, serif: true, gold: true)
                let initial = try #require(WallpaperRenderer.render(style: base, image: nil, label: lbl, width: w, height: h))
                let frame = LabelPlacement(width: CGFloat(w), height: CGFloat(h), lineWidth: initial.labelBounds.width, lineHeight: initial.labelBounds.height)
                for pos: CGFloat in [0.0, 0.5, 1.0] {
                    let placed = frame.place(style: base, centerX: CGFloat(w) * pos, centerY: CGFloat(h) * pos)
                    let final = try #require(WallpaperRenderer.render(style: placed, image: nil, label: lbl, width: w, height: h))
                    #expect(CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)).contains(final.labelBounds))
                    if pos == 0.5 {
                        #expect(abs(final.labelBounds.midX - CGFloat(w) / 2.0) <= 2.5)
                    }
                }
            }
        }
    }

    @Test func onePixelMovementAndNightSkySlotRotationWorkDeterministically() {
        for (w, h): (CGFloat, CGFloat) in [(1440, 900), (2560, 1440), (1080, 2400)] {
            let frame = LabelPlacement(width: w, height: h, lineWidth: 500, lineHeight: 56)
            let saved = WallpaperStyle(x: 0.12, y: 0.31)
            let before = frame.bounds(for: saved)
            let after = frame.bounds(for: frame.move(style: saved, dx: 1, dy: -1))
            #expect(abs(after.minX - (before.minX + 1)) < 0.01)
            #expect(abs(after.minY - (before.minY - 1)) < 0.01)
            for dx: CGFloat in [-1, 1] {
                for dy: CGFloat in [-1, 1] {
                    let edge = frame.move(style: saved, dx: dx * w * 2, dy: dy * h * 2)
                    let rect = frame.bounds(for: edge)
                    #expect(CGRect(x: 0, y: 0, width: w, height: h).contains(rect))
                }
            }
        }

        let style = WallpaperStyle(background: .skies, skies: [.aurora, .eclipse, .dunes], firstSlot: 100)
        #expect(style.sky(at: 100) == .aurora)
        #expect(style.sky(at: 101) == .eclipse)
        #expect(style.sky(at: 102) == .dunes)
        #expect(style.sky(at: 103) == .aurora)
        #expect(style.sky(at: 99) == .dunes)
    }

    @Test func customAudioImportClearsOnlyStaleCustomClipsAndNotificationOverridesResolve() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("meeqat-audio-imp-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

        let store = MeeqatDataStore(baseDirectory: tmpDir)
        let classicTrim = AlarmPlaybackDuration.custom(sound: .athanClassic, range: ClipRange(startMs: 1_000, endMs: 46_000), loopToSeconds: nil)
        let customTrim = AlarmPlaybackDuration.custom(sound: .customImported, range: ClipRange(startMs: 0, endMs: 5_000), loopToSeconds: 60)

        var r1 = store.alarmRules[0]
        r1.sound = .athanClassic
        r1.playbackDuration = classicTrim
        _ = store.upsertRule(r1)

        var r2 = store.alarmRules[1]
        r2.sound = .customImported
        r2.playbackDuration = customTrim
        _ = store.upsertRule(r2)

        let srcAudio = try #require(MeeqatResources.audioURL(for: .softPulse))
        let imported = try store.importCustomAudio(from: srcAudio)
        #expect(FileManager.default.fileExists(atPath: imported.path))
        // Built-in clip survives; custom imported clip cleared!
        #expect(store.alarmRules.first { $0.id == r1.id }?.playbackDuration == classicTrim)
        #expect(store.alarmRules.first { $0.id == r2.id }?.playbackDuration == nil)

        // Notification playback override resolution
        let defTrim = AudioPlaybackDuration.custom(sound: .athanClassic, range: ClipRange(startMs: 12_300, endMs: 21_400))
        let fajrTrim = AudioPlaybackDuration.custom(sound: .athanAaqib, range: ClipRange(startMs: 7_500, endMs: 9_600))
        let settings = AppSettings(
            notificationSound: .athanClassic,
            playbackDuration: defTrim,
            prayerNotifications: [
                .fajr: PerPrayerNotificationConfig(soundOverride: .athanAaqib, playbackOverride: fajrTrim),
                .asr: PerPrayerNotificationConfig(soundOverride: .softPulse),
                .maghrib: PerPrayerNotificationConfig(playbackOverride: .full),
            ]
        )
        #expect(settings.notificationPlaybackFor(.fajr) == fajrTrim)
        #expect(settings.notificationPlaybackFor(.dhuhr) == defTrim)
        #expect(settings.notificationPlaybackFor(.asr) == .full)
        #expect(settings.notificationPlaybackFor(.maghrib) == .full)
    }

    @Test func repeatStateManagerPersistsPrunesAndDismissesExactSnooze() {
        let tmpFile = FileManager.default.temporaryDirectory.appendingPathComponent("meeqat-rep-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tmpFile) }

        let mgr = RepeatStateManager(storageURL: tmpFile)
        let s1 = RepeatSpec(key: "alarm/10/1000", minutes: 5, endMillis: 50_000_000)
        let s2 = RepeatSpec(key: "alarm/20/2000", minutes: 5, endMillis: 10_000)
        #expect(mgr.snooze(spec: s1, dueMillis: 40_000_000))
        #expect(mgr.snooze(spec: s2, dueMillis: 5_000))

        // Reload from disk
        let reloaded = RepeatStateManager(storageURL: tmpFile)
        #expect(reloaded.pendingRepeats.count == 2)
        reloaded.pruneExpired(nowMillis: 20_000)
        #expect(reloaded.pendingRepeats.count == 1)

        // Wrong due timestamp does not dismiss snooze
        reloaded.dismissSnooze(key: s1.key, dueMillis: 39_999_999)
        #expect(reloaded.entry(forKey: s1.key) != nil)
        // Exact due timestamp dismisses snooze
        reloaded.dismissSnooze(key: s1.key, dueMillis: 40_000_000)
        #expect(reloaded.entry(forKey: s1.key) == nil)
    }

    @Test func todayHighlightLogicHandlesMidnightQiyamAndOtherDays() {
        // Post-midnight before Fajr: none of today's 6 prayers are active or past
        for p in PrayerType.dailyPrayers {
            let state = TodayHighlightLogic.computeRowState(prayer: p, selectedDayOffset: 0, activeCurrentPrayer: .isha, isPostMidnightBeforeFajr: true)
            #expect(!state.isActive && !state.isPast)
        }
        // Qiyam during post-midnight IS active
        let qiyam = TodayHighlightLogic.computeRowState(prayer: .qiyam, selectedDayOffset: 0, activeCurrentPrayer: .qiyam, isPostMidnightBeforeFajr: true)
        #expect(qiyam.isActive && !qiyam.isPast)

        // Midday Dhuhr: Fajr & Sunrise past, Dhuhr active, Asr upcoming
        #expect(TodayHighlightLogic.computeRowState(prayer: .fajr, selectedDayOffset: 0, activeCurrentPrayer: .dhuhr, isPostMidnightBeforeFajr: false).isPast)
        #expect(TodayHighlightLogic.computeRowState(prayer: .dhuhr, selectedDayOffset: 0, activeCurrentPrayer: .dhuhr, isPostMidnightBeforeFajr: false).isActive)
        let asr = TodayHighlightLogic.computeRowState(prayer: .asr, selectedDayOffset: 0, activeCurrentPrayer: .dhuhr, isPostMidnightBeforeFajr: false)
        #expect(!asr.isActive && !asr.isPast)

        // Browsing tomorrow highlights nothing
        let tomorrow = TodayHighlightLogic.computeRowState(prayer: .dhuhr, selectedDayOffset: 1, activeCurrentPrayer: .dhuhr, isPostMidnightBeforeFajr: false)
        #expect(!tomorrow.isActive && !tomorrow.isPast)
    }

    @Test func all14ScenesDecodeAtFullMac4KAndAll9FontsHaveValidDescriptors() throws {
        for theme in TodayTheme.allCases {
            for prayer in PrayerType.todayOrder {
                let url = try #require(MeeqatResources.sceneURL(theme: theme, prayer: prayer))
                let img = try #require(WallpaperRenderer.loadCGImage(from: url))
                #expect(img.width == 4160, "\(theme)_\(prayer) width")
                #expect(img.height == 2688, "\(theme)_\(prayer) height")
            }
        }

        let fontURLs = MeeqatResources.fontURLs()
        #expect(fontURLs.count == 9)
        for url in fontURLs {
            let descs = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]
            #expect(!(descs ?? []).isEmpty, "Invalid font file \(url.lastPathComponent)")
        }
    }

    @Test func desktopLayoutStyleDefaultsCleanlyAndRoundTripsAll3Modes() throws {
        #expect(DesktopLayoutStyle.allCases == [.livingCanvas, .editorialSplit, .minimalSanctuary])
        let legacyJson = Data("{}".utf8)
        let decodedLegacy = try JSONDecoder().decode(AppSettings.self, from: legacyJson)
        #expect(decodedLegacy.desktopLayoutStyle == .livingCanvas)

        for style in DesktopLayoutStyle.allCases {
            var settings = AppSettings()
            settings.desktopLayoutStyle = style
            let encoded = try JSONEncoder().encode(settings)
            let roundTripped = try JSONDecoder().decode(AppSettings.self, from: encoded)
            #expect(roundTripped.desktopLayoutStyle == style)
        }
    }

    @Test func privacyAuditConfirmsNetworkApisStayIsolatedToUpdater() throws {
        let thisFile = URL(fileURLWithPath: #filePath)
        let repoRoot = thisFile.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let sourcesDir = repoRoot.appendingPathComponent("Sources")
        let enumerator = try #require(FileManager.default.enumerator(at: sourcesDir, includingPropertiesForKeys: nil))
        var checkedFiles = 0
        while let fileURL = enumerator.nextObject() as? URL {
            guard fileURL.pathExtension == "swift" else { continue }
            checkedFiles += 1
            let relPath = fileURL.path.replacingOccurrences(of: sourcesDir.path + "/", with: "")
            if relPath.hasPrefix("MeeqatCore/Updater/") { continue }
            let content = try String(contentsOf: fileURL, encoding: .utf8)
            #expect(!content.contains("URLSession"), "Unexpected URLSession outside Updater in \(relPath)")
            #expect(!content.contains("NWConnection"), "Unexpected NWConnection outside Updater in \(relPath)")
        }
        #expect(checkedFiles >= 20)
    }
}
