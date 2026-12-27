import Compression
import Foundation

/// User-selectable categories that can be exported into or imported from a Meeqat share code.
/// Raw values `0...7` are canonical wire-format bit positions in `MQ1-` codes.
public enum ShareCategory: Int, CaseIterable, Hashable, Codable, Identifiable, Sendable {
    case calculation = 0
    case sounds = 1
    case notifications = 2
    case alarms = 3
    case themes = 4
    case wallpaper = 5
    case personalization = 6
    case appPreferences = 7

    public var id: Int { rawValue }
    public var bitMask: UInt8 { UInt8(1 << rawValue) }

    public var titleKey: String {
        switch self {
        case .calculation: return "share_cat_calculation"
        case .sounds: return "share_cat_sounds"
        case .notifications: return "share_cat_notifications"
        case .alarms: return "share_cat_alarms"
        case .themes: return "share_cat_themes"
        case .wallpaper: return "share_cat_wallpaper"
        case .personalization: return "share_cat_personalization"
        case .appPreferences: return "share_cat_app_preferences"
        }
    }

    public var descriptionKey: String {
        switch self {
        case .calculation: return "share_cat_calculation_desc"
        case .sounds: return "share_cat_sounds_desc"
        case .notifications: return "share_cat_notifications_desc"
        case .alarms: return "share_cat_alarms_desc"
        case .themes: return "share_cat_themes_desc"
        case .wallpaper: return "share_cat_wallpaper_desc"
        case .personalization: return "share_cat_personalization_desc"
        case .appPreferences: return "share_cat_app_preferences_desc"
        }
    }

    public static let allSet: Set<ShareCategory> = Set(allCases)
}

public enum ShareCodeError: Error, LocalizedError, Equatable, Sendable {
    case empty
    case invalidPrefix
    case invalidBase64
    case corrupted
    case invalidChecksum
    case unsupportedVersion(Int)
    case emptySelection

    public var errorDescription: String? {
        switch self {
        case .empty: return "Share code is empty."
        case .invalidPrefix: return "Code must start with MQ1-."
        case .invalidBase64: return "Share code contains invalid characters."
        case .corrupted: return "Share code is incomplete or corrupted."
        case .invalidChecksum: return "Share code checksum did not match."
        case .unsupportedVersion(let v): return "Share code version \(v) requires a newer version of Meeqat."
        case .emptySelection: return "Select at least one category to share."
        }
    }
}

public struct CalculationSharePayload: Hashable, Sendable {
    public var calculationMethod: CalculationMethodOption
    public var madhab: MadhabOption
    public var highLatitudeRule: HighLatitudeOption
    public var hijri: HijriConfig
    public var timeAdjustments: [PrayerType: Int]

    public init(
        calculationMethod: CalculationMethodOption,
        madhab: MadhabOption,
        highLatitudeRule: HighLatitudeOption,
        hijri: HijriConfig,
        timeAdjustments: [PrayerType: Int]
    ) {
        self.calculationMethod = calculationMethod
        self.madhab = madhab
        self.highLatitudeRule = highLatitudeRule
        self.hijri = hijri
        self.timeAdjustments = timeAdjustments
    }
}

public struct SoundsSharePayload: Hashable, Sendable {
    public var notificationSound: MeeqatSound
    public var playbackDuration: AudioPlaybackDuration
    public var alarmSound: MeeqatSound
    public var alarmPlaybackDuration: AlarmPlaybackDuration
    public var perPrayerSoundOverrides: [PrayerType: MeeqatSound]
    public var perPrayerPlaybackOverrides: [PrayerType: AudioPlaybackDuration]

    public init(
        notificationSound: MeeqatSound,
        playbackDuration: AudioPlaybackDuration,
        alarmSound: MeeqatSound,
        alarmPlaybackDuration: AlarmPlaybackDuration,
        perPrayerSoundOverrides: [PrayerType: MeeqatSound],
        perPrayerPlaybackOverrides: [PrayerType: AudioPlaybackDuration]
    ) {
        self.notificationSound = notificationSound
        self.playbackDuration = playbackDuration
        self.alarmSound = alarmSound
        self.alarmPlaybackDuration = alarmPlaybackDuration
        self.perPrayerSoundOverrides = perPrayerSoundOverrides
        self.perPrayerPlaybackOverrides = perPrayerPlaybackOverrides
    }
}

public struct PrayerNotificationShareEntry: Hashable, Sendable {
    public var athanAlertEnabled: Bool
    public var athanSoundEnabled: Bool
    public var reminderEnabled: Bool
    public var reminderMinutesBefore: Int
    public var repeatMinutes: Int

    public init(
        athanAlertEnabled: Bool,
        athanSoundEnabled: Bool,
        reminderEnabled: Bool,
        reminderMinutesBefore: Int,
        repeatMinutes: Int
    ) {
        self.athanAlertEnabled = athanAlertEnabled
        self.athanSoundEnabled = athanSoundEnabled
        self.reminderEnabled = reminderEnabled
        self.reminderMinutesBefore = reminderMinutesBefore
        self.repeatMinutes = repeatMinutes
    }

    public static func defaultFor(_ prayer: PrayerType) -> PrayerNotificationShareEntry {
        let def = PerPrayerNotificationConfig.defaultFor(prayer)
        return PrayerNotificationShareEntry(
            athanAlertEnabled: def.athanAlertEnabled,
            athanSoundEnabled: def.athanSoundEnabled,
            reminderEnabled: def.reminderEnabled,
            reminderMinutesBefore: def.reminderMinutesBefore,
            repeatMinutes: def.repeatMinutes
        )
    }
}

public struct NotificationsSharePayload: Hashable, Sendable {
    public var highReliabilityAthan: Bool
    public var perPrayer: [PrayerType: PrayerNotificationShareEntry]

    public init(highReliabilityAthan: Bool, perPrayer: [PrayerType: PrayerNotificationShareEntry]) {
        self.highReliabilityAthan = highReliabilityAthan
        self.perPrayer = perPrayer
    }
}

public struct AlarmsSharePayload: Hashable, Sendable {
    public var alarmsMasterEnabled: Bool
    public var ishaWindowEndMode: IshaWindowEndMode
    public var alarmDefaults: AlarmDefaults
    public var snoozeOptions: SnoozeOptions
    public var alarmBackground: AlarmBackground
    public var alarmSky: NightSky?
    public var rules: [PrayerAlarmRule]

    public init(
        alarmsMasterEnabled: Bool,
        ishaWindowEndMode: IshaWindowEndMode,
        alarmDefaults: AlarmDefaults,
        snoozeOptions: SnoozeOptions,
        alarmBackground: AlarmBackground,
        alarmSky: NightSky?,
        rules: [PrayerAlarmRule]
    ) {
        self.alarmsMasterEnabled = alarmsMasterEnabled
        self.ishaWindowEndMode = ishaWindowEndMode
        self.alarmDefaults = alarmDefaults
        self.snoozeOptions = snoozeOptions
        self.alarmBackground = alarmBackground
        self.alarmSky = alarmSky
        self.rules = rules
    }
}

public struct ThemesSharePayload: Hashable, Sendable {
    public var todayTheme: TodayTheme
    public var showSevenTimes: Bool
    public var dynamicSkyTheme: Bool

    public init(todayTheme: TodayTheme, showSevenTimes: Bool, dynamicSkyTheme: Bool) {
        self.todayTheme = todayTheme
        self.showSevenTimes = showSevenTimes
        self.dynamicSkyTheme = dynamicSkyTheme
    }
}

public struct WallpaperSharePayload: Hashable, Sendable {
    public var style: WallpaperStyle

    public init(style: WallpaperStyle) {
        self.style = style
    }
}

public struct PersonalizationSharePayload: Hashable, Sendable {
    public var appLanguageCode: String?
    public var customNames: [PrayerType: String]

    public init(appLanguageCode: String?, customNames: [PrayerType: String]) {
        self.appLanguageCode = appLanguageCode
        self.customNames = customNames
    }
}

public struct AppPreferencesSharePayload: Hashable, Sendable {
    public var updateCheckInterval: UpdateCheckInterval
    public var updateWifiOnly: Bool

    public init(updateCheckInterval: UpdateCheckInterval, updateWifiOnly: Bool) {
        self.updateCheckInterval = updateCheckInterval
        self.updateWifiOnly = updateWifiOnly
    }
}

public struct MacOSShareExtras: Hashable, Sendable {
    public var liveDesktopWallpaperEnabled: Bool?
    public var showMenuBarCountdown: Bool?
    public var launchAtLogin: Bool?
    public var floatingWidgetStyle: DesktopWidgetStyle?
    public var hasAppExtras: Bool

    public init(
        liveDesktopWallpaperEnabled: Bool? = nil,
        showMenuBarCountdown: Bool? = nil,
        launchAtLogin: Bool? = nil,
        floatingWidgetStyle: DesktopWidgetStyle? = nil,
        hasAppExtras: Bool = false
    ) {
        self.liveDesktopWallpaperEnabled = liveDesktopWallpaperEnabled
        self.showMenuBarCountdown = showMenuBarCountdown
        self.launchAtLogin = launchAtLogin
        self.floatingWidgetStyle = floatingWidgetStyle
        self.hasAppExtras = hasAppExtras
    }
}

