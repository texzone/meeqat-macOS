import Foundation

public enum TodayTheme: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case lakeside = "lakeside"
    case architecture = "architecture"

    public var id: String { rawValue }
    public var storageKey: String { rawValue }
    public var labelKey: String { "theme_\(rawValue)" }

    public func sceneFileName(for period: PrayerType) -> String {
        "\(rawValue)_\(period.rawValue).jpg"
    }

    public func isBrightSky(for prayer: PrayerType) -> Bool {
        prayer == .sunrise || prayer == .asr || (self == .architecture && prayer == .dhuhr)
    }

    public static func fromStorageKey(_ key: String?) -> TodayTheme {
        guard let key, let match = TodayTheme(rawValue: key) else { return .lakeside }
        return match
    }
}

public enum HijriCalendarMode: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case ummAlQura = "umm_al_qura"
    case islamicCivil = "islamic_civil"
    case islamicTabular = "islamic_tabular"

    public var id: String { rawValue }
    public var storageKey: String { rawValue }

    public var labelKey: String {
        switch self {
        case .ummAlQura: return "hijri_umm_al_qura"
        case .islamicCivil: return "hijri_civil"
        case .islamicTabular: return "hijri_tabular"
        }
    }

    public static func fromStorageKey(_ key: String?) -> HijriCalendarMode {
        guard let key, let match = HijriCalendarMode(rawValue: key) else { return .ummAlQura }
        return match
    }
}

public struct HijriConfig: Hashable, Codable, Sendable {
    public var mode: HijriCalendarMode
    public var dayOffset: Int

    public init(mode: HijriCalendarMode = .ummAlQura, dayOffset: Int = 0) {
        self.mode = mode
        self.dayOffset = dayOffset
    }

    public var clampedOffset: Int {
        min(max(-2, dayOffset), 2)
    }
}

public enum UpdateCheckInterval: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case off = "off"
    case every12h = "12h"
    case daily = "daily"

    public var id: String { rawValue }
    public var storageKey: String { rawValue }

    public var hours: Int? {
        switch self {
        case .off: return nil
        case .every12h: return 12
        case .daily: return 24
        }
    }

    public var labelKey: String {
        switch self {
        case .off: return "off_state"
        case .every12h: return "every_12h"
        case .daily: return "daily"
        }
    }

    public static func fromStorageKey(_ key: String?) -> UpdateCheckInterval {
        guard let key, let match = UpdateCheckInterval(rawValue: key) else { return .daily }
        return match
    }
}

public struct LocationConfig: Hashable, Codable, Sendable {
    public var name: String
    public var latitude: Double
    public var longitude: Double
    public var timeZoneId: String
    public var useCurrentLocation: Bool
    public var countryCode: String?

    public init(
        name: String = "Makkah, SA",
        latitude: Double = 21.4225,
        longitude: Double = 39.8262,
        timeZoneId: String = "Asia/Riyadh",
        useCurrentLocation: Bool = false,
        countryCode: String? = "SA"
    ) {
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneId = timeZoneId
        self.useCurrentLocation = useCurrentLocation
        self.countryCode = countryCode
    }

    public var isConfigured: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var timeZone: TimeZone {
        TimeZone(identifier: timeZoneId) ?? TimeZone.current
    }

    public func distanceMeters(to other: LocationConfig) -> Double {
        CalculationMethodOption.haversineMeters(
            lat1: latitude, lon1: longitude,
            lat2: other.latitude, lon2: other.longitude
        )
    }
}

public struct PerPrayerNotificationConfig: Hashable, Codable, Sendable {
    public var athanAlertEnabled: Bool
    public var athanSoundEnabled: Bool
    public var reminderEnabled: Bool
    public var reminderMinutesBefore: Int
    public var timeAdjustmentMinutes: Int
    public var repeatMinutes: Int
    public var soundOverride: MeeqatSound?
    public var playbackOverride: AudioPlaybackDuration?

