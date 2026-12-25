import Foundation

public struct MeeqatLanguage: Identifiable, Hashable, Sendable {
    public let code: String?
    public let displayName: String
    public let isRTL: Bool

    public var id: String { code ?? "system" }

    public static let supported: [MeeqatLanguage] = [
        MeeqatLanguage(code: nil, displayName: "System", isRTL: false),
        MeeqatLanguage(code: "en", displayName: "English", isRTL: false),
        MeeqatLanguage(code: "ar", displayName: "العربية", isRTL: true),
        MeeqatLanguage(code: "tr", displayName: "Türkçe", isRTL: false),
        MeeqatLanguage(code: "id", displayName: "Bahasa Indonesia", isRTL: false),
        MeeqatLanguage(code: "ms", displayName: "Bahasa Melayu", isRTL: false),
        MeeqatLanguage(code: "ur", displayName: "اردو", isRTL: true),
        MeeqatLanguage(code: "fr", displayName: "Français", isRTL: false),
        MeeqatLanguage(code: "de", displayName: "Deutsch", isRTL: false),
        MeeqatLanguage(code: "es", displayName: "Español", isRTL: false),
    ]

    public static let bundledCodes: [String] = ["en", "ar", "de", "es", "fr", "id", "ms", "tr", "ur"]
}

private struct LocalizationCatalog: Decodable {
    let strings: [String: String]
    let arrays: [String: [String]]
}

public final class MeeqatLocalizer: @unchecked Sendable {
    public static let shared = MeeqatLocalizer()

    private let lock = NSLock()
    private var cache: [String: LocalizationCatalog] = [:]

    private init() {}

    public func resolvedLanguageCode(for requested: String?) -> String {
        let raw = requested ?? Locale.preferredLanguages.first ?? "en"
        let base = raw.split(separator: "-").first.map(String.init)?.lowercased() ?? "en"
        let normalized = (base == "in") ? "id" : base
        return MeeqatLanguage.bundledCodes.contains(normalized) ? normalized : "en"
    }

    public func locale(for languageCode: String?) -> Locale {
        if let code = languageCode, !code.isEmpty {
            return Locale(identifier: code)
        }
        return Locale.autoupdatingCurrent
    }

    public func isRTL(languageCode: String?) -> Bool {
        let resolved = resolvedLanguageCode(for: languageCode)
        return resolved == "ar" || resolved == "ur"
    }

    public func string(_ key: String, language: String? = nil) -> String {
        let code = resolvedLanguageCode(for: language)
        if let value = catalog(for: code)?.strings[key] {
            return value
        }
        if code != "en", let fallback = catalog(for: "en")?.strings[key] {
            return fallback
        }
        return key
    }

    public func array(_ key: String, language: String? = nil) -> [String] {
        let code = resolvedLanguageCode(for: language)
        if let value = catalog(for: code)?.arrays[key] {
            return value
        }
        if code != "en", let fallback = catalog(for: "en")?.arrays[key] {
            return fallback
        }
        return []
    }

    /// Formats Android-style positional format strings (`%1$s`, `%1$d`, `%s`, `%%`) safely in Swift.
    public func format(_ key: String, language: String? = nil, _ args: Any...) -> String {
        formatTemplate(string(key, language: language), args: args)
    }

    public func formatTemplate(_ template: String, args: [Any]) -> String {
        var result = ""
        var index = template.startIndex
        var implicitPos = 0

        while index < template.endIndex {
            let ch = template[index]
            if ch == "%" {
                let nextIdx = template.index(after: index)
                if nextIdx < template.endIndex, template[nextIdx] == "%" {
                    result.append("%")
                    index = template.index(after: nextIdx)
                    continue
                }
                // Match optional positional index like %1$s or %2$d or plain %s / %d
                var cursor = nextIdx
                var digits = ""
                while cursor < template.endIndex, template[cursor].isNumber {
                    digits.append(template[cursor])
                    cursor = template.index(after: cursor)
                }
                var argIndex: Int?
                if !digits.isEmpty, cursor < template.endIndex, template[cursor] == "$" {
                    argIndex = (Int(digits) ?? 1) - 1
                    cursor = template.index(after: cursor)
                } else {
                    cursor = nextIdx
                }
                // Skip optional flags / width / precision (e.g. 02, .2)
                while cursor < template.endIndex,
                      let scalar = template[cursor].unicodeScalars.first,
                      CharacterSet(charactersIn: "-+ #0123456789.").contains(scalar) {
                    cursor = template.index(after: cursor)
                }
                if cursor < template.endIndex {
                    let spec = template[cursor]
                    let resolvedIndex = argIndex ?? implicitPos
                    if argIndex == nil { implicitPos += 1 }
                    if resolvedIndex >= 0 && resolvedIndex < args.count {
                        let arg = args[resolvedIndex]
                        switch spec {
                        case "d", "i", "u":
                            if let i = arg as? Int { result.append(String(i)) }
                            else if let i64 = arg as? Int64 { result.append(String(i64)) }
                            else { result.append(String(describing: arg)) }
                        case "f":
                            if let d = arg as? Double { result.append(String(format: "%.2f", d)) }
                            else { result.append(String(describing: arg)) }
                        default:
                            result.append(String(describing: arg))
                        }
                        index = template.index(after: cursor)
                        continue
                    }
                }
            }
            result.append(ch)
            index = template.index(after: index)
        }
        return result
    }