public struct ShareableSettingsBundle: Hashable, Sendable {
    public var calculation: CalculationSharePayload?
    public var sounds: SoundsSharePayload?
    public var notifications: NotificationsSharePayload?
    public var alarms: AlarmsSharePayload?
    public var themes: ThemesSharePayload?
    public var wallpaper: WallpaperSharePayload?
    public var personalization: PersonalizationSharePayload?
    public var appPreferences: AppPreferencesSharePayload?
    public var macOSExtras: MacOSShareExtras?
    public var alarmDeliveryMode: AlarmDeliveryMode?
    public var alertProgressDisplay: AlertProgressDisplay?
    public var beforePrayerEnds: BeforePrayerEndsConfig?
    public var ignoredPlatformExtrasCount: Int

    public init(
        calculation: CalculationSharePayload? = nil,
        sounds: SoundsSharePayload? = nil,
        notifications: NotificationsSharePayload? = nil,
        alarms: AlarmsSharePayload? = nil,
        themes: ThemesSharePayload? = nil,
        wallpaper: WallpaperSharePayload? = nil,
        personalization: PersonalizationSharePayload? = nil,
        appPreferences: AppPreferencesSharePayload? = nil,
        macOSExtras: MacOSShareExtras? = nil,
        alarmDeliveryMode: AlarmDeliveryMode? = nil,
        alertProgressDisplay: AlertProgressDisplay? = nil,
        beforePrayerEnds: BeforePrayerEndsConfig? = nil,
        ignoredPlatformExtrasCount: Int = 0
    ) {
        self.calculation = calculation
        self.sounds = sounds
        self.notifications = notifications
        self.alarms = alarms
        self.themes = themes
        self.wallpaper = wallpaper
        self.personalization = personalization
        self.appPreferences = appPreferences
        self.macOSExtras = macOSExtras
        self.alarmDeliveryMode = alarmDeliveryMode
        self.alertProgressDisplay = alertProgressDisplay
        self.beforePrayerEnds = beforePrayerEnds
        self.ignoredPlatformExtrasCount = ignoredPlatformExtrasCount
    }

    public var includedCategories: Set<ShareCategory> {
        var set: Set<ShareCategory> = []
        if calculation != nil { set.insert(.calculation) }
        if sounds != nil { set.insert(.sounds) }
        if notifications != nil { set.insert(.notifications) }
        if alarms != nil { set.insert(.alarms) }
        if themes != nil { set.insert(.themes) }
        if wallpaper != nil { set.insert(.wallpaper) }
        if personalization != nil { set.insert(.personalization) }
        if appPreferences != nil { set.insert(.appPreferences) }
        return set
    }

    public var orderedIncludedCategories: [ShareCategory] {
        ShareCategory.allCases.filter { includedCategories.contains($0) }
    }

    public func referencesCustomAudio(for selected: Set<ShareCategory>) -> Bool {
        if selected.contains(.sounds), let s = sounds {
            if s.notificationSound == .customImported || s.alarmSound == .customImported { return true }
            if s.perPrayerSoundOverrides.values.contains(.customImported) { return true }
            if case .custom(let sound, _) = s.playbackDuration, sound == .customImported { return true }
            if case .custom(let sound, _, _) = s.alarmPlaybackDuration, sound == .customImported { return true }
            for dur in s.perPrayerPlaybackOverrides.values {
                if case .custom(let sound, _) = dur, sound == .customImported { return true }
            }
        }
        if selected.contains(.alarms), selected.contains(.sounds), let a = alarms {
            for rule in a.rules {
                if rule.sound == .customImported { return true }
                if case .custom(let sound, _, _) = rule.playbackDuration, sound == .customImported { return true }
            }
        }
        return false
    }

    public func referencesCustomPhoto(for selected: Set<ShareCategory>) -> Bool {
        if selected.contains(.alarms), alarms?.alarmBackground == .photo { return true }
        if selected.contains(.wallpaper), wallpaper?.style.background == .photo { return true }
        return false
    }

    public func referencesNightSkies(for selected: Set<ShareCategory>) -> Bool {
        if selected.contains(.alarms), alarms?.alarmBackground == .sky, alarms?.alarmSky != nil { return true }
        if selected.contains(.wallpaper), let w = wallpaper, w.style.background == .skies, !w.style.skies.isEmpty { return true }
        return false
    }
}

public struct ShareApplyResult: Hashable, Sendable {
    public var settings: AppSettings
    public var alarmRules: [PrayerAlarmRule]
    public var alarmDefaults: AlarmDefaults
    public var wallpaperStyle: WallpaperStyle
    public var appliedCategories: Set<ShareCategory>
    public var fellBackCustomAudio: Bool
    public var fellBackCustomPhoto: Bool
    public var referencesNightSkies: Bool
    public var ignoredPlatformExtrasCount: Int
    public var importedLaunchAtLogin: Bool?
    public var importedFloatingWidgetStyle: DesktopWidgetStyle??
}

/// Compact cross-platform bit-packed + optional raw-DEFLATE + CRC-16 settings share codec (`MQ1-`).
/// Wire-compatible bit-for-bit with Android's `SettingsShareCodec.kt`.
public enum SettingsShareCodec {
    public static let prefix = "MQ1-"
    public static let formatVersion = 1
    private static let macOSExtrasTag: UInt8 = 0x10
    private static let alertExtrasTag: UInt8 = 0x11
    private static let wallpaperExtrasTag: UInt8 = 0x12
    private static let alertProgressTag: UInt8 = 0x13
    private static let maxDecompressedBytes = 32_768
    private static let maxAlarmRules = 64
    private static let maxStringBytes = 200

    // MARK: - Canonical Wire Tables (must match Android exactly)

    private static let canonicalMethods: [CalculationMethodOption] = [
        .muslimWorldLeague, .egyptian, .karachi, .ummAlQura,
        .dubai, .moonsightingCommittee, .northAmerica, .kuwait,
        .qatar, .singapore, .tehran, .turkey, .jordan, .edmonton,
    ]

    private static let canonicalMadhabs: [MadhabOption] = [.shafi, .hanafi]

    private static let canonicalHighLat: [HighLatitudeOption] = [
        .middleOfTheNight, .seventhOfTheNight, .twilightAngle,
    ]

    private static let canonicalHijriModes: [HijriCalendarMode] = [
        .ummAlQura, .islamicCivil, .islamicTabular,
    ]

    private static let canonicalSounds: [MeeqatSound] = [
        .athanClassic, .athanAaqib, .hijazDawn, .brassSanctuary,
        .fajrHorizon, .crescentEcho, .medinaBreeze, .softPulse,
        .systemDefault, .customImported,
    ]

    private static let canonicalTimingModes: [AlarmTimingMode] = [
        .minutesBeforeEnd, .percentElapsed, .offsetFromStart,
    ]

    private static let canonicalIshaEnd: [IshaWindowEndMode] = [
        .nextFajr, .islamicMidnight,
    ]

    private static let canonicalAlarmBg: [AlarmBackground] = [
        .prayer, .classic, .photo, .sky,
    ]

    private static let canonicalThemes: [TodayTheme] = [.lakeside, .architecture]

    private static let canonicalWallBg: [WallpaperBackground] = [
        .night, .lake, .arches, .photo, .skies,
    ]

    private static let canonicalLanguages: [String?] = [
        nil, "en", "ar", "tr", "id", "ms", "ur", "fr", "de", "es",
    ]

    private static let canonicalUpdateIntervals: [UpdateCheckInterval] = [
        .off, .every12h, .daily,
    ]

    private static let reminderPresets: [Int] = [5, 10, 15, 30]

    private static let canonicalPrayers: [PrayerType] = [
        .fajr, .sunrise, .dhuhr, .asr, .maghrib, .isha, .qiyam,
    ]

    private static let dailyPrayers: [PrayerType] = [
        .fajr, .sunrise, .dhuhr, .asr, .maghrib, .isha,
    ]

    private static let allSkies: [NightSky] = NightSky.allCases

    // MARK: - Encode

