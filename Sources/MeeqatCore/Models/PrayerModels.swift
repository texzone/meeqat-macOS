import Foundation

public enum PrayerType: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case fajr = "fajr"
    case sunrise = "sunrise"
    case dhuhr = "dhuhr"
    case asr = "asr"
    case maghrib = "maghrib"
    case isha = "isha"
    case qiyam = "qiyam"

    public var id: String { rawValue }
    public var storageKey: String { rawValue }

    public var index: Int {
        switch self {
        case .fajr: return 0
        case .sunrise: return 1
        case .dhuhr: return 2
        case .asr: return 3
        case .maghrib: return 4
        case .isha: return 5
        case .qiyam: return 6
        }
    }

    public var labelKey: String {
        "prayer_\(rawValue)"
    }

    public var arabicName: String {
        switch self {
        case .fajr: return "الفجر"
        case .sunrise: return "الشروق"
        case .dhuhr: return "الظهر"
        case .asr: return "العصر"
        case .maghrib: return "المغرب"
        case .isha: return "العشاء"
        case .qiyam: return "قيام الليل"
        }
    }

    public var isObligatory: Bool {
        switch self {
        case .fajr, .dhuhr, .asr, .maghrib, .isha: return true
        case .sunrise, .qiyam: return false
        }
    }

    public func next() -> PrayerType {
        if self == .qiyam { return .fajr }
        return Self.dailyPrayers[(index + 1) % Self.dailyPrayers.count]
    }

    public func previous() -> PrayerType {
        if self == .qiyam { return .isha }
        return Self.dailyPrayers[(index - 1 + Self.dailyPrayers.count) % Self.dailyPrayers.count]
    }

    public static let dailyPrayers: [PrayerType] = [.fajr, .sunrise, .dhuhr, .asr, .maghrib, .isha]
    public static let obligatoryPrayers: [PrayerType] = [.fajr, .dhuhr, .asr, .maghrib, .isha]
    public static let todayOrder: [PrayerType] = dailyPrayers + [.qiyam]
    public static let alarmOrder: [PrayerType] = [.sunrise] + obligatoryPrayers + [.qiyam]

    public static func fromStorageKey(_ key: String?) -> PrayerType {
        guard let key, let match = PrayerType(rawValue: key) else { return .fajr }
        return match
    }
}

public enum CalculationMethodOption: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case muslimWorldLeague = "muslim_world_league"
    case egyptian = "egyptian"
    case karachi = "karachi"
    case ummAlQura = "umm_al_qura"
    case dubai = "dubai"
    case moonsightingCommittee = "moonsighting_committee"
    case northAmerica = "north_america"
    case kuwait = "kuwait"
    case qatar = "qatar"
    case singapore = "singapore"
    case tehran = "tehran"
    case turkey = "turkey"
    case jordan = "jordan"
    case edmonton = "edmonton"

    public var id: String { rawValue }
    public var storageKey: String { rawValue }

    public var labelKey: String {
        switch self {
        case .muslimWorldLeague: return "method_mwl"
        case .egyptian: return "method_egyptian"
        case .karachi: return "method_karachi"
        case .ummAlQura: return "method_umm_al_qura"
        case .dubai: return "method_dubai"
        case .moonsightingCommittee: return "method_moonsighting"
        case .northAmerica: return "method_north_america"
        case .kuwait: return "method_kuwait"
        case .qatar: return "method_qatar"
        case .singapore: return "method_singapore"
        case .tehran: return "method_tehran"
        case .turkey: return "method_turkey"
        case .jordan: return "method_jordan"
        case .edmonton: return "method_edmonton"
        }
    }

    public static let edmontonLat = 53.5461
    public static let edmontonLon = -113.4938
    public static let edmontonRadiusMeters = 80_000.0
    public static let makkahLat = 21.4225
    public static let makkahLon = 39.8262

    public static func fromStorageKey(_ key: String?) -> CalculationMethodOption {
        guard let key, let match = CalculationMethodOption(rawValue: key) else { return .northAmerica }
        return match
    }

    public static func recommendedFor(
        isoCountryCode: String?,
        latitude: Double? = nil,
        longitude: Double? = nil
    ) -> CalculationMethodOption {
        let code = (isoCountryCode ?? "").uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if code == "JO" { return .jordan }
        if code == "CA", let latitude, let longitude {
            if haversineMeters(lat1: latitude, lon1: longitude, lat2: edmontonLat, lon2: edmontonLon) <= edmontonRadiusMeters {
                return .edmonton
            }
        }
        switch code {
        case "SA": return .ummAlQura
        case "AE": return .dubai
        case "KW": return .kuwait
        case "QA": return .qatar
        case "PK", "IN", "BD", "AF": return .karachi
        case "IR": return .tehran
        case "TR": return .turkey
        case "US", "CA", "MX": return .northAmerica
        case "SG", "MY", "BN": return .singapore
        case "EG", "SD", "LY", "DZ", "TN", "IQ", "SY", "LB", "YE": return .egyptian
        default: return .muslimWorldLeague
        }
    }

    public static func haversineMeters(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
        let earthRadius = 6_371_000.0
        let dLat = (lat2 - lat1) * .pi / 180.0
        let dLon = (lon2 - lon1) * .pi / 180.0
        let sinLat = sin(dLat / 2.0)
        let sinLon = sin(dLon / 2.0)
        let a = sinLat * sinLat + cos(lat1 * .pi / 180.0) * cos(lat2 * .pi / 180.0) * sinLon * sinLon
        return 2.0 * earthRadius * atan2(sqrt(a), sqrt(max(0.0, 1.0 - a)))
    }

    public static func distanceToMakkahKm(lat: Double, lon: Double) -> Double {
        haversineMeters(lat1: lat, lon1: lon, lat2: makkahLat, lon2: makkahLon) / 1000.0
    }
}

