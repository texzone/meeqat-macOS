import CoreGraphics
import Foundation
@testable import MeeqatCore
import Testing

@Suite("Repeats, Snooze, Cities, Wallpaper, Night Skies, Updater & Localizations")
struct RepeatSnoozeCityWallpaperUpdaterTests {
    @Test func snoozeOptionsOptInAndExactBoundaries() {
        let minute: Int64 = 60_000
        let both = SnoozeOptions(superEnabled: true, finalEnabled: true)
        let now: Int64 = 1_800_000_000_000
        let end = now + 30 * minute
        let defaults = SnoozeOptions()

        #expect(defaults.deadline(kind: .superSnooze, nowMs: now, snoozeMinutes: 5, endMs: end) == nil)
        #expect(defaults.deadline(kind: .finalReminder, nowMs: now, snoozeMinutes: 5, endMs: end) == nil)
        #expect(defaults.deadline(kind: .standard, nowMs: now, snoozeMinutes: 5, endMs: end) == now + 5 * minute)
        #expect(both.deadline(kind: .superSnooze, nowMs: now, snoozeMinutes: 15, endMs: end) == nil)
        #expect(both.deadline(kind: .superSnooze, nowMs: now, snoozeMinutes: 15, endMs: end + 1) == end)
        #expect(both.deadline(kind: .finalReminder, nowMs: now, snoozeMinutes: 5, endMs: end) == now + 15 * minute)
        #expect(both.deadline(kind: .finalReminder, nowMs: now + 1, snoozeMinutes: 5, endMs: end) == nil)
        #expect(both.deadline(kind: .standard, nowMs: now, snoozeMinutes: 5, endMs: now + 5 * minute) == nil)
    }

    @Test func repeatStateManagerDeliveryQuietGapSnoozeAndAcknowledge() {
        let mgr = RepeatStateManager()
        let startMs: Int64 = 1_800_000_000_000
        let endMs = startMs + 3_600_000
        let spec = RepeatSpec(key: "alarm/1/\(startMs)", minutes: 2, endMillis: endMs)

        #expect(mgr.onDelivery(spec: spec, expectedDueMillis: nil, nowMillis: startMs))
        #expect(!mgr.onDelivery(spec: spec, expectedDueMillis: nil, nowMillis: startMs))
        #expect(mgr.entry(forKey: spec.key)?.dueMillis == startMs + 120_000)

        mgr.ensureQuietGapAfter(spec: spec, ringEndMillis: startMs + 154_100)
        #expect(mgr.entry(forKey: spec.key)?.dueMillis == startMs + 154_100 + 120_000)

        #expect(mgr.snooze(spec: spec, dueMillis: startMs + 600_000))
        #expect(mgr.entry(forKey: spec.key)?.snoozed == true)

        mgr.acknowledge(key: spec.key)
        #expect(mgr.entry(forKey: spec.key) == nil)
    }

    @Test func offlineCityDatabaseSearchReverseGeocodeAndCoordinateParser() throws {
        let db = OfflineCityDatabase()
        let popular = db.topPopularCities(limit: 10)
        #expect(popular.count == 10)

        let ny = db.searchCities(query: "New York")
        #expect(ny.contains { $0.name.contains("New York") && $0.countryCode == "US" })

        let makkah = db.searchCities(query: "Mecca")
        #expect(!makkah.isEmpty)

        let istanbul = db.searchCities(query: "Istanbul")
        #expect(istanbul.contains { $0.countryCode == "TR" })

        let coords = try #require(db.parseCoordinates("40.7128°, -74.0060°"))
        #expect(abs(coords.latitude - 40.7128) < 0.0001)
        #expect(abs(coords.longitude - (-74.0060)) < 0.0001)
        #expect(db.parseCoordinates("999, 0") == nil)
        #expect(db.parseCoordinates("not coords") == nil)

        let nearest = db.reverseGeocode(latitude: 53.5461, longitude: -113.4938)
        #expect(nearest?.name == "Edmonton")
        #expect(nearest?.countryCode == "CA")
    }