    public init(
        athanAlertEnabled: Bool = true,
        athanSoundEnabled: Bool = true,
        reminderEnabled: Bool = true,
        reminderMinutesBefore: Int = 15,
        timeAdjustmentMinutes: Int = 0,
        repeatMinutes: Int = 0,
        soundOverride: MeeqatSound? = nil,
        playbackOverride: AudioPlaybackDuration? = nil
    ) {
        self.athanAlertEnabled = athanAlertEnabled
        self.athanSoundEnabled = athanSoundEnabled
        self.reminderEnabled = reminderEnabled
        self.reminderMinutesBefore = reminderMinutesBefore
        self.timeAdjustmentMinutes = timeAdjustmentMinutes
        self.repeatMinutes = repeatMinutes
        self.soundOverride = soundOverride
        self.playbackOverride = playbackOverride
    }

    public func effectivePlayback(settings: AppSettings) -> AudioPlaybackDuration {
        let sound = soundOverride ?? settings.notificationSound
        return settings.playbackFor(sound: sound, override: playbackOverride)
    }

    public static func defaultFor(_ prayer: PrayerType) -> PerPrayerNotificationConfig {
        PerPrayerNotificationConfig(
            athanAlertEnabled: prayer != .qiyam,
            athanSoundEnabled: prayer.isObligatory,
            reminderEnabled: prayer.isObligatory && prayer != .fajr
        )
    }
}

public struct MethodUpdateBanner: Hashable, Codable, Sendable {
    public var oldMethod: CalculationMethodOption
    public var newMethod: CalculationMethodOption
    public var countryCode: String

    public init(oldMethod: CalculationMethodOption, newMethod: CalculationMethodOption, countryCode: String) {
        self.oldMethod = oldMethod
        self.newMethod = newMethod
        self.countryCode = countryCode
    }
}

public enum DesktopWidgetStyle: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case smallNextPrayer = "small"
    case mediumDailySchedule = "medium"
    case stripCountdowns = "strip"

    public var id: String { rawValue }
}

public enum DesktopLayoutStyle: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case livingCanvas = "living_canvas"
    case editorialSplit = "editorial_split"
    case minimalSanctuary = "minimal_sanctuary"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .livingCanvas: return "Living Canvas"
        case .editorialSplit: return "Editorial Split"
        case .minimalSanctuary: return "Minimal Sanctuary"
        }
    }

    public var shortName: String {
        switch self {
        case .livingCanvas: return "Canvas"
        case .editorialSplit: return "Split"
        case .minimalSanctuary: return "Sanctuary"
        }
    }

    public var subtitle: String {
        switch self {
        case .livingCanvas: return "Full-bleed 4K artwork with frosted glass bar & horizontal dock"
        case .editorialSplit: return "Translucent sidebar, wide 4K cinema banner & live day inspector"
        case .minimalSanctuary: return "Borderless timepiece with unobstructed art, quiet rail & Zen mode"
        }
    }

    public var systemImage: String {
        switch self {
        case .livingCanvas: return "sparkles.rectangle.stack"
        case .editorialSplit: return "sidebar.left"
        case .minimalSanctuary: return "rectangle.split.2x1"
        }
    }
}

public struct AppSettings: Hashable, Codable, Sendable {
    public static let travelThresholdMeters = 80_000.0