    public static func encode(
        settings: AppSettings,
        alarmRules: [PrayerAlarmRule],
        alarmDefaults: AlarmDefaults,
        wallpaperStyle: WallpaperStyle,
        categories: Set<ShareCategory>,
        includeMacOSExtras: Bool = true
    ) throws -> String {
        guard !categories.isEmpty else { throw ShareCodeError.emptySelection }

        var mask: UInt8 = 0
        for cat in categories { mask |= cat.bitMask }

        let writer = BitWriter()
        writer.writeBits(Int(mask), count: 8)

        if categories.contains(.calculation) {
            encodeCalculation(settings, into: writer)
        }
        if categories.contains(.sounds) {
            encodeSounds(settings, into: writer)
        }
        if categories.contains(.notifications) {
            encodeNotifications(settings, into: writer)
        }
        if categories.contains(.alarms) {
            encodeAlarms(
                settings: settings,
                alarmRules: alarmRules,
                alarmDefaults: alarmDefaults,
                includeSounds: categories.contains(.sounds),
                into: writer
            )
        }
        if categories.contains(.themes) {
            encodeThemes(settings, into: writer)
        }
        if categories.contains(.wallpaper) {
            encodeWallpaper(wallpaperStyle, into: writer)
        }
        if categories.contains(.personalization) {
            encodePersonalization(settings, into: writer)
        }
        if categories.contains(.appPreferences) {
            encodeAppPreferences(settings, into: writer)
        }

        var payload = writer.finishBytes()

        // Forward-compatible TLV (0x11) for AlarmDeliveryMode & BeforePrayerEnds when non-default.
        let emitDelivery = categories.contains(.alarms) && settings.alarmDeliveryMode != .fullScreenAlarm
        let emitBpe = categories.contains(.notifications) && settings.beforePrayerEnds != BeforePrayerEndsConfig()
        if emitDelivery || emitBpe {
            let alertWriter = BitWriter()
            alertWriter.writeBit(emitDelivery)
            if emitDelivery {
                alertWriter.writeBit(settings.alarmDeliveryMode == .popupNotification)
            }
            alertWriter.writeBit(emitBpe)
            if emitBpe {
                let bpe = settings.beforePrayerEnds
                alertWriter.writeBit(bpe.enabled)
                alertWriter.writeBits(bpe.leadMinutes, count: 7)
                alertWriter.writeBit(bpe.repeatEnabled)
                alertWriter.writeBits(bpe.repeatIntervalMinutes, count: 6)
                alertWriter.writeBits(bpe.enabledTargetsMask & BeforePrayerEndsTarget.allMask, count: 7)
                alertWriter.writeBit(bpe.playSound)
            }
            let alertBytes = alertWriter.finishBytes()
            payload.append(alertExtrasTag)
            appendVarUint(alertBytes.count, to: &payload)
            payload.append(contentsOf: alertBytes)
        }

        // Forward-compatible TLV (0x12) for wallpaper overlay flags when non-default (e.g. showText == false).
        if categories.contains(.wallpaper) && !wallpaperStyle.showText {
            let wallExtWriter = BitWriter()
            wallExtWriter.writeBit(wallpaperStyle.showText)
            let wallExtBytes = wallExtWriter.finishBytes()
            payload.append(wallpaperExtrasTag)
            appendVarUint(wallExtBytes.count, to: &payload)
            payload.append(contentsOf: wallExtBytes)
        }

        // Forward-compatible TLV (0x13) for AlertProgressDisplay when non-default (.both).
        if (categories.contains(.alarms) || categories.contains(.notifications)) && settings.alertProgressDisplay != .both {
            let progWriter = BitWriter()
            let code: Int
            switch settings.alertProgressDisplay {
            case .both: code = 0
            case .percentElapsed: code = 1
            case .timeRemaining: code = 2
            }
            progWriter.writeBits(code, count: 2)
            let progBytes = progWriter.finishBytes()
            payload.append(alertProgressTag)
            appendVarUint(progBytes.count, to: &payload)
            payload.append(contentsOf: progBytes)
        }

        // Optional TLV trailer for macOS-only settings (ignored cleanly by Android/iOS).
        if includeMacOSExtras {
            let hasWall = categories.contains(.wallpaper)
            let hasApp = categories.contains(.appPreferences)
            if hasWall || hasApp {
                let extWriter = BitWriter()
                extWriter.writeBit(hasWall)
                if hasWall {
                    extWriter.writeBit(settings.liveDesktopWallpaperEnabled)
                }
                extWriter.writeBit(hasApp)
                if hasApp {
                    extWriter.writeBit(settings.showMenuBarCountdown)
                    extWriter.writeBit(settings.launchAtLogin)
                    let widgetCode: Int
                    switch settings.floatingWidgetStyle {
                    case nil: widgetCode = 0
                    case .smallNextPrayer: widgetCode = 1
                    case .mediumDailySchedule: widgetCode = 2
                    case .stripCountdowns: widgetCode = 3
                    }
                    extWriter.writeBits(widgetCode, count: 2)
                }
                let extBytes = extWriter.finishBytes()
                payload.append(macOSExtrasTag)
                appendVarUint(extBytes.count, to: &payload)
                payload.append(contentsOf: extBytes)
            }
        }

        var isCompressed = false
        var body = payload
        if let compressed = rawDeflateCompress(payload), compressed.count < payload.count {
            isCompressed = true
            body = compressed
        }

        let flags: UInt8 = UInt8(formatVersion & 0x07) | (isCompressed ? 0x08 : 0x00)
        var frame: [UInt8] = [flags]
        frame.append(contentsOf: body)
        let crc = crc16CCITT(frame)
        frame.append(UInt8((crc >> 8) & 0xFF))
        frame.append(UInt8(crc & 0xFF))

        return prefix + base64UrlEncode(frame)
    }

    // MARK: - Decode

    public static func decode(_ rawCode: String) throws -> ShareableSettingsBundle {
        let stripped = rawCode.filter { !$0.isWhitespace }
        guard !stripped.isEmpty else { throw ShareCodeError.empty }

        let upperPrefix = String(stripped.prefix(4)).uppercased()
        guard upperPrefix == "MQ1-" || upperPrefix == "MQ1:" else {
            // Check if it looks like a newer MQ<N>- prefix
            if stripped.count >= 4,
               stripped.prefix(2).uppercased() == "MQ",
               let vDigit = stripped.dropFirst(2).first?.wholeNumberValue,
               vDigit != formatVersion,
               let sep = stripped.dropFirst(3).first,
               sep == "-" || sep == ":" {
                throw ShareCodeError.unsupportedVersion(vDigit)
            }
            throw ShareCodeError.invalidPrefix
        }

        let b64Part = String(stripped.dropFirst(4))
        guard !b64Part.isEmpty else { throw ShareCodeError.corrupted }
        guard let frame = base64UrlDecode(b64Part) else { throw ShareCodeError.invalidBase64 }
        guard frame.count >= 4 else { throw ShareCodeError.corrupted }

        let expectedCrc = (UInt16(frame[frame.count - 2]) << 8) | UInt16(frame[frame.count - 1])
        let contentSlice = Array(frame[0..<(frame.count - 2)])
        guard crc16CCITT(contentSlice) == expectedCrc else { throw ShareCodeError.invalidChecksum }

        let flags = contentSlice[0]
        let version = Int(flags & 0x07)
        guard version == formatVersion else { throw ShareCodeError.unsupportedVersion(version) }
        let isCompressed = (flags & 0x08) != 0

        let rawBody = Array(contentSlice.dropFirst())
        guard !rawBody.isEmpty else { throw ShareCodeError.corrupted }

        let payload: [UInt8]
        if isCompressed {
            guard let decompressed = rawDeflateDecompress(rawBody), !decompressed.isEmpty else {
                throw ShareCodeError.corrupted
            }
            payload = decompressed
        } else {
            payload = rawBody
        }

        let reader = BitReader(bytes: payload)
        let mask = UInt8(try reader.readBits(8))
        guard mask != 0 else { throw ShareCodeError.corrupted }

        var bundle = ShareableSettingsBundle()
        if (mask & ShareCategory.calculation.bitMask) != 0 {
            bundle.calculation = try decodeCalculation(from: reader)
        }
        if (mask & ShareCategory.sounds.bitMask) != 0 {
            bundle.sounds = try decodeSounds(from: reader)
        }
        if (mask & ShareCategory.notifications.bitMask) != 0 {
            bundle.notifications = try decodeNotifications(from: reader)
        }
        if (mask & ShareCategory.alarms.bitMask) != 0 {
            bundle.alarms = try decodeAlarms(from: reader)
        }
        if (mask & ShareCategory.themes.bitMask) != 0 {
            bundle.themes = try decodeThemes(from: reader)
        }
        if (mask & ShareCategory.wallpaper.bitMask) != 0 {
            bundle.wallpaper = try decodeWallpaper(from: reader)
        }
        if (mask & ShareCategory.personalization.bitMask) != 0 {
            bundle.personalization = try decodePersonalization(from: reader)
        }
        if (mask & ShareCategory.appPreferences.bitMask) != 0 {
            bundle.appPreferences = try decodeAppPreferences(from: reader)
        }

        // Byte-align and parse any trailing TLV extension blocks
        reader.alignToByte()
        var offset = reader.byteOffset
        while offset < payload.count {
            let tag = payload[offset]
            offset += 1
            let length = try readVarUint(from: payload, offset: &offset)
            guard length >= 0, offset + length <= payload.count else { throw ShareCodeError.corrupted }
            let slice = Array(payload[offset..<(offset + length)])
            offset += length

            if tag == macOSExtrasTag {
                let extReader = BitReader(bytes: slice)
                var extras = MacOSShareExtras()
                let hasWall = try extReader.readBit()
                if hasWall {
                    extras.liveDesktopWallpaperEnabled = try extReader.readBit()
                }
                let hasApp = try extReader.readBit()
                if hasApp {
                    extras.hasAppExtras = true
                    extras.showMenuBarCountdown = try extReader.readBit()
                    extras.launchAtLogin = try extReader.readBit()
                    let widgetCode = try extReader.readBits(2)
                    switch widgetCode {
                    case 1: extras.floatingWidgetStyle = .smallNextPrayer
                    case 2: extras.floatingWidgetStyle = .mediumDailySchedule
                    case 3: extras.floatingWidgetStyle = .stripCountdowns
                    default: extras.floatingWidgetStyle = nil
                    }
                }
                bundle.macOSExtras = extras
            } else if tag == alertExtrasTag {
                let extReader = BitReader(bytes: slice)
                if try extReader.readBit() {
                    bundle.alarmDeliveryMode = (try extReader.readBit()) ? .popupNotification : .fullScreenAlarm
                }
                if try extReader.readBit() {
                    let bpeEnabled = try extReader.readBit()
                    let lead = try extReader.readBits(7)
                    let repOn = try extReader.readBit()
                    let repMin = try extReader.readBits(6)
                    let targets = try extReader.readBits(7)
                    let sound = try extReader.readBit()
                    guard BeforePrayerEndsConfig.leadRange.contains(lead),
                          BeforePrayerEndsConfig.repeatRange.contains(repMin)
                    else { throw ShareCodeError.corrupted }
                    bundle.beforePrayerEnds = BeforePrayerEndsConfig(
                        enabled: bpeEnabled,
                        leadMinutes: lead,
                        repeatEnabled: repOn,
                        repeatIntervalMinutes: repMin,
                        enabledTargetsMask: targets,
                        playSound: sound
                    )
                }
            } else if tag == wallpaperExtrasTag {
                let extReader = BitReader(bytes: slice)
                let showText = try extReader.readBit()
                if var wall = bundle.wallpaper {
                    wall.style.showText = showText
                    bundle.wallpaper = wall
                }
            } else if tag == alertProgressTag {
                let extReader = BitReader(bytes: slice)
                let code = try extReader.readBits(2)
                switch code {
                case 0: bundle.alertProgressDisplay = .both
                case 1: bundle.alertProgressDisplay = .percentElapsed
                case 2: bundle.alertProgressDisplay = .timeRemaining
                default: throw ShareCodeError.corrupted
                }
            } else {
                // Unknown or other-platform TLV block: ignore safely.
                bundle.ignoredPlatformExtrasCount += 1
            }
        }

        return bundle
    }

