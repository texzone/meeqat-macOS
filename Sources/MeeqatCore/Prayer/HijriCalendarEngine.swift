import Foundation

public enum HijriCalendarEngine {
    public struct HijriYmd: Hashable, Codable, Sendable {
        public let year: Int
        public let month: Int
        public let day: Int

        public init(year: Int, month: Int, day: Int) {
            self.year = year
            self.month = month
            self.day = day
        }
    }

    private static let englishMonths = [
        "Muharram", "Safar", "Rabi' al-Awwal", "Rabi' al-Thani",
        "Jumada al-Ula", "Jumada al-Akhirah", "Rajab", "Sha'ban",
        "Ramadan", "Shawwal", "Dhu al-Qi'dah", "Dhu al-Hijjah",
    ]

    private static let arabicMonths = [
        "محرم", "صفر", "ربيع الأول", "ربيع الآخر",
        "جمادى الأولى", "جمادى الآخرة", "رجب", "شعبان",
        "رمضان", "شوال", "ذو القعدة", "ذو الحجة",
    ]

    public static func monthName(month: Int, locale: Locale) -> String {
        let index = min(max(0, month - 1), 11)
        let lang = locale.language.languageCode?.identifier.lowercased() ?? "en"
        if lang == "ar" { return arabicMonths[index] }
        if lang == "en" { return englishMonths[index] }
        var cal = Calendar(identifier: .islamicUmmAlQura)
        cal.locale = locale
        if cal.monthSymbols.count == 12 {
            let symbol = cal.monthSymbols[index]
            if !symbol.isEmpty { return symbol }
        }
        return lang == "ur" ? arabicMonths[index] : englishMonths[index]
    }

    public static func toHijri(
        gregorianDate: CalendarDate,
        mode: HijriCalendarMode,
        dayOffset: Int = 0
    ) -> HijriYmd {
        let clamped = min(max(-2, dayOffset), 2)
        let shifted = gregorianDate.addingDays(clamped)
        switch mode {
        case .ummAlQura:
            var gregorian = Calendar(identifier: .gregorian)
            gregorian.timeZone = TimeZone(secondsFromGMT: 0)!
            var islamic = Calendar(identifier: .islamicUmmAlQura)
            islamic.timeZone = TimeZone(secondsFromGMT: 0)!
            if let date = gregorian.date(from: DateComponents(year: shifted.year, month: shifted.month, day: shifted.day, hour: 12)) {
                let comps = islamic.dateComponents([.year, .month, .day], from: date)
                if let y = comps.year, let m = comps.month, let d = comps.day, y > 1300, (1...12).contains(m), (1...30).contains(d) {
                    return HijriYmd(year: y, month: m, day: d)
                }
            }
            return arithmeticHijri(date: shifted, epochJdn: 1948440)
        case .islamicCivil:
            return arithmeticHijri(date: shifted, epochJdn: 1948440)
        case .islamicTabular:
            return arithmeticHijri(date: shifted, epochJdn: 1948439)
        }
    }

    private static func arithmeticHijri(date: CalendarDate, epochJdn: Int64) -> HijriYmd {
        let jdn = CalendarDate.gregorianToJdn(year: date.year, month: date.month, day: date.day)
        let l = jdn - epochJdn + 10632
        let n = Int64(floor(Double(l - 1) / 10631.0))
        let l2 = l - 10631 * n + 354
        let j = (Int64(floor((10985.0 - Double(l2)) / 5316.0))) * (Int64(floor((50.0 * Double(l2)) / 17719.0)))
            + (Int64(floor(Double(l2) / 5670.0))) * (Int64(floor((43.0 * Double(l2)) / 15238.0)))
        let l3 = l2
            - (Int64(floor((30.0 - Double(j)) / 15.0))) * (Int64(floor((17719.0 * Double(j)) / 50.0)))
            - (Int64(floor(Double(j) / 16.0))) * (Int64(floor((15238.0 * Double(j)) / 43.0)))
            + 29
        let month = min(max(1, Int(floor((24.0 * Double(l3)) / 709.0))), 12)
        let day = min(max(1, Int(l3 - Int64(floor((709.0 * Double(month)) / 24.0)))), 30)
        let year = Int(30 * n + j - 30)
        return HijriYmd(year: year, month: month, day: day)
    }

    public static func formatHijri(
        gregorianDate: CalendarDate,
        config: HijriConfig,
        locale: Locale = .current
    ) -> String {
        formatHijri(gregorianDate: gregorianDate, mode: config.mode, dayOffset: config.clampedOffset, locale: locale)
    }

    public static func formatHijri(
        gregorianDate: CalendarDate,
        mode: HijriCalendarMode,
        dayOffset: Int = 0,
        locale: Locale = .current
    ) -> String {
        let ymd = toHijri(gregorianDate: gregorianDate, mode: mode, dayOffset: dayOffset)
        let month = monthName(month: ymd.month, locale: locale)
        let lang = locale.language.languageCode?.identifier.lowercased() ?? "en"
        let era: String
        switch lang {
        case "ar": era = "هـ"
        case "ur": era = "ھ"
        case "ms", "in", "id", "tr": era = "H"
        default: era = "AH"
        }
        return "\(ymd.day) \(month) \(ymd.year) \(era)"
    }

    public static func formatHijriMonthHeader(ymd: HijriYmd, locale: Locale = .current) -> String {
        "\(monthName(month: ymd.month, locale: locale)) \(ymd.year)"
    }

    public static func formatGregorian(date: CalendarDate, locale: Locale = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let d = cal.date(from: DateComponents(year: date.year, month: date.month, day: date.day, hour: 12)) ?? Date()
        let fmt = DateFormatter()
        fmt.calendar = cal
        fmt.timeZone = cal.timeZone
        fmt.locale = locale
        fmt.dateStyle = .long
        fmt.timeStyle = .none
        return fmt.string(from: d)
    }

    public static func formatShortGregorian(date: CalendarDate, locale: Locale = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let d = cal.date(from: DateComponents(year: date.year, month: date.month, day: date.day, hour: 12)) ?? Date()
        let fmt = DateFormatter()
        fmt.calendar = cal
        fmt.timeZone = cal.timeZone
        fmt.locale = locale
        fmt.setLocalizedDateFormatFromTemplate("MMMEd")
        return fmt.string(from: d)
    }
}