    @Test func wallpaperCountdownPlacementAndRendering() throws {
        let settings = AppSettings(
            location: LocationConfig(name: "New York", latitude: 40.71, longitude: -74.01, timeZoneId: "America/New_York"),
            customNames: [.dhuhr: "Zuhr"],
            prayerNotifications: [.asr: PerPrayerNotificationConfig(timeAdjustmentMinutes: 13)]
        )
        let date = CalendarDate(year: 2026, month: 3, day: 7)
        let times = PrayerCalculationEngine.calculateDay(date: date, settings: settings)
        let cd = WallpaperCountdown(schedule: PrayerSchedule(settings: settings, now: times.dhuhr.addingTimeInterval(-33 * 60)))
        #expect(cd.prayer == .dhuhr)
        #expect(cd.minutes == 33)
        let lbl = cd.label(language: "en")
        #expect(lbl.text.contains("Zuhr"))

        let frame = LabelPlacement(width: 1080, height: 2400, lineWidth: 460, lineHeight: 56)
        let longer = LabelPlacement(width: 1080, height: 2400, lineWidth: 690, lineHeight: 56)
        let left = frame.place(style: WallpaperStyle(), centerX: 312, centerY: 500)
        let right = frame.place(style: WallpaperStyle(), centerX: 768, centerY: 500)
        let centered = frame.place(style: WallpaperStyle(), centerX: 540, centerY: 500)
        #expect(abs(longer.bounds(for: left).minX - 82) < 0.01)
        #expect(abs(longer.bounds(for: right).maxX - 998) < 0.01)
        #expect(abs(longer.bounds(for: centered).midX - 540) < 0.01)

        #expect(WallpaperGeometry.fitRect(width: 432, height: 960, imageWidth: 1280, imageHeight: 960) == CGRect(x: 0, y: 318, width: 432, height: 324))
        #expect(WallpaperGeometry.cropRect(width: 432, height: 960, imageWidth: 1280, imageHeight: 960, crop: 50) == CGRect(x: -424, y: 0, width: 1280, height: 960))

        for bg in [WallpaperBackground.night, .lake, .arches] {
            let style = WallpaperStyle(background: bg, serif: true, gold: true)
            let img = WallpaperRenderer.loadWallpaperImage(style: style, period: .maghrib, sky: nil)
            if bg != .night { #expect(img != nil) }
            let rendered = try #require(WallpaperRenderer.render(style: style, image: img, label: lbl, width: 640, height: 400))
            #expect(CGRect(x: 0, y: 0, width: 640, height: 400).contains(rendered.labelBounds))
        }

        // Hiding text renders pure background with empty bounds, skips minute ticks, and preserves Codable backwards compatibility
        let hiddenStyle = WallpaperStyle(background: .night, serif: true, gold: true, showText: false)
        let hiddenRender = try #require(WallpaperRenderer.render(style: hiddenStyle, image: nil, label: lbl, width: 320, height: 200))
        let noLabelRender = try #require(WallpaperRenderer.render(style: WallpaperStyle(background: .night), image: nil, label: nil, width: 320, height: 200))
        #expect(hiddenRender.labelBounds == .zero)
        #expect(hiddenRender.image.dataProvider?.data as Data? == noLabelRender.image.dataProvider?.data as Data?)

        let midWindowSched = PrayerSchedule(settings: settings, now: times.dhuhr.addingTimeInterval(-33 * 60))
        let tickWithText = WallpaperCountdown.nextRefreshDate(schedule: midWindowSched, showText: true)
        let tickWithoutText = WallpaperCountdown.nextRefreshDate(schedule: midWindowSched, showText: false)
        #expect(tickWithoutText > tickWithText)
        #expect(tickWithoutText == min(midWindowSched.refreshAt, midWindowSched.sceneRefreshAt ?? midWindowSched.refreshAt))

        let legacyJson = #"{"background":"LAKE","x":0.1,"y":0.4,"crop":50,"size":21,"serif":true,"gold":false,"photoRevision":0,"inset":0.05,"fitPhoto":true,"skies":[],"firstSlot":0}"#
        let decodedLegacy = try JSONDecoder().decode(WallpaperStyle.self, from: Data(legacyJson.utf8))
        #expect(decodedLegacy.showText == true)
        #expect(decodedLegacy.background == .lake)
        #expect(decodedLegacy.size == 21)

        let encodedHidden = try JSONEncoder().encode(hiddenStyle)
        let decodedHidden = try JSONDecoder().decode(WallpaperStyle.self, from: encodedHidden)
        #expect(decodedHidden.showText == false)

        // Randomize order preserves exact sky set, changes current sky immediately, and is a no-op for single sky
        let fiveSkies: [NightSky] = [.forestCanopy, .perseids, .starTrails, .polarNight, .aurora]
        let multi = WallpaperStyle(background: .skies, skies: fiveSkies, firstSlot: 100)
        let shuffled = multi.shuffledSkies(at: 102)
        #expect(Set(shuffled.skies) == Set(fiveSkies))
        #expect(shuffled.skies.count == fiveSkies.count)
        #expect(shuffled.skies != fiveSkies)
        #expect(shuffled.firstSlot == 102)
        #expect(shuffled.sky(at: 102) != multi.sky(at: 102))

        let twoSkies = WallpaperStyle(background: .skies, skies: [.aurora, .eclipse], firstSlot: 50)
        let shuffledTwo = twoSkies.shuffledSkies(at: 50)
        #expect(shuffledTwo.sky(at: 50) == .eclipse)
        #expect(shuffledTwo.skies == [.eclipse, .aurora])

        let oneSky = WallpaperStyle(background: .skies, skies: [.aurora], firstSlot: 50)
        #expect(oneSky.shuffledSkies(at: 55) == oneSky)
    }

    @Test func nightSkyCatalogHas60Mac4KSkiesAcross6AlbumsAndSha256InstallWorks() throws {
        #expect(NightSky.allCases.count == 60)
        #expect(SkyAlbum.allCases.count == 6)

        var seenNames: Set<String> = []
        var seenDigests: Set<String> = []
        for album in SkyAlbum.allCases {
            #expect(album.skies.count == 10)
            let p = album.preview
            #expect(p.url.hasPrefix("https://github.com/texzone/meeqat-macOS/releases/download/night-skies-mac-v1/"))
            #expect(p.bytes > 100_000)
            #expect(p.sha256.count == 64)
            _ = try GitHubReleaseClient.validateAllowedHttpsUrl(p.url)
            #expect(seenNames.insert(p.name).inserted)
            #expect(seenDigests.insert(p.sha256).inserted)
        }
        for sky in NightSky.allCases {
            let a = sky.asset
            #expect(a.url.hasPrefix("https://github.com/texzone/meeqat-macOS/releases/download/night-skies-mac-v1/"))
            #expect(a.name.hasSuffix("-mac-4k.jpg"))
            #expect(a.bytes > 500_000)
            #expect(a.sha256.count == 64)
            _ = try GitHubReleaseClient.validateAllowedHttpsUrl(a.url)
            #expect(seenNames.insert(a.name).inserted)
            #expect(seenDigests.insert(a.sha256).inserted)
            // Backwards compatibility with Android & legacy asset names + new Mac 4K asset name
            #expect(NightSky.fromAssetName(a.name) == sky)
            #expect(NightSky.fromAssetName(sky.rawValue) == sky)
            #expect(NightSky.fromAssetName(sky.rawValue.replacingOccurrences(of: "-hd.webp", with: ".webp")) == sky)
        }

        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("meeqat-sky-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let payload = Data("meeqat-sky-test-payload".utf8)
        let probe = tmpDir.appendingPathComponent("probe.bin")
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        try payload.write(to: probe)
        let digest = try GitHubReleaseClient.computeSha256(fileURL: probe)
        let asset = SkyAsset(name: "test-mac-4k.jpg", bytes: Int64(payload.count), sha256: digest, version: 1)
        let installed = try asset.install(in: tmpDir) { temp in
            try payload.write(to: temp)
        }
        #expect(asset.matches(fileURL: installed))
    }

    @Test func semVerAndGitHubHostAllowlistSecurity() throws {
        #expect(SemVer.isNewer(candidateTag: "v1.0.1", currentVersion: "1.0.0"))
        #expect(SemVer.isNewer(candidateTag: "v2.0.0", currentVersion: "1.9.9"))
        #expect(SemVer.isNewer(candidateTag: "1.2.0", currentVersion: "1.2.0-rc.1"))
        #expect(!SemVer.isNewer(candidateTag: "v1.0.0", currentVersion: "1.0.0"))
        #expect(!SemVer.isNewer(candidateTag: "v0.9.9", currentVersion: "1.0.0"))

        for ok in [
            "https://api.github.com/repos/texzone/meeqat-macOS/releases/latest",
            "https://github.com/texzone/meeqat-android/releases/download/night-skies-v2/forest-canopy-hd.webp",
            "https://objects.githubusercontent.com/asset/123",
            "https://release-assets.githubusercontent.com/asset/456",
        ] {
            _ = try GitHubReleaseClient.validateAllowedHttpsUrl(ok)
        }

        for blocked in [
            "http://api.github.com/repos/a/b",
            "https://evil.example.com/meeqat.dmg",
            "https://api.github.com.evil.com/repos/a/b",
            "https://user:pass@api.github.com/repos/a/b",
            "https://api.github.com:8443/repos/a/b",
            "https://raw.githubusercontent.com/a/b/main/x.dmg",
        ] {
            #expect(throws: GitHubSecurityError.self) {
                try GitHubReleaseClient.validateAllowedHttpsUrl(blocked)
            }
        }

        let json = """
        {
          "tag_name": "v1.2.0",
          "name": "Meeqat v1.2.0",
          "body": "Release notes",
          "published_at": "2026-12-25T10:00:00Z",
          "assets": [
            {"name": "Meeqat-1.2.0.dmg", "size": 12345678, "browser_download_url": "https://github.com/texzone/meeqat-macOS/releases/download/v1.2.0/Meeqat-1.2.0.dmg", "url": "https://api.github.com/repos/texzone/meeqat-macOS/releases/assets/1"},
            {"name": "Meeqat-1.2.0.dmg.sha256", "size": 90, "browser_download_url": "https://github.com/texzone/meeqat-macOS/releases/download/v1.2.0/Meeqat-1.2.0.dmg.sha256", "url": "https://api.github.com/repos/texzone/meeqat-macOS/releases/assets/2"}
          ]
        }
        """
        let info = try GitHubReleaseClient.parseReleaseJson(json)
        #expect(info.tagName == "v1.2.0")
        #expect(info.macAsset?.name == "Meeqat-1.2.0.dmg")
        #expect(info.sha256Asset != nil)
    }

    @Test func releaseNotesMarkdownParsesFullGitHubReleaseCleanly() throws {
        let md = """
        <!-- hidden comment -->
        ## Randomize Night Skies wallpaper order

        Shuffle your rotating 4K Night Skies lineup with *one* click (`meeqat_state_v1` preserved).

        - **Randomize order (Settings → Desktop wallpaper)** — Click **Randomize order** right next to `Auto-update` to shuffle your rotation immediately.
          - Sub-detail with ~~old~~ new behavior and [Release page](https://github.com/texzone/meeqat-macOS) plus [unsafe](javascript:alert(1)).
        1. First numbered step
        2. Second numbered step

        > Note: works offline once skies are downloaded.

        ---

        ```sh
        shasum -a 256 Meeqat-1.0.26-macOS-arm64.zip
        ```

        **Full Changelog**: https://github.com/texzone/meeqat-macOS/compare/v1.0.25...v1.0.26
        """

        let blocks = ReleaseNotesMarkdown.parse(md)
        #expect(blocks.count == 10)
        #expect(blocks[0] == .heading(level: 2, runs: [MarkdownRun(text: "Randomize Night Skies wallpaper order")]))

        if case .paragraph(let introRuns) = blocks[1] {
            #expect(introRuns.contains { $0.text == "one" && $0.italic })
            #expect(introRuns.contains { $0.text == "meeqat_state_v1" && $0.code && !$0.italic })
        } else {
            Issue.record("Expected paragraph at index 1")
        }

        if case .bulletItem(let depth, let runs) = blocks[2] {
            #expect(depth == 0)
            #expect(runs.first == MarkdownRun(text: "Randomize order (Settings → Desktop wallpaper)", bold: true))
            #expect(runs.contains { $0.text == "Auto-update" && $0.code })
        } else {
            Issue.record("Expected bulletItem at index 2")
        }

        if case .bulletItem(let depth, let subRuns) = blocks[3] {
            #expect(depth == 1)
            #expect(subRuns.contains { $0.text == "old" && $0.strikethrough })
            #expect(subRuns.contains { $0.text == "Release page" && $0.linkURL == "https://github.com/texzone/meeqat-macOS" })
            #expect(subRuns.contains { $0.text.contains("unsafe") && $0.linkURL == nil })
            #expect(!subRuns.contains { $0.linkURL?.contains("javascript") == true })
        } else {
            Issue.record("Expected nested bulletItem at index 3")
        }

        #expect(blocks[4] == .numberedItem(number: "1", depth: 0, runs: [MarkdownRun(text: "First numbered step")]))
        #expect(blocks[5] == .numberedItem(number: "2", depth: 0, runs: [MarkdownRun(text: "Second numbered step")]))
        #expect(blocks[6] == .blockquote(runs: [MarkdownRun(text: "Note: works offline once skies are downloaded.")]))
        #expect(blocks[7] == .divider)
        #expect(blocks[8] == .codeBlock(language: "sh", code: "shasum -a 256 Meeqat-1.0.26-macOS-arm64.zip"))

        if case .paragraph(let footerRuns) = blocks[9] {
            #expect(footerRuns.contains {
                $0.text == "v1.0.25...v1.0.26" && $0.linkURL == "https://github.com/texzone/meeqat-macOS/compare/v1.0.25...v1.0.26"
            })
        } else {
            Issue.record("Expected changelog link paragraph at index 9")
        }