    // MARK: - Apply

    public static func apply(
        _ bundle: ShareableSettingsBundle,
        selectedCategories: Set<ShareCategory>,
        toSettings currentSettings: AppSettings,
        currentAlarmRules: [PrayerAlarmRule],
        currentAlarmDefaults: AlarmDefaults,
        currentWallpaperStyle: WallpaperStyle,
        hasLocalCustomAudio: Bool,
        hasLocalAlarmPhoto: Bool,
        hasLocalWallpaperPhoto: Bool
    ) -> ShareApplyResult {
        let effective = selectedCategories.intersection(bundle.includedCategories)
        var settings = currentSettings
        var rules = currentAlarmRules
        var defaults = currentAlarmDefaults
        var wallpaper = currentWallpaperStyle
        var fellBackAudio = false
        var fellBackPhoto = false
        var importedLaunch: Bool? = nil
        var importedWidget: DesktopWidgetStyle?? = nil

        func sanitizeSound(_ sound: MeeqatSound, fallback: MeeqatSound) -> MeeqatSound {
            if sound == .customImported && !hasLocalCustomAudio {
                fellBackAudio = true
                return fallback
            }
            return sound
        }

        func sanitizeOptionalSound(_ sound: MeeqatSound?) -> MeeqatSound? {
            guard let sound else { return nil }
            if sound == .customImported && !hasLocalCustomAudio {
                fellBackAudio = true
                return nil
            }
            return sound
        }

        func sanitizeAudioPlayback(_ dur: AudioPlaybackDuration, targetSound: MeeqatSound) -> AudioPlaybackDuration {
            if case .custom(let s, _) = dur, s == .customImported, !hasLocalCustomAudio {
                fellBackAudio = true
                return .full
            }
            return dur.forSound(targetSound)
        }

        func sanitizeOptionalAudioPlayback(_ dur: AudioPlaybackDuration?, targetSound: MeeqatSound) -> AudioPlaybackDuration? {
            guard let dur else { return nil }
            if case .custom(let s, _) = dur, s == .customImported, !hasLocalCustomAudio {
                fellBackAudio = true
                return nil
            }
            let checked = dur.forSound(targetSound)
            if case .custom(let s, _) = dur, s != targetSound {
                return nil
            }
            return checked
        }

        func sanitizeAlarmPlayback(_ dur: AlarmPlaybackDuration, targetSound: MeeqatSound) -> AlarmPlaybackDuration {
            if case .custom(let s, _, _) = dur, s == .customImported, !hasLocalCustomAudio {
                fellBackAudio = true
                return .defaultDuration
            }
            return dur.forSound(targetSound)
        }

        func sanitizeOptionalAlarmPlayback(_ dur: AlarmPlaybackDuration?, targetSound: MeeqatSound) -> AlarmPlaybackDuration? {
            guard let dur else { return nil }
            if case .custom(let s, _, _) = dur, s == .customImported, !hasLocalCustomAudio {
                fellBackAudio = true
                return nil
            }
            if case .custom(let s, _, _) = dur, s != targetSound {
                return nil
            }
            return dur.forSound(targetSound)
        }

        // 0. Calculation & Hijri
        if effective.contains(.calculation), let calc = bundle.calculation {
            settings.calculationMethod = calc.calculationMethod
            settings.madhab = calc.madhab
            settings.highLatitudeRule = calc.highLatitudeRule
            settings.hijri = HijriConfig(mode: calc.hijri.mode, dayOffset: calc.hijri.clampedOffset)
            settings.pendingMethodBanner = nil
            settings.handledAutoMethodCountry = settings.location.countryCode
            for p in dailyPrayers {
                var cfg = settings.notificationConfig(for: p)
                cfg.timeAdjustmentMinutes = min(max(-190, calc.timeAdjustments[p] ?? 0), 190)
                settings.prayerNotifications[p] = cfg
            }
        }

        // 1. Sounds
        if effective.contains(.sounds), let sounds = bundle.sounds {
            let notifSound = sanitizeSound(sounds.notificationSound, fallback: .athanClassic)
            let alarmSound = sanitizeSound(sounds.alarmSound, fallback: .fajrHorizon)
            settings.notificationSound = notifSound
            settings.playbackDuration = sanitizeAudioPlayback(sounds.playbackDuration, targetSound: notifSound)
            settings.alarmSound = alarmSound
            settings.alarmPlaybackDuration = sanitizeAlarmPlayback(sounds.alarmPlaybackDuration, targetSound: alarmSound)
            for p in dailyPrayers {
                var cfg = settings.notificationConfig(for: p)
                let overrideSound = sanitizeOptionalSound(sounds.perPrayerSoundOverrides[p])
                let effectiveSound = overrideSound ?? notifSound
                cfg.soundOverride = overrideSound
                cfg.playbackOverride = sanitizeOptionalAudioPlayback(
                    sounds.perPrayerPlaybackOverrides[p],
                    targetSound: effectiveSound
                )
                settings.prayerNotifications[p] = cfg
            }
        }

        // 2. Notifications
        if effective.contains(.notifications), let notifs = bundle.notifications {
            settings.highReliabilityAthan = notifs.highReliabilityAthan
            settings.beforePrayerEnds = bundle.beforePrayerEnds ?? BeforePrayerEndsConfig()
            if let prog = bundle.alertProgressDisplay {
                settings.alertProgressDisplay = prog
            } else if !effective.contains(.alarms) {
                settings.alertProgressDisplay = .both
            }
            for p in dailyPrayers {
                let incoming = notifs.perPrayer[p] ?? PrayerNotificationShareEntry.defaultFor(p)
                var cfg = settings.notificationConfig(for: p)
                cfg.athanAlertEnabled = incoming.athanAlertEnabled
                cfg.athanSoundEnabled = incoming.athanSoundEnabled
                cfg.reminderEnabled = incoming.reminderEnabled
                cfg.reminderMinutesBefore = min(max(1, incoming.reminderMinutesBefore), 120)
                cfg.repeatMinutes = min(max(0, incoming.repeatMinutes), maxRepeatMinutes)
                settings.prayerNotifications[p] = cfg
            }
        }

        // 3. Alarms
        if effective.contains(.alarms), let alarms = bundle.alarms {
            settings.alarmsMasterEnabled = alarms.alarmsMasterEnabled
            settings.alarmDeliveryMode = bundle.alarmDeliveryMode ?? .fullScreenAlarm
            settings.alertProgressDisplay = bundle.alertProgressDisplay ?? .both
            settings.ishaWindowEndMode = alarms.ishaWindowEndMode
            settings.snoozeOptions = alarms.snoozeOptions
            settings.skippedAlarmDates = [:]
            defaults = alarms.alarmDefaults

            if alarms.alarmBackground == .photo && !hasLocalAlarmPhoto {
                fellBackPhoto = true
                settings.alarmBackground = .prayer
                settings.alarmSky = nil
            } else if alarms.alarmBackground == .sky {
                if let sky = alarms.alarmSky {
                    settings.alarmBackground = .sky
                    settings.alarmSky = sky.asset.name
                } else {
                    settings.alarmBackground = .prayer
                    settings.alarmSky = nil
                }
            } else {
                settings.alarmBackground = alarms.alarmBackground
                settings.alarmSky = nil
            }

            let applyRuleSounds = effective.contains(.sounds)
            rules = alarms.rules.enumerated().map { idx, rule in
                var copy = rule
                copy.id = Int64(idx + 1)
                if applyRuleSounds {
                    let ruleSound = sanitizeOptionalSound(rule.sound)
                    let targetSound = ruleSound ?? settings.alarmSound
                    copy.sound = ruleSound
                    copy.playbackDuration = sanitizeOptionalAlarmPlayback(rule.playbackDuration, targetSound: targetSound)
                } else {
                    copy.sound = nil
                    copy.playbackDuration = nil
                }
                return copy
            }
        }

        // 4. Themes
        if effective.contains(.themes), let themes = bundle.themes {
            settings.todayTheme = themes.todayTheme
            settings.showSevenTimes = themes.showSevenTimes
            settings.dynamicSkyTheme = themes.dynamicSkyTheme
        }

        // 5. Wallpaper
        if effective.contains(.wallpaper), let wall = bundle.wallpaper {
            var next = wall.style
            next.photoRevision = currentWallpaperStyle.photoRevision
            next.firstSlot = currentWallpaperStyle.firstSlot
            next.customPhotoPath = currentWallpaperStyle.customPhotoPath
            if next.background == .photo && !hasLocalWallpaperPhoto {
                fellBackPhoto = true
                next.background = .night
            }
            if next.background == .skies && next.skies.isEmpty {
                next.background = .night
            }
            wallpaper = next

            if let liveDesktop = bundle.macOSExtras?.liveDesktopWallpaperEnabled {
                settings.liveDesktopWallpaperEnabled = liveDesktop
            }
        }

        // 6. Personalization
        if effective.contains(.personalization), let pers = bundle.personalization {
            settings.appLanguageCode = pers.appLanguageCode
            var cleaned: [PrayerType: String] = [:]
            for p in dailyPrayers {
                if let raw = pers.customNames[p]?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
                    cleaned[p] = raw
                }
            }
            settings.customNames = cleaned
        }

