import Foundation

public let timetableMonthCount = 13

public struct TimetableDay: Hashable, Identifiable, Sendable {
    public let times: DailyPrayerTimes
    public let hijri: HijriCalendarEngine.HijriYmd
    public let hijriHeading: String?

    public var id: CalendarDate { times.localDate }
    public var date: CalendarDate { times.localDate }
    public var isRamadan: Bool { hijri.month == 9 }

    public init(times: DailyPrayerTimes, hijri: HijriCalendarEngine.HijriYmd, hijriHeading: String?) {
        self.times = times
        self.hijri = hijri
        self.hijriHeading = hijriHeading
    }
}

public enum TimetableBuilder {
    /// A Gregorian month can contain parts of up to three Hijri months.
    public static func days(
        for month: YearMonthValue,
        settings: AppSettings,
        locale: Locale = .current
    ) -> [TimetableDay] {
        (1...month.lengthOfMonth).map { day in
            let date = month.atDay(day)
            let hijri = HijriCalendarEngine.toHijri(
                gregorianDate: date,
                mode: settings.hijri.mode,
                dayOffset: settings.hijri.clampedOffset
            )
            let heading: String? = (day == 1 || hijri.day == 1)
                ? HijriCalendarEngine.formatHijriMonthHeader(ymd: hijri, locale: locale)
                : nil
            return TimetableDay(
                times: PrayerCalculationEngine.calculateDay(date: date, settings: settings),
                hijri: hijri,
                hijriHeading: heading
            )
        }
    }
}