    public var location: LocationConfig
    public var needsLocationSetup: Bool
    public var calculationMethod: CalculationMethodOption
    public var madhab: MadhabOption
    public var highLatitudeRule: HighLatitudeOption
    public var customNames: [PrayerType: String]
    public var notificationSound: MeeqatSound
    public var alarmSound: MeeqatSound
    public var customAudioDisplayName: String?
    public var customAudioFilePath: String?
    public var playbackDuration: AudioPlaybackDuration
    public var alarmPlaybackDuration: AlarmPlaybackDuration
    public var highReliabilityAthan: Bool
    public var prayerNotifications: [PrayerType: PerPrayerNotificationConfig]
    public var dynamicSkyTheme: Bool
    public var todayTheme: TodayTheme
    public var showSevenTimes: Bool
    public var hijri: HijriConfig
    public var alarmsMasterEnabled: Bool
    public var alarmDeliveryMode: AlarmDeliveryMode
    public var alertProgressDisplay: AlertProgressDisplay
    public var beforePrayerEnds: BeforePrayerEndsConfig
    public var alarmBackground: AlarmBackground
    public var alarmSky: String?
    public var alarmPhotoPath: String?
    public var snoozeOptions: SnoozeOptions
    public var skippedAlarmDates: [Int64: CalendarDate]
    public var travelerMode: Bool
    public var homeBase: LocationConfig?
    public var travelPromptSeen: Bool
    public var ishaWindowEndMode: IshaWindowEndMode
    public var handledAutoMethodCountry: String?
    public var pendingMethodBanner: MethodUpdateBanner?
    public var updateCheckInterval: UpdateCheckInterval
    public var updateWifiOnly: Bool
    public var availableUpdateTag: String?
    public var appLanguageCode: String?
    // macOS-native conveniences
    public var showMenuBarCountdown: Bool
    public var launchAtLogin: Bool
    public var liveDesktopWallpaperEnabled: Bool
    public var floatingWidgetStyle: DesktopWidgetStyle?
    public var desktopLayoutStyle: DesktopLayoutStyle