        // 7. App preferences
        if effective.contains(.appPreferences), let prefs = bundle.appPreferences {
            settings.updateCheckInterval = prefs.updateCheckInterval
            settings.updateWifiOnly = prefs.updateWifiOnly

            if let extras = bundle.macOSExtras, extras.hasAppExtras {
                if let showBar = extras.showMenuBarCountdown {
                    settings.showMenuBarCountdown = showBar
                }
                if let launch = extras.launchAtLogin {
                    settings.launchAtLogin = launch
                    importedLaunch = launch
                }
                settings.floatingWidgetStyle = extras.floatingWidgetStyle
                importedWidget = .some(extras.floatingWidgetStyle)
            }
        }

        return ShareApplyResult(
            settings: settings,
            alarmRules: rules,
            alarmDefaults: defaults,
            wallpaperStyle: wallpaper,
            appliedCategories: effective,
            fellBackCustomAudio: fellBackAudio,
            fellBackCustomPhoto: fellBackPhoto,
            referencesNightSkies: bundle.referencesNightSkies(for: effective),
            ignoredPlatformExtrasCount: bundle.ignoredPlatformExtrasCount,
            importedLaunchAtLogin: importedLaunch,
            importedFloatingWidgetStyle: importedWidget
        )
    }

    // MARK: - Section Encoders

    private static func encodeCalculation(_ settings: AppSettings, into w: BitWriter) {
        w.writeBits(canonicalMethods.firstIndex(of: settings.calculationMethod) ?? 3, count: 4)
        w.writeBits(canonicalMadhabs.firstIndex(of: settings.madhab) ?? 0, count: 1)
        w.writeBits(canonicalHighLat.firstIndex(of: settings.highLatitudeRule) ?? 0, count: 2)
        w.writeBits(canonicalHijriModes.firstIndex(of: settings.hijri.mode) ?? 0, count: 2)
        w.writeBits(settings.hijri.clampedOffset + 2, count: 3)

        var adjMask = 0
        for (i, p) in dailyPrayers.enumerated() {
            if settings.adjustmentFor(p) != 0 { adjMask |= (1 << i) }
        }
        w.writeBit(adjMask != 0)
        if adjMask != 0 {
            w.writeBits(adjMask, count: 6)
            for (i, p) in dailyPrayers.enumerated() where (adjMask & (1 << i)) != 0 {
                w.writeBits(settings.adjustmentFor(p) + 190, count: 9)
            }
        }
    }

    private static func decodeCalculation(from r: BitReader) throws -> CalculationSharePayload {
        let methodIdx = try r.readBits(4)
        let madhabIdx = try r.readBits(1)
        let highLatIdx = try r.readBits(2)
        let hijriModeIdx = try r.readBits(2)
        let hijriOffRaw = try r.readBits(3)
        guard methodIdx < canonicalMethods.count,
              madhabIdx < canonicalMadhabs.count,
              highLatIdx < canonicalHighLat.count,
              hijriModeIdx < canonicalHijriModes.count,
              hijriOffRaw <= 4
        else { throw ShareCodeError.corrupted }

        var adjustments: [PrayerType: Int] = [:]
        if try r.readBit() {
            let adjMask = try r.readBits(6)
            for (i, p) in dailyPrayers.enumerated() where (adjMask & (1 << i)) != 0 {
                let raw = try r.readBits(9)
                guard raw <= 380 else { throw ShareCodeError.corrupted }
                adjustments[p] = raw - 190
            }
        }
        return CalculationSharePayload(
            calculationMethod: canonicalMethods[methodIdx],
            madhab: canonicalMadhabs[madhabIdx],
            highLatitudeRule: canonicalHighLat[highLatIdx],
            hijri: HijriConfig(mode: canonicalHijriModes[hijriModeIdx], dayOffset: hijriOffRaw - 2),
            timeAdjustments: adjustments
        )
    }

    private static func encodeSounds(_ settings: AppSettings, into w: BitWriter) {
        w.writeBits(soundId(settings.notificationSound), count: 4)
        encodeAudioPlayback(settings.playbackDuration, into: w)
        w.writeBits(soundId(settings.alarmSound), count: 4)
        encodeAlarmPlayback(settings.alarmPlaybackDuration, into: w)

        var overrideMask = 0
        for (i, p) in dailyPrayers.enumerated() {
            let cfg = settings.notificationConfig(for: p)
            if cfg.soundOverride != nil || cfg.playbackOverride != nil {
                overrideMask |= (1 << i)
            }
        }
        w.writeBit(overrideMask != 0)
        if overrideMask != 0 {
            w.writeBits(overrideMask, count: 6)
            for (i, p) in dailyPrayers.enumerated() where (overrideMask & (1 << i)) != 0 {
                let cfg = settings.notificationConfig(for: p)
                w.writeBit(cfg.soundOverride != nil)
                if let ov = cfg.soundOverride {
                    w.writeBits(soundId(ov), count: 4)
                }
                w.writeBit(cfg.playbackOverride != nil)
                if let pb = cfg.playbackOverride {
                    encodeAudioPlayback(pb, into: w)
                }
            }
        }
    }

    private static func decodeSounds(from r: BitReader) throws -> SoundsSharePayload {
        let notifSound = try readSound(from: r)
        let playback = try decodeAudioPlayback(from: r)
        let alarmSound = try readSound(from: r)
        let alarmPlayback = try decodeAlarmPlayback(from: r)

        var soundOverrides: [PrayerType: MeeqatSound] = [:]
        var playbackOverrides: [PrayerType: AudioPlaybackDuration] = [:]
        if try r.readBit() {
            let mask = try r.readBits(6)
            for (i, p) in dailyPrayers.enumerated() where (mask & (1 << i)) != 0 {
                if try r.readBit() {
                    soundOverrides[p] = try readSound(from: r)
                }
                if try r.readBit() {
                    playbackOverrides[p] = try decodeAudioPlayback(from: r)
                }
            }
        }
        return SoundsSharePayload(
            notificationSound: notifSound,
            playbackDuration: playback,
            alarmSound: alarmSound,
            alarmPlaybackDuration: alarmPlayback,
            perPrayerSoundOverrides: soundOverrides,
            perPrayerPlaybackOverrides: playbackOverrides
        )
    }

    private static func encodeNotifications(_ settings: AppSettings, into w: BitWriter) {
        w.writeBit(settings.highReliabilityAthan)
        var diffMask = 0
        for (i, p) in dailyPrayers.enumerated() {
            let cfg = settings.notificationConfig(for: p)
            let entry = PrayerNotificationShareEntry(
                athanAlertEnabled: cfg.athanAlertEnabled,
                athanSoundEnabled: cfg.athanSoundEnabled,
                reminderEnabled: cfg.reminderEnabled,
                reminderMinutesBefore: min(max(1, cfg.reminderMinutesBefore), 120),
                repeatMinutes: min(max(0, cfg.repeatMinutes), maxRepeatMinutes)
            )
            if entry != PrayerNotificationShareEntry.defaultFor(p) {
                diffMask |= (1 << i)
            }
        }
        w.writeBits(diffMask, count: 6)
        for (i, p) in dailyPrayers.enumerated() where (diffMask & (1 << i)) != 0 {
            let cfg = settings.notificationConfig(for: p)
            w.writeBit(cfg.athanAlertEnabled)
            w.writeBit(cfg.athanSoundEnabled)
            w.writeBit(cfg.reminderEnabled)
            if cfg.reminderEnabled {
                let mins = min(max(1, cfg.reminderMinutesBefore), 120)
                if let presetIdx = reminderPresets.firstIndex(of: mins) {
                    w.writeBit(true)
                    w.writeBits(presetIdx, count: 2)
                } else {
                    w.writeBit(false)
                    w.writeBits(mins, count: 7)
                }
            }
            let rep = min(max(0, cfg.repeatMinutes), maxRepeatMinutes)
            w.writeBit(rep > 0)
            if rep > 0 {
                w.writeBits(rep, count: 11)
            }
        }
    }

    private static func decodeNotifications(from r: BitReader) throws -> NotificationsSharePayload {
        let highRel = try r.readBit()
        let diffMask = try r.readBits(6)
        var perPrayer: [PrayerType: PrayerNotificationShareEntry] = [:]
        for (i, p) in dailyPrayers.enumerated() {
            let def = PrayerNotificationShareEntry.defaultFor(p)
            if (diffMask & (1 << i)) == 0 {
                perPrayer[p] = def
                continue
            }
            let alert = try r.readBit()
            let sound = try r.readBit()
            let rem = try r.readBit()
            let remMins: Int
            if rem {
                if try r.readBit() {
                    remMins = reminderPresets[try r.readBits(2)]
                } else {
                    let v = try r.readBits(7)
                    guard (1...120).contains(v) else { throw ShareCodeError.corrupted }
                    remMins = v
                }
            } else {
                remMins = def.reminderMinutesBefore
            }
            let repMins: Int
            if try r.readBit() {
                let v = try r.readBits(11)
                guard (1...maxRepeatMinutes).contains(v) else { throw ShareCodeError.corrupted }
                repMins = v
            } else {
                repMins = 0
            }
            perPrayer[p] = PrayerNotificationShareEntry(
                athanAlertEnabled: alert,
                athanSoundEnabled: sound,
                reminderEnabled: rem,
                reminderMinutesBefore: remMins,
                repeatMinutes: repMins
            )
        }
        return NotificationsSharePayload(highReliabilityAthan: highRel, perPrayer: perPrayer)
    }

    private static func encodeAlarms(
        settings: AppSettings,
        alarmRules: [PrayerAlarmRule],
        alarmDefaults: AlarmDefaults,
        includeSounds: Bool,
        into w: BitWriter
    ) {
        w.writeBit(settings.alarmsMasterEnabled)
        w.writeBits(canonicalIshaEnd.firstIndex(of: settings.ishaWindowEndMode) ?? 0, count: 1)

        let defaultDefaults = AlarmDefaults()
        let customDefaults = alarmDefaults != defaultDefaults
        w.writeBit(customDefaults)
        if customDefaults {
            w.writeBits(alarmDefaults.weekdayMask & 0x7F, count: 7)
            w.writeBit(alarmDefaults.repeatMinutes > 0)
            if alarmDefaults.repeatMinutes > 0 {
                w.writeBits(min(alarmDefaults.repeatMinutes, maxRepeatMinutes), count: 11)
            }
        }

        w.writeBit(settings.snoozeOptions.superEnabled)
        w.writeBit(settings.snoozeOptions.finalEnabled)
        if settings.snoozeOptions.finalEnabled {
            let mins = min(max(1, settings.snoozeOptions.minutesBeforeEnd), 60)
            w.writeBits(mins, count: 6)
        }

        let bgIdx = canonicalAlarmBg.firstIndex(of: settings.alarmBackground) ?? 0
        w.writeBits(bgIdx, count: 2)
        if settings.alarmBackground == .sky {
            let skyIdx = NightSky.fromAssetName(settings.alarmSky).flatMap { allSkies.firstIndex(of: $0) }
            w.writeBit(skyIdx != nil)
            if let skyIdx {
                w.writeBits(skyIdx, count: 6)
            }
        }

        let boundedRules = Array(alarmRules.prefix(maxAlarmRules))
        w.writeVarUint(boundedRules.count)
        for rule in boundedRules {
            w.writeBits(canonicalPrayers.firstIndex(of: rule.prayer) ?? 0, count: 3)
            w.writeBit(rule.enabled)
            let modeIdx = canonicalTimingModes.firstIndex(of: rule.timingMode) ?? 0
            w.writeBits(modeIdx, count: 2)
            switch rule.timingMode {
            case .minutesBeforeEnd:
                let v = min(max(1, rule.value), 360)
                if v <= 63 {
                    w.writeBit(true)
                    w.writeBits(v, count: 6)
                } else {
                    w.writeBit(false)
                    w.writeBits(v, count: 9)
                }
            case .percentElapsed:
                let v = min(max(1, rule.value), 99)
                w.writeBits(v, count: 7)
            case .offsetFromStart:
                let v = min(max(-180, rule.value), 180)
                if v >= 0 && v <= 63 {
                    w.writeBit(true)
                    w.writeBits(v, count: 6)
                } else {
                    w.writeBit(false)
                    w.writeBits(v + 180, count: 9)
                }
            }

            let ruleSound: MeeqatSound? = includeSounds ? rule.sound : nil
            let rulePlayback: AlarmPlaybackDuration? = includeSounds ? rule.playbackDuration : nil
            let trimmedLabel = rule.label
            let clampedSnooze = min(max(1, rule.snoozeMinutes), 60)
            let clampedRepeat = min(max(0, rule.repeatMinutes), maxRepeatMinutes)
            let isSimple = rule.weekdayMask == alarmDefaults.weekdayMask
                && clampedRepeat == alarmDefaults.repeatMinutes
                && rule.vibrate == true
                && rule.crescendo == true
                && clampedSnooze == 5
                && trimmedLabel.isEmpty
                && ruleSound == nil
                && rulePlayback == nil
            w.writeBit(isSimple)
            if !isSimple {
                let customDays = rule.weekdayMask != alarmDefaults.weekdayMask
                w.writeBit(customDays)
                if customDays {
                    w.writeBits(rule.weekdayMask & 0x7F, count: 7)
                }
                w.writeBit(rule.vibrate)
                w.writeBit(rule.crescendo)
                let customSnooze = clampedSnooze != 5
                w.writeBit(customSnooze)
                if customSnooze {
                    w.writeBits(clampedSnooze, count: 6)
                }
                let customRepeat = clampedRepeat != alarmDefaults.repeatMinutes
                w.writeBit(customRepeat)
                if customRepeat {
                    w.writeBits(clampedRepeat, count: 11)
                }
                w.writeBit(ruleSound != nil)
                if let ruleSound {
                    w.writeBits(soundId(ruleSound), count: 4)
                }
                w.writeBit(rulePlayback != nil)
                if let rulePlayback {
                    encodeAlarmPlayback(rulePlayback, into: w)
                }
                w.writeBit(!trimmedLabel.isEmpty)
                if !trimmedLabel.isEmpty {
                    w.writeString(trimmedLabel, maxBytes: maxStringBytes)
                }
            }
        }
    }

    private static func decodeAlarms(from r: BitReader) throws -> AlarmsSharePayload {
        let master = try r.readBit()
        let ishaEnd = canonicalIshaEnd[try r.readBits(1)]

        let alarmDefaults: AlarmDefaults
        if try r.readBit() {
            let days = try r.readBits(7)
            let rep = (try r.readBit()) ? try r.readBits(11) : 0
            guard days >= 1, rep <= maxRepeatMinutes else { throw ShareCodeError.corrupted }
            alarmDefaults = AlarmDefaults(weekdayMask: days, repeatMinutes: rep)
        } else {
            alarmDefaults = AlarmDefaults()
        }

        let superSnooze = try r.readBit()
        let finalSnooze = try r.readBit()
        let finalMins: Int
        if finalSnooze {
            let v = try r.readBits(6)
            guard (1...60).contains(v) else { throw ShareCodeError.corrupted }
            finalMins = v
        } else {
            finalMins = 15
        }
        let snoozeOptions = SnoozeOptions(
            superEnabled: superSnooze,
            finalEnabled: finalSnooze,
            minutesBeforeEnd: finalMins
        )

        let bgIdx = try r.readBits(2)
        let bg = canonicalAlarmBg[bgIdx]
        var alarmSky: NightSky? = nil
        if bg == .sky, try r.readBit() {
            let skyIdx = try r.readBits(6)
            if skyIdx < allSkies.count {
                alarmSky = allSkies[skyIdx]
            }
        }

        let count = try r.readVarUint()
        guard count <= maxAlarmRules else { throw ShareCodeError.corrupted }

        var rules: [PrayerAlarmRule] = []
        rules.reserveCapacity(count)
        for i in 0..<count {
            let prayerIdx = try r.readBits(3)
            guard prayerIdx < canonicalPrayers.count else { throw ShareCodeError.corrupted }
            let prayer = canonicalPrayers[prayerIdx]
            let enabled = try r.readBit()
            let modeIdx = try r.readBits(2)
            guard modeIdx < canonicalTimingModes.count else { throw ShareCodeError.corrupted }
            let mode = canonicalTimingModes[modeIdx]

            let value: Int
            switch mode {
            case .minutesBeforeEnd:
                let raw = (try r.readBit()) ? try r.readBits(6) : try r.readBits(9)
                guard (1...360).contains(raw) else { throw ShareCodeError.corrupted }
                value = raw
            case .percentElapsed:
                let raw = try r.readBits(7)
                guard (1...99).contains(raw) else { throw ShareCodeError.corrupted }
                value = raw
            case .offsetFromStart:
                if try r.readBit() {
                    value = try r.readBits(6)
                } else {
                    let raw = try r.readBits(9)
                    guard raw <= 360 else { throw ShareCodeError.corrupted }
                    value = raw - 180
                }
            }

            let isSimple = try r.readBit()
            if isSimple {
                rules.append(PrayerAlarmRule(
                    id: Int64(i + 1),
                    prayer: prayer,
                    enabled: enabled,
                    timingMode: mode,
                    value: value,
                    weekdayMask: alarmDefaults.weekdayMask,
                    sound: nil,
                    playbackDuration: nil,
                    vibrate: true,
                    crescendo: true,
                    snoozeMinutes: 5,
                    label: "",
                    repeatMinutes: alarmDefaults.repeatMinutes
                ))
            } else {
                let days = (try r.readBit()) ? try r.readBits(7) : alarmDefaults.weekdayMask
                let vibrate = try r.readBit()
                let crescendo = try r.readBit()
                let snoozeMins: Int
                if try r.readBit() {
                    let v = try r.readBits(6)
                    guard (1...60).contains(v) else { throw ShareCodeError.corrupted }
                    snoozeMins = v
                } else {
                    snoozeMins = 5
                }
                let repMins: Int
                if try r.readBit() {
                    let v = try r.readBits(11)
                    guard v <= maxRepeatMinutes else { throw ShareCodeError.corrupted }
                    repMins = v
                } else {
                    repMins = alarmDefaults.repeatMinutes
                }
                let sound: MeeqatSound? = (try r.readBit()) ? try readSound(from: r) : nil
                let playback: AlarmPlaybackDuration? = (try r.readBit()) ? try decodeAlarmPlayback(from: r) : nil
                let label: String = (try r.readBit()) ? try r.readString(maxBytes: maxStringBytes) : ""

                rules.append(PrayerAlarmRule(
                    id: Int64(i + 1),
                    prayer: prayer,
                    enabled: enabled,
                    timingMode: mode,
                    value: value,
                    weekdayMask: days,
                    sound: sound,
                    playbackDuration: playback,
                    vibrate: vibrate,
                    crescendo: crescendo,
                    snoozeMinutes: snoozeMins,
                    label: label,
                    repeatMinutes: repMins
                ))
            }
        }

        return AlarmsSharePayload(
            alarmsMasterEnabled: master,
            ishaWindowEndMode: ishaEnd,
            alarmDefaults: alarmDefaults,
            snoozeOptions: snoozeOptions,
            alarmBackground: bg,
            alarmSky: alarmSky,
            rules: rules
        )
    }

    private static func encodeThemes(_ settings: AppSettings, into w: BitWriter) {
        w.writeBits(canonicalThemes.firstIndex(of: settings.todayTheme) ?? 0, count: 1)
        w.writeBit(settings.showSevenTimes)
        w.writeBit(settings.dynamicSkyTheme)
    }

    private static func decodeThemes(from r: BitReader) throws -> ThemesSharePayload {
        let theme = canonicalThemes[try r.readBits(1)]
        let showSeven = try r.readBit()
        let dynamicSky = try r.readBit()
        return ThemesSharePayload(todayTheme: theme, showSevenTimes: showSeven, dynamicSkyTheme: dynamicSky)
    }

    private static func encodeWallpaper(_ style: WallpaperStyle, into w: BitWriter) {
        w.writeBits(canonicalWallBg.firstIndex(of: style.background) ?? 0, count: 3)
        let xQ = Int(floor(Double(min(max(0, style.x), 1)) * 1000.0 + 0.5))
        let yQ = Int(floor(Double(min(max(0, style.y), 1)) * 1000.0 + 0.5))
        let insetQ = Int(floor(Double(min(max(0, style.inset), 1)) * 255.0 + 0.5))
        let sizeClamped = min(max(14, style.size), 30)

        let isDefaultLayout = xQ == 30 && yQ == 340 && insetQ == 13 && sizeClamped == 19 && !style.serif && !style.gold
        w.writeBit(isDefaultLayout)
        if !isDefaultLayout {
            w.writeBits(xQ, count: 10)
            w.writeBits(yQ, count: 10)
            let isDefaultInset = insetQ == 13
            w.writeBit(isDefaultInset)
            if !isDefaultInset {
                w.writeBits(insetQ, count: 8)
            }
            w.writeBits(sizeClamped - 14, count: 5)
            w.writeBit(style.serif)
            w.writeBit(style.gold)
        }
        if style.background == .photo {
            w.writeBit(style.fitPhoto)
            w.writeBits(min(max(0, style.crop), 100), count: 7)
        } else if style.background == .skies {
            let unique = style.skies.compactMap { allSkies.firstIndex(of: $0) }
            let bounded = Array(unique.prefix(60))
            w.writeBits(bounded.count, count: 6)
            for idx in bounded {
                w.writeBits(idx, count: 6)
            }
        }
    }

    private static func decodeWallpaper(from r: BitReader) throws -> WallpaperSharePayload {
        let bgIdx = try r.readBits(3)
        guard bgIdx < canonicalWallBg.count else { throw ShareCodeError.corrupted }
        let bg = canonicalWallBg[bgIdx]

        let defaults = WallpaperStyle()
        let x: Float
        let y: Float
        let inset: Float
        let size: Int
        let serif: Bool
        let gold: Bool
        if try r.readBit() {
            x = defaults.x
            y = defaults.y
            inset = defaults.inset
            size = defaults.size
            serif = defaults.serif
            gold = defaults.gold
        } else {
            let xQ = try r.readBits(10)
            let yQ = try r.readBits(10)
            guard xQ <= 1000, yQ <= 1000 else { throw ShareCodeError.corrupted }
            x = Float(xQ) / 1000.0
            y = Float(yQ) / 1000.0
            inset = (try r.readBit()) ? defaults.inset : Float(try r.readBits(8)) / 255.0
            let sizeOff = try r.readBits(5)
            guard sizeOff <= 16 else { throw ShareCodeError.corrupted }
            size = 14 + sizeOff
            serif = try r.readBit()
            gold = try r.readBit()
        }

        var fitPhoto = defaults.fitPhoto
        var crop = defaults.crop
        var skies: [NightSky] = []
        if bg == .photo {
            fitPhoto = try r.readBit()
            let c = try r.readBits(7)
            guard c <= 100 else { throw ShareCodeError.corrupted }
            crop = c
        } else if bg == .skies {
            let count = try r.readBits(6)
            guard count <= 60 else { throw ShareCodeError.corrupted }
            var seen: Set<NightSky> = []
            for _ in 0..<count {
                let skyIdx = try r.readBits(6)
                if skyIdx < allSkies.count {
                    let sky = allSkies[skyIdx]
                    if seen.insert(sky).inserted {
                        skies.append(sky)
                    }
                }
            }
        }

        return WallpaperSharePayload(style: WallpaperStyle(
            background: bg,
            x: x,
            y: y,
            crop: crop,
            size: size,
            serif: serif,
            gold: gold,
            photoRevision: 0,
            inset: inset,
            fitPhoto: fitPhoto,
            skies: skies,
            firstSlot: 0
        ))
    }

    private static func encodePersonalization(_ settings: AppSettings, into w: BitWriter) {
        let langIdx = canonicalLanguages.firstIndex(where: { $0 == settings.appLanguageCode }) ?? 0
        w.writeBits(langIdx, count: 4)

        var nameMask = 0
        for (i, p) in dailyPrayers.enumerated() {
            if settings.customNameOrNull(p) != nil { nameMask |= (1 << i) }
        }
        w.writeBit(nameMask != 0)
        if nameMask != 0 {
            w.writeBits(nameMask, count: 6)
            for (i, p) in dailyPrayers.enumerated() where (nameMask & (1 << i)) != 0 {
                w.writeString(settings.customNameOrNull(p) ?? "", maxBytes: maxStringBytes)
            }
        }
    }

    private static func decodePersonalization(from r: BitReader) throws -> PersonalizationSharePayload {
        let langIdx = try r.readBits(4)
        let lang: String? = langIdx < canonicalLanguages.count ? canonicalLanguages[langIdx] : nil
        var names: [PrayerType: String] = [:]
        if try r.readBit() {
            let mask = try r.readBits(6)
            for (i, p) in dailyPrayers.enumerated() where (mask & (1 << i)) != 0 {
                let text = try r.readString(maxBytes: maxStringBytes).trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty { names[p] = text }
            }
        }
        return PersonalizationSharePayload(appLanguageCode: lang, customNames: names)
    }

    private static func encodeAppPreferences(_ settings: AppSettings, into w: BitWriter) {
        w.writeBits(canonicalUpdateIntervals.firstIndex(of: settings.updateCheckInterval) ?? 2, count: 2)
        w.writeBit(settings.updateWifiOnly)
    }

    private static func decodeAppPreferences(from r: BitReader) throws -> AppPreferencesSharePayload {
        let idx = try r.readBits(2)
        guard idx < canonicalUpdateIntervals.count else { throw ShareCodeError.corrupted }
        let wifiOnly = try r.readBit()
        return AppPreferencesSharePayload(
            updateCheckInterval: canonicalUpdateIntervals[idx],
            updateWifiOnly: wifiOnly
        )
    }

    // MARK: - Audio & Clip Helpers

    private static func soundId(_ sound: MeeqatSound) -> Int {
        canonicalSounds.firstIndex(of: sound) ?? 0
    }

    private static func readSound(from r: BitReader) throws -> MeeqatSound {
        let idx = try r.readBits(4)
        guard idx < canonicalSounds.count else { throw ShareCodeError.corrupted }
        return canonicalSounds[idx]
    }

    private static func encodeClipRange(_ range: ClipRange, into w: BitWriter) {
        let length = range.lengthMs
        let isDecisec = (range.startMs % 100 == 0) && (length % 100 == 0)
        w.writeBit(isDecisec)
        if isDecisec {
            w.writeVarUint(Int(range.startMs / 100))
            w.writeVarUint(Int(length / 100))
        } else {
            w.writeVarUint(Int(range.startMs))
            w.writeVarUint(Int(length))
        }
    }

    private static func decodeClipRange(from r: BitReader) throws -> ClipRange {
        let isDecisec = try r.readBit()
        let rawStart = Int64(try r.readVarUint())
        let rawLen = Int64(try r.readVarUint())
        let startMs = isDecisec ? rawStart * 100 : rawStart
        let lenMs = isDecisec ? rawLen * 100 : rawLen
        let endMs = startMs + lenMs
        guard startMs >= 0, lenMs > 0, endMs <= Int64(Int32.max) else {
            throw ShareCodeError.corrupted
        }
        return ClipRange(startMs: startMs, endMs: endMs)
    }

    private static func encodeAudioPlayback(_ dur: AudioPlaybackDuration, into w: BitWriter) {
        switch dur {
        case .full:
            w.writeBits(0, count: 2)
        case .thirtySeconds:
            w.writeBits(1, count: 2)
        case .short10s:
            w.writeBits(2, count: 2)
        case .custom(let sound, let range):
            w.writeBits(3, count: 2)
            w.writeBits(soundId(sound), count: 4)
            encodeClipRange(range, into: w)
        }
    }

    private static func decodeAudioPlayback(from r: BitReader) throws -> AudioPlaybackDuration {
        let kind = try r.readBits(2)
        switch kind {
        case 0: return .full
        case 1: return .thirtySeconds
        case 2: return .short10s
        case 3:
            let sound = try readSound(from: r)
            let range = try decodeClipRange(from: r)
            if sound == .systemDefault { return .full }
            return .custom(sound: sound, range: range)
        default:
            throw ShareCodeError.corrupted
        }
    }

    private static func encodeAlarmSeconds(_ seconds: Int, into w: BitWriter) {
        let clamped = min(max(AlarmPlaybackDuration.secondsRange.lowerBound, seconds), AlarmPlaybackDuration.secondsRange.upperBound)
        if clamped % 15 == 0 {
            w.writeBit(true)
            w.writeBits(clamped / 15, count: 6)
        } else {
            w.writeBit(false)
            w.writeBits(clamped, count: 10)
        }
    }

    private static func decodeAlarmSeconds(from r: BitReader) throws -> Int {
        let seconds: Int
        if try r.readBit() {
            seconds = (try r.readBits(6)) * 15
        } else {
            seconds = try r.readBits(10)
        }
        guard AlarmPlaybackDuration.secondsRange.contains(seconds) else {
            throw ShareCodeError.corrupted
        }
        return seconds
    }

    private static func encodeAlarmPlayback(_ dur: AlarmPlaybackDuration, into w: BitWriter) {
        switch dur {
        case .timed(let seconds):
            w.writeBits(0, count: 2)
            encodeAlarmSeconds(seconds, into: w)
        case .full:
            w.writeBits(1, count: 2)
        case .custom(let sound, let range, let loopSec):
            w.writeBits(2, count: 2)
            w.writeBits(soundId(sound), count: 4)
            encodeClipRange(range, into: w)
            w.writeBit(loopSec != nil)
            if let loopSec {
                encodeAlarmSeconds(loopSec, into: w)
            }
        }
    }

    private static func decodeAlarmPlayback(from r: BitReader) throws -> AlarmPlaybackDuration {
        let kind = try r.readBits(2)
        switch kind {
        case 0:
            return .timed(seconds: try decodeAlarmSeconds(from: r))
        case 1:
            return .full
        case 2:
            let sound = try readSound(from: r)
            let range = try decodeClipRange(from: r)
            let loopSec: Int? = (try r.readBit()) ? try decodeAlarmSeconds(from: r) : nil
            if sound == .systemDefault { return .defaultDuration }
            return .custom(sound: sound, range: range, loopToSeconds: loopSec)
        default:
            throw ShareCodeError.corrupted
        }
    }

    // MARK: - Compression (Raw RFC 1951 DEFLATE via Apple Compression)

    private static func rawDeflateCompress(_ input: [UInt8]) -> [UInt8]? {
        guard !input.isEmpty else { return nil }
        let dstCapacity = max(64, input.count + 64)
        var dst = [UInt8](repeating: 0, count: dstCapacity)
        let written = input.withUnsafeBufferPointer { srcPtr in
            dst.withUnsafeMutableBufferPointer { dstPtr in
                compression_encode_buffer(
                    dstPtr.baseAddress!, dstCapacity,
                    srcPtr.baseAddress!, input.count,
                    nil,
                    COMPRESSION_ZLIB
                )
            }
        }
        guard written > 0 else { return nil }
        return Array(dst.prefix(written))
    }

    private static func rawDeflateDecompress(_ input: [UInt8]) -> [UInt8]? {
        guard !input.isEmpty else { return nil }
        let dstCapacity = maxDecompressedBytes + 1
        var dst = [UInt8](repeating: 0, count: dstCapacity)
        let written = input.withUnsafeBufferPointer { srcPtr in
            dst.withUnsafeMutableBufferPointer { dstPtr in
                compression_decode_buffer(
                    dstPtr.baseAddress!, dstCapacity,
                    srcPtr.baseAddress!, input.count,
                    nil,
                    COMPRESSION_ZLIB
                )
            }
        }
        guard written > 0, written <= maxDecompressedBytes else { return nil }
        return Array(dst.prefix(written))
    }

    // MARK: - CRC-16/CCITT-FALSE, Base64URL, VarUint

    internal static func crc16CCITT(_ bytes: [UInt8]) -> UInt16 {
        var crc: UInt16 = 0xFFFF
        for b in bytes {
            crc ^= UInt16(b) << 8
            for _ in 0..<8 {
                if (crc & 0x8000) != 0 {
                    crc = (crc << 1) ^ 0x1021
                } else {
                    crc <<= 1
                }
            }
        }
        return crc
    }

    private static func base64UrlEncode(_ bytes: [UInt8]) -> String {
        Data(bytes)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func base64UrlDecode(_ string: String) -> [UInt8]? {
        // Strict Base64URL alphabet check (A-Z, a-z, 0-9, -, _, optional =)
        for scalar in string.unicodeScalars {
            let v = scalar.value
            let ok = (v >= 65 && v <= 90) || (v >= 97 && v <= 122) || (v >= 48 && v <= 57)
                || v == 45 || v == 95 || v == 61
            if !ok { return nil }
        }
        var std = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let rem = std.count % 4
        if rem == 1 { return nil }
        if rem > 0 { std.append(String(repeating: "=", count: 4 - rem)) }
        guard let data = Data(base64Encoded: std) else { return nil }
        return Array(data)
    }

    private static func appendVarUint(_ value: Int, to bytes: inout [UInt8]) {
        var v = max(0, value)
        repeat {
            var b = UInt8(v & 0x7F)
            v >>= 7
            if v != 0 { b |= 0x80 }
            bytes.append(b)
        } while v != 0
    }

    private static func readVarUint(from bytes: [UInt8], offset: inout Int) throws -> Int {
        var result = 0
        var shift = 0
        for _ in 0..<5 {
            guard offset < bytes.count else { throw ShareCodeError.corrupted }
            let b = bytes[offset]
            offset += 1
            result |= Int(b & 0x7F) << shift
            if (b & 0x80) == 0 { return result }
            shift += 7
        }
        throw ShareCodeError.corrupted
    }
}