public enum MadhabOption: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case shafi = "shafi"
    case hanafi = "hanafi"

    public var id: String { rawValue }
    public var storageKey: String { rawValue }
    public var labelKey: String { "madhab_\(rawValue)" }

    public static func fromStorageKey(_ key: String?) -> MadhabOption {
        guard let key, let match = MadhabOption(rawValue: key) else { return .shafi }
        return match
    }
}

public enum HighLatitudeOption: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case middleOfTheNight = "middle_of_the_night"
    case seventhOfTheNight = "seventh_of_the_night"
    case twilightAngle = "twilight_angle"

    public var id: String { rawValue }
    public var storageKey: String { rawValue }

    public var labelKey: String {
        switch self {
        case .middleOfTheNight: return "high_lat_middle"
        case .seventhOfTheNight: return "high_lat_seventh"
        case .twilightAngle: return "high_lat_angle"
        }
    }

    public static func fromStorageKey(_ key: String?) -> HighLatitudeOption {
        guard let key, let match = HighLatitudeOption(rawValue: key) else { return .middleOfTheNight }
        return match
    }

    public static func recommendedFor(latitude: Double) -> HighLatitudeOption {
        abs(latitude) > 48.0 ? .seventhOfTheNight : .middleOfTheNight
    }
}

public enum MeeqatSound: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case athanClassic = "athan_classic"
    case athanAaqib = "athan_aaqib"
    case hijazDawn = "hijaz_dawn"
    case brassSanctuary = "brass_sanctuary"
    case fajrHorizon = "fajr_horizon"
    case crescentEcho = "crescent_echo"
    case medinaBreeze = "medina_breeze"
    case softPulse = "soft_pulse"
    case systemDefault = "system_default"
    case customImported = "custom_imported"

    public var id: String { rawValue }
    public var storageKey: String { rawValue }

    public var labelKey: String {
        switch self {
        case .athanClassic: return "sound_athan_classic"
        case .athanAaqib: return "sound_athan_aaqib"
        case .hijazDawn: return "sound_hijaz_dawn"
        case .brassSanctuary: return "sound_brass_sanctuary"
        case .fajrHorizon: return "sound_fajr_horizon"
        case .crescentEcho: return "sound_crescent_echo"
        case .medinaBreeze: return "sound_medina_breeze"
        case .softPulse: return "sound_soft_pulse"
        case .systemDefault: return "sound_system"
        case .customImported: return "sound_custom"
        }
    }

    public var isBuiltIn: Bool {
        switch self {
        case .systemDefault, .customImported: return false
        default: return true
        }
    }

    public var bundledAudioFileName: String? {
        isBuiltIn ? "meeqat_\(storageKey).m4a" : nil
    }

    public var bundledWaveformFileName: String? {
        isBuiltIn ? "meeqat_\(storageKey).wave" : nil
    }

    public static var builtInSounds: [MeeqatSound] {
        allCases.filter(\.isBuiltIn)
    }

    public static func overrideFromKey(_ key: String?) -> MeeqatSound? {
        guard let key, !key.isEmpty else { return nil }
        return MeeqatSound(rawValue: key)
    }

    public static func fromStorageKey(_ key: String?) -> MeeqatSound {
        overrideFromKey(key) ?? .athanClassic
    }
}