    public init(
        location: LocationConfig = LocationConfig(),
        needsLocationSetup: Bool = false,
        calculationMethod: CalculationMethodOption = .ummAlQura,
        madhab: MadhabOption = .shafi,
        highLatitudeRule: HighLatitudeOption = .middleOfTheNight,
        customNames: [PrayerType: String] = [:],
        notificationSound: MeeqatSound = .athanClassic,
        alarmSound: MeeqatSound = .fajrHorizon,
        customAudioDisplayName: String? = nil,
        customAudioFilePath: String? = nil,
        playbackDuration: AudioPlaybackDuration = .full,
        alarmPlaybackDuration: AlarmPlaybackDuration = .defaultDuration,
        highReliabilityAthan: Bool = false,
        prayerNotifications: [PrayerType: PerPrayerNotificationConfig]? = nil,
        dynamicSkyTheme: Bool = true,
        todayTheme: TodayTheme = .lakeside,
        showSevenTimes: Bool? = nil,
        hijri: HijriConfig = HijriConfig(),
        alarmsMasterEnabled: Bool = true,
        alarmDeliveryMode: AlarmDeliveryMode = .fullScreenAlarm,
        alertProgressDisplay: AlertProgressDisplay = .both,
        beforePrayerEnds: BeforePrayerEndsConfig = BeforePrayerEndsConfig(),
        alarmBackground: AlarmBackground = .prayer,
        alarmSky: String? = nil,
        alarmPhotoPath: String? = nil,
        snoozeOptions: SnoozeOptions = SnoozeOptions(),
        skippedAlarmDates: [Int64: CalendarDate] = [:],
        travelerMode: Bool = false,
        homeBase: LocationConfig? = nil,
        travelPromptSeen: Bool = false,
        ishaWindowEndMode: IshaWindowEndMode = .nextFajr,
        handledAutoMethodCountry: String? = "SA",
        pendingMethodBanner: MethodUpdateBanner? = nil,
        updateCheckInterval: UpdateCheckInterval = .daily,
        updateWifiOnly: Bool = true,
        availableUpdateTag: String? = nil,
        appLanguageCode: String? = nil,
        showMenuBarCountdown: Bool = true,
        launchAtLogin: Bool = false,
        liveDesktopWallpaperEnabled: Bool = false,
        floatingWidgetStyle: DesktopWidgetStyle? = nil,
        desktopLayoutStyle: DesktopLayoutStyle = .livingCanvas
    ) {
        self.location = location
        self.needsLocationSetup = needsLocationSetup
        self.calculationMethod = calculationMethod
        self.madhab = madhab
        self.highLatitudeRule = highLatitudeRule
        self.customNames = customNames
        self.notificationSound = notificationSound
        self.alarmSound = alarmSound
        self.customAudioDisplayName = customAudioDisplayName
        self.customAudioFilePath = customAudioFilePath
        self.playbackDuration = playbackDuration
        self.alarmPlaybackDuration = alarmPlaybackDuration
        self.highReliabilityAthan = highReliabilityAthan
        self.prayerNotifications = prayerNotifications ?? Dictionary(
            uniqueKeysWithValues: PrayerType.allCases.map { ($0, PerPrayerNotificationConfig.defaultFor($0)) }
        )
        self.dynamicSkyTheme = dynamicSkyTheme
        self.todayTheme = todayTheme
        self.showSevenTimes = showSevenTimes ?? (todayTheme == .lakeside)
        self.hijri = hijri
        self.alarmsMasterEnabled = alarmsMasterEnabled
        self.alarmDeliveryMode = alarmDeliveryMode
        self.alertProgressDisplay = alertProgressDisplay
        self.beforePrayerEnds = beforePrayerEnds
        self.alarmBackground = alarmBackground
        self.alarmSky = alarmSky
        self.alarmPhotoPath = alarmPhotoPath
        self.snoozeOptions = snoozeOptions
        self.skippedAlarmDates = skippedAlarmDates
        self.travelerMode = travelerMode
        self.homeBase = homeBase
        self.travelPromptSeen = travelPromptSeen
        self.ishaWindowEndMode = ishaWindowEndMode
        self.handledAutoMethodCountry = handledAutoMethodCountry
        self.pendingMethodBanner = pendingMethodBanner
        self.updateCheckInterval = updateCheckInterval
        self.updateWifiOnly = updateWifiOnly
        self.availableUpdateTag = availableUpdateTag
        self.appLanguageCode = appLanguageCode
        self.showMenuBarCountdown = showMenuBarCountdown
        self.launchAtLogin = launchAtLogin
        self.liveDesktopWallpaperEnabled = liveDesktopWallpaperEnabled
        self.floatingWidgetStyle = floatingWidgetStyle
        self.desktopLayoutStyle = desktopLayoutStyle
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let def = AppSettings()
        self.location = try c.decodeIfPresent(LocationConfig.self, forKey: .location) ?? def.location
        self.needsLocationSetup = try c.decodeIfPresent(Bool.self, forKey: .needsLocationSetup) ?? def.needsLocationSetup
        self.calculationMethod = try c.decodeIfPresent(CalculationMethodOption.self, forKey: .calculationMethod) ?? def.calculationMethod
        self.madhab = try c.decodeIfPresent(MadhabOption.self, forKey: .madhab) ?? def.madhab
        self.highLatitudeRule = try c.decodeIfPresent(HighLatitudeOption.self, forKey: .highLatitudeRule) ?? def.highLatitudeRule
        self.customNames = try c.decodeIfPresent([PrayerType: String].self, forKey: .customNames) ?? def.customNames
        self.notificationSound = try c.decodeIfPresent(MeeqatSound.self, forKey: .notificationSound) ?? def.notificationSound
        self.alarmSound = try c.decodeIfPresent(MeeqatSound.self, forKey: .alarmSound) ?? def.alarmSound
        self.customAudioDisplayName = try c.decodeIfPresent(String.self, forKey: .customAudioDisplayName)
        self.customAudioFilePath = try c.decodeIfPresent(String.self, forKey: .customAudioFilePath)
        self.playbackDuration = try c.decodeIfPresent(AudioPlaybackDuration.self, forKey: .playbackDuration) ?? def.playbackDuration
        self.alarmPlaybackDuration = try c.decodeIfPresent(AlarmPlaybackDuration.self, forKey: .alarmPlaybackDuration) ?? def.alarmPlaybackDuration
        self.highReliabilityAthan = try c.decodeIfPresent(Bool.self, forKey: .highReliabilityAthan) ?? def.highReliabilityAthan
        self.prayerNotifications = try c.decodeIfPresent([PrayerType: PerPrayerNotificationConfig].self, forKey: .prayerNotifications) ?? def.prayerNotifications
        self.dynamicSkyTheme = try c.decodeIfPresent(Bool.self, forKey: .dynamicSkyTheme) ?? def.dynamicSkyTheme
        let theme = try c.decodeIfPresent(TodayTheme.self, forKey: .todayTheme) ?? def.todayTheme
        self.todayTheme = theme
        self.showSevenTimes = try c.decodeIfPresent(Bool.self, forKey: .showSevenTimes) ?? (theme == .lakeside)
        self.hijri = try c.decodeIfPresent(HijriConfig.self, forKey: .hijri) ?? def.hijri
        self.alarmsMasterEnabled = try c.decodeIfPresent(Bool.self, forKey: .alarmsMasterEnabled) ?? def.alarmsMasterEnabled
        self.alarmDeliveryMode = try c.decodeIfPresent(AlarmDeliveryMode.self, forKey: .alarmDeliveryMode) ?? def.alarmDeliveryMode
        self.alertProgressDisplay = try c.decodeIfPresent(AlertProgressDisplay.self, forKey: .alertProgressDisplay) ?? def.alertProgressDisplay
        self.beforePrayerEnds = try c.decodeIfPresent(BeforePrayerEndsConfig.self, forKey: .beforePrayerEnds) ?? def.beforePrayerEnds
        self.alarmBackground = try c.decodeIfPresent(AlarmBackground.self, forKey: .alarmBackground) ?? def.alarmBackground
        self.alarmSky = try c.decodeIfPresent(String.self, forKey: .alarmSky)
        self.alarmPhotoPath = try c.decodeIfPresent(String.self, forKey: .alarmPhotoPath)
        self.snoozeOptions = try c.decodeIfPresent(SnoozeOptions.self, forKey: .snoozeOptions) ?? def.snoozeOptions
        self.skippedAlarmDates = try c.decodeIfPresent([Int64: CalendarDate].self, forKey: .skippedAlarmDates) ?? def.skippedAlarmDates
        self.travelerMode = try c.decodeIfPresent(Bool.self, forKey: .travelerMode) ?? def.travelerMode
        self.homeBase = try c.decodeIfPresent(LocationConfig.self, forKey: .homeBase)
        self.travelPromptSeen = try c.decodeIfPresent(Bool.self, forKey: .travelPromptSeen) ?? def.travelPromptSeen
        self.ishaWindowEndMode = try c.decodeIfPresent(IshaWindowEndMode.self, forKey: .ishaWindowEndMode) ?? def.ishaWindowEndMode
        self.handledAutoMethodCountry = try c.decodeIfPresent(String.self, forKey: .handledAutoMethodCountry)
        self.pendingMethodBanner = try c.decodeIfPresent(MethodUpdateBanner.self, forKey: .pendingMethodBanner)
        self.updateCheckInterval = try c.decodeIfPresent(UpdateCheckInterval.self, forKey: .updateCheckInterval) ?? def.updateCheckInterval
        self.updateWifiOnly = try c.decodeIfPresent(Bool.self, forKey: .updateWifiOnly) ?? def.updateWifiOnly
        self.availableUpdateTag = try c.decodeIfPresent(String.self, forKey: .availableUpdateTag)
        self.appLanguageCode = try c.decodeIfPresent(String.self, forKey: .appLanguageCode)
        self.showMenuBarCountdown = try c.decodeIfPresent(Bool.self, forKey: .showMenuBarCountdown) ?? def.showMenuBarCountdown
        self.launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? def.launchAtLogin
        self.liveDesktopWallpaperEnabled = try c.decodeIfPresent(Bool.self, forKey: .liveDesktopWallpaperEnabled) ?? def.liveDesktopWallpaperEnabled
        self.floatingWidgetStyle = try c.decodeIfPresent(DesktopWidgetStyle.self, forKey: .floatingWidgetStyle)
        self.desktopLayoutStyle = try c.decodeIfPresent(DesktopLayoutStyle.self, forKey: .desktopLayoutStyle) ?? def.desktopLayoutStyle
    }