    public func allKeys(for language: String) -> Set<String> {
        Set(catalog(for: language)?.strings.keys ?? [:].keys)
    }

    public func locationLabel(_ location: LocationConfig, language: String? = nil) -> String {
        if location.name == "Makkah, SA" && location.countryCode == "SA" {
            return string("makkah", language: language)
        }
        return location.name
    }

    public func prayerName(_ prayer: PrayerType, settings: AppSettings, language: String? = nil) -> String {
        settings.customNameOrNull(prayer) ?? string(prayer.labelKey, language: language)
    }

    public func ruleDescription(_ rule: PrayerAlarmRule, language: String? = nil) -> String {
        switch rule.timingMode {
        case .minutesBeforeEnd:
            let key: String
            switch rule.prayer {
            case .qiyam: key = "minutes_before_fajr"
            case .fajr: key = "minutes_before_sunrise"
            default: key = "minutes_before_end"
            }
            return format(key, language: language, min(max(1, rule.value), 360))
        case .percentElapsed:
            return format("elapsed", language: language, min(max(1, rule.value), 99))
        case .offsetFromStart:
            if rule.value == 0 {
                return string(rule.prayer == .qiyam ? "start_third" : "at_start", language: language)
            } else if rule.value < 0 {
                return format("before_start", language: language, -rule.value)
            } else {
                return format("after_start", language: language, rule.value)
            }
        }
    }

    public func soundName(_ sound: MeeqatSound, settings: AppSettings, alarm: Bool, language: String? = nil) -> String {
        switch sound {
        case .systemDefault:
            return string(alarm ? "android_alarm" : "android_notification", language: language)
        case .customImported:
            return settings.customAudioDisplayName ?? string(sound.labelKey, language: language)
        default:
            let raw = string(sound.labelKey, language: language)
            if raw.hasSuffix(" (CC0)") {
                return String(raw.dropLast(6))
            }
            return raw
        }
    }

    private func catalog(for code: String) -> LocalizationCatalog? {
        lock.lock()
        if let existing = cache[code] {
            lock.unlock()
            return existing
        }
        lock.unlock()

        guard let url = MeeqatResources.localizationURL(code: code),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(LocalizationCatalog.self, from: data)
        else { return nil }

        lock.lock()
        cache[code] = decoded
        lock.unlock()
        return decoded
    }
}

public enum MeeqatResources {
    public static let bundle: Bundle = {
        let bundleName = "Meeqat_MeeqatCore.bundle"
        if let resURL = Bundle.main.resourceURL?.appendingPathComponent(bundleName),
           let bundled = Bundle(url: resURL) {
            return bundled
        }
        if let rootURL = Optional(Bundle.main.bundleURL.appendingPathComponent(bundleName)),
           let bundled = Bundle(url: rootURL) {
            return bundled
        }
        return Bundle.module
    }()

    public static func citiesDatabaseURL() -> URL? {
        bundle.url(forResource: "cities", withExtension: "db")
    }

    public static func audioURL(for sound: MeeqatSound) -> URL? {
        guard let filename = sound.bundledAudioFileName else { return nil }
        let stem = (filename as NSString).deletingPathExtension
        let ext = (filename as NSString).pathExtension
        return bundle.url(forResource: stem, withExtension: ext, subdirectory: "Audio")
            ?? bundle.url(forResource: stem, withExtension: ext)
    }

    public static func waveformURL(for sound: MeeqatSound) -> URL? {
        guard let filename = sound.bundledWaveformFileName else { return nil }
        let stem = (filename as NSString).deletingPathExtension
        let ext = (filename as NSString).pathExtension
        return bundle.url(forResource: stem, withExtension: ext, subdirectory: "Waveforms")
            ?? bundle.url(forResource: stem, withExtension: ext)
    }

    public static func sceneURL(theme: TodayTheme, prayer: PrayerType) -> URL? {
        let stem = "\(theme.rawValue)_\(prayer.rawValue)"
        return bundle.url(forResource: stem, withExtension: "jpg", subdirectory: "Scenes")
            ?? bundle.url(forResource: stem, withExtension: "jpg")
            ?? bundle.url(forResource: stem, withExtension: "webp", subdirectory: "Scenes")
            ?? bundle.url(forResource: stem, withExtension: "webp")
    }

    public static func fontURLs() -> [URL] {
        bundle.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts")
            ?? bundle.urls(forResourcesWithExtension: "ttf", subdirectory: nil)
            ?? []
    }

    public static func licenseURLs() -> [URL] {
        (bundle.urls(forResourcesWithExtension: "txt", subdirectory: "Licenses") ?? [])
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    public static func localizationURL(code: String) -> URL? {
        bundle.url(forResource: code, withExtension: "json", subdirectory: "Localizations")
            ?? bundle.url(forResource: code, withExtension: "json")
    }
}