// MARK: - MSB-First BitWriter / BitReader

private final class BitWriter {
    private var bytes: [UInt8] = []
    private var currentByte: UInt8 = 0
    private var bitCount: Int = 0

    func writeBit(_ value: Bool) {
        currentByte = (currentByte << 1) | (value ? 1 : 0)
        bitCount += 1
        if bitCount == 8 {
            bytes.append(currentByte)
            currentByte = 0
            bitCount = 0
        }
    }

    func writeBits(_ value: Int, count: Int) {
        precondition(count >= 0 && count <= 31)
        for i in stride(from: count - 1, through: 0, by: -1) {
            writeBit(((value >> i) & 1) != 0)
        }
    }

    func writeVarUint(_ value: Int) {
        var v = max(0, value)
        repeat {
            var b = v & 0x7F
            v >>= 7
            if v != 0 { b |= 0x80 }
            writeBits(b, count: 8)
        } while v != 0
    }

    func writeString(_ text: String, maxBytes: Int) {
        var utf8 = Array(text.utf8)
        if utf8.count > maxBytes {
            // Trim cleanly at UTF-8 scalar boundary
            var truncated = ""
            var count = 0
            for ch in text {
                let len = ch.utf8.count
                if count + len > maxBytes { break }
                truncated.append(ch)
                count += len
            }
            utf8 = Array(truncated.utf8)
        }
        writeVarUint(utf8.count)
        for b in utf8 { writeBits(Int(b), count: 8) }
    }