        // Underscores inside identifiers must not trigger italic
        let snakeRuns = ReleaseNotesMarkdown.parseInline("Keep meeqat_state_v1 intact.")
        #expect(snakeRuns == [MarkdownRun(text: "Keep meeqat_state_v1 intact.")])

        let formattedDate = ReleaseNotesMarkdown.formatPublishedDate("2026-12-25T19:35:00Z", locale: Locale(identifier: "en_US"))
        #expect(formattedDate == "Dec 25, 2026")
    }

    @Test func all9LocalizationsHaveCompleteKeysAndCompassMathUnwrapsShortestArc() {
        let baseKeys = MeeqatLocalizer.shared.allKeys(for: "en")
        #expect(baseKeys.count > 450)
        for lang in MeeqatLanguage.bundledCodes {
            let keys = MeeqatLocalizer.shared.allKeys(for: lang)
            #expect(keys == baseKeys)
            #expect(MeeqatLocalizer.shared.array("compass_points", language: lang).count == 8)
        }
        #expect(MeeqatLocalizer.shared.isRTL(languageCode: "ar"))
        #expect(MeeqatLocalizer.shared.isRTL(languageCode: "ur"))
        #expect(!MeeqatLocalizer.shared.isRTL(languageCode: "en"))

        #expect(MeeqatLocalizer.shared.format("prayer_countdown", language: "en", "Fajr", "33 minutes") == "Fajr in 33 minutes")
        #expect(MeeqatLocalizer.shared.format("alarm_loop_summary", language: "en", 9, "1:03") == "Repeats 9× in full (1:03)")

        #expect(abs(CompassMath.shortestUnwrappedTarget(currentUnwrappedDeg: 359, targetAngleDeg: 1) - 361) < 0.001)
        #expect(abs(CompassMath.shortestUnwrappedTarget(currentUnwrappedDeg: 1, targetAngleDeg: 359) - (-1)) < 0.001)

        for theme in TodayTheme.allCases {
            for prayer in PrayerType.todayOrder {
                #expect(MeeqatResources.sceneURL(theme: theme, prayer: prayer) != nil)
            }
        }
        #expect(MeeqatResources.fontURLs().count == 9)
        #expect(MeeqatResources.licenseURLs().count == 8)
    }
}