    public var isSilentMode: Bool {
        PrayerType.obligatoryPrayers.allSatisfy { prayer in
            !(prayerNotifications[prayer]?.athanSoundEnabled ?? true)
        }
    }

    public func notificationConfig(for prayer: PrayerType) -> PerPrayerNotificationConfig {
        prayerNotifications[prayer] ?? PerPrayerNotificationConfig.defaultFor(prayer)
    }

    public func notificationSoundFor(_ prayer: PrayerType) -> MeeqatSound {
        prayerNotifications[prayer]?.soundOverride ?? notificationSound
    }

    public func playbackFor(sound: MeeqatSound, override: AudioPlaybackDuration?) -> AudioPlaybackDuration {
        let matching: AudioPlaybackDuration?
        if let override, case .custom(let target, _) = override, target != sound {
            matching = nil
        } else {
            matching = override
        }
        return (matching ?? playbackDuration).forSound(sound)
    }

    public func notificationPlaybackFor(_ prayer: PrayerType) -> AudioPlaybackDuration {
        let sound = notificationSoundFor(prayer)
        return prayerNotifications[prayer]?.effectivePlayback(settings: self) ?? playbackDuration.forSound(sound)
    }

    public func alarmSoundFor(_ rule: PrayerAlarmRule) -> MeeqatSound {
        rule.sound ?? alarmSound
    }