    func finishBytes() -> [UInt8] {
        if bitCount > 0 {
            bytes.append(currentByte << (8 - bitCount))
            currentByte = 0
            bitCount = 0
        }
        return bytes
    }
}

private final class BitReader {
    private let bytes: [UInt8]
    private var bitPos: Int = 0

    init(bytes: [UInt8]) {
        self.bytes = bytes
    }

    var byteOffset: Int { bitPos / 8 }

    func readBit() throws -> Bool {
        let byteIdx = bitPos / 8
        guard byteIdx < bytes.count else { throw ShareCodeError.corrupted }
        let bitInByte = 7 - (bitPos % 8)
        bitPos += 1
        return ((bytes[byteIdx] >> bitInByte) & 1) != 0
    }

    func readBits(_ count: Int) throws -> Int {
        var value = 0
        for _ in 0..<count {
            value = (value << 1) | ((try readBit()) ? 1 : 0)
        }
        return value
    }

    func readVarUint() throws -> Int {
        var result = 0
        var shift = 0
        for _ in 0..<5 {
            let b = try readBits(8)
            result |= (b & 0x7F) << shift
            if (b & 0x80) == 0 { return result }
            shift += 7
        }
        throw ShareCodeError.corrupted
    }

    func readString(maxBytes: Int) throws -> String {
        let len = try readVarUint()
        guard len >= 0, len <= maxBytes else { throw ShareCodeError.corrupted }
        var buf: [UInt8] = []
        buf.reserveCapacity(len)
        for _ in 0..<len {
            buf.append(UInt8(try readBits(8)))
        }
        guard let str = String(bytes: buf, encoding: .utf8) else {
            throw ShareCodeError.corrupted
        }
        return str
    }

    func alignToByte() {
        let rem = bitPos % 8
        if rem != 0 {
            bitPos += (8 - rem)
        }
    }
}