    public func alarmPlaybackFor(sound: MeeqatSound, override: AlarmPlaybackDuration?) -> AlarmPlaybackDuration {
        var matching = override
        if let override {
            if case .custom(let target, _, _) = override, target != sound {
                matching = nil
            } else if sound == .systemDefault {
                switch override {
                case .custom, .full:
                    matching = nil
                case .timed:
                    break
                }
            }
        }
        return (matching ?? alarmPlaybackDuration).forSound(sound)
    }

    public func alarmPlaybackFor(_ rule: PrayerAlarmRule) -> AlarmPlaybackDuration {
        alarmPlaybackFor(sound: alarmSoundFor(rule), override: rule.playbackDuration)
    }

    public func adjustmentFor(_ prayer: PrayerType) -> Int {
        min(max(-190, prayerNotifications[prayer]?.timeAdjustmentMinutes ?? 0), 190)
    }

    public func customNameOrNull(_ prayer: PrayerType) -> String? {
        let trimmed = customNames[prayer]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    public func hasNewerUpdate(currentVersion: String) -> Bool {
        guard let tag = availableUpdateTag else { return false }
        return SemVer.isNewer(candidateTag: tag, currentVersion: currentVersion)
    }

    // MARK: Traveler Mode Helpers

    public var awayFromHome: Bool {
        guard let homeBase else { return false }
        return homeBase.distanceMeters(to: location) >= Self.travelThresholdMeters
    }

    public var suggestTravelerMode: Bool {
        !needsLocationSetup && !travelerMode && !travelPromptSeen && awayFromHome
    }

    public func withHomeBase(_ base: LocationConfig) -> AppSettings {
        var fixed = base
        fixed.useCurrentLocation = false
        if homeBase == fixed { return self }
        var copy = self
        copy.homeBase = fixed
        copy.travelPromptSeen = false
        return copy
    }

    public func withPrayerLocation(_ place: LocationConfig) -> AppSettings {
        var copy = self
        copy.location = place
        copy.needsLocationSetup = false
        if copy.homeBase == nil {
            var base = place
            base.useCurrentLocation = false
            copy.homeBase = base
        }
        if !copy.awayFromHome {
            copy.travelPromptSeen = false
        }
        return copy
    }

    public func shouldRefreshLocation(_ fix: LocationConfig) -> Bool {
        if location.distanceMeters(to: fix) > 3_000 { return true }
        var test = self
        test.location = fix
        return awayFromHome != test.awayFromHome
    }
}

public enum TravelerAlarms {
    public static let sources: [PrayerType: PrayerType] = [
        .asr: .dhuhr,
        .isha: .maghrib,
    ]

    public static func controls(prayer: PrayerType, primary: BooleanFlag) -> Bool {
        sources.values.contains(prayer) || (primary && sources.keys.contains(prayer))
    }

    public typealias BooleanFlag = Bool

    public static func effective(
        saved: [PrayerAlarmRule],
        defaults: AlarmDefaults,
        enabled: Bool
    ) -> [PrayerAlarmRule] {
        guard enabled else { return saved }
        var primaryByPrayer: [PrayerType: PrayerAlarmRule] = [:]
        for rule in saved where primaryByPrayer[rule.prayer] == nil {
            primaryByPrayer[rule.prayer] = rule
        }
        return saved.map { rule in
            if sources.values.contains(rule.prayer) {
                var muted = rule
                muted.enabled = false
                return muted
            }
            guard let sourcePrayer = sources[rule.prayer],
                  let primaryRule = primaryByPrayer[rule.prayer],
                  primaryRule.id == rule.id && primaryRule == rule
            else {
                return rule
            }
            var starter = defaults.newRule(for: rule.prayer)
            starter.id = rule.id
            let isBlank = rule.weekdayMask == WeekdayMask.empty || rule == starter
            let template: PrayerAlarmRule
            if isBlank {
                if let src = primaryByPrayer[sourcePrayer], src.weekdayMask != WeekdayMask.empty {
                    template = src
                } else {
                    template = defaults.newRule(for: rule.prayer)
                }
            } else {
                template = rule
            }
            var resolved = template
            resolved.id = rule.id
            resolved.prayer = rule.prayer
            resolved.enabled = true
            return resolved
        }
    }
}

public struct DailyPrayerTimes: Hashable, Sendable {
    public let localDate: CalendarDate
    public let timeZone: TimeZone
    public let fajr: Date
    public let sunrise: Date
    public let dhuhr: Date
    public let asr: Date
    public let maghrib: Date
    public let isha: Date
    public let middleOfTheNight: Date
    public let lastThirdOfTheNight: Date

    public init(
        localDate: CalendarDate,
        timeZone: TimeZone,
        fajr: Date,
        sunrise: Date,
        dhuhr: Date,
        asr: Date,
        maghrib: Date,
        isha: Date,
        middleOfTheNight: Date,
        lastThirdOfTheNight: Date
    ) {
        self.localDate = localDate
        self.timeZone = timeZone
        self.fajr = fajr
        self.sunrise = sunrise
        self.dhuhr = dhuhr
        self.asr = asr
        self.maghrib = maghrib
        self.isha = isha
        self.middleOfTheNight = middleOfTheNight
        self.lastThirdOfTheNight = lastThirdOfTheNight
    }

    public func time(for prayer: PrayerType) -> Date {
        switch prayer {
        case .fajr: return fajr
        case .sunrise: return sunrise
        case .dhuhr: return dhuhr
        case .asr: return asr
        case .maghrib: return maghrib
        case .isha: return isha
        case .qiyam: return lastThirdOfTheNight
        }
    }

    public func allOrdered() -> [(PrayerType, Date)] {
        PrayerType.dailyPrayers.map { ($0, time(for: $0)) }
    }
}

public struct ActivePrayerSnapshot: Hashable, Sendable {
    public let currentPrayer: PrayerType
    public let currentPrayerStart: Date
    public let nextPrayer: PrayerType
    public let nextPrayerStart: Date
    public let progress: Double

    public init(
        currentPrayer: PrayerType,
        currentPrayerStart: Date,
        nextPrayer: PrayerType,
        nextPrayerStart: Date,
        progress: Double
    ) {
        self.currentPrayer = currentPrayer
        self.currentPrayerStart = currentPrayerStart
        self.nextPrayer = nextPrayer
        self.nextPrayerStart = nextPrayerStart
        self.progress = progress
    }
}
