import Foundation

/// Timezone-independent Gregorian calendar date (mirrors java.time.LocalDate).
public struct CalendarDate: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public static func < (lhs: CalendarDate, rhs: CalendarDate) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        if lhs.month != rhs.month { return lhs.month < rhs.month }
        return lhs.day < rhs.day
    }

    private static var utcGregorian: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    public static func today(in timeZone: TimeZone, now: Date = Date()) -> CalendarDate {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let comps = cal.dateComponents([.year, .month, .day], from: now)
        return CalendarDate(year: comps.year ?? 2026, month: comps.month ?? 1, day: comps.day ?? 1)
    }

    public func addingDays(_ delta: Int) -> CalendarDate {
        let cal = Self.utcGregorian
        let base = cal.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
        let next = cal.date(byAdding: .day, value: delta, to: base)!
        let comps = cal.dateComponents([.year, .month, .day], from: next)
        return CalendarDate(year: comps.year!, month: comps.month!, day: comps.day!)
    }

    public func addingMonths(_ delta: Int) -> CalendarDate {
        let cal = Self.utcGregorian
        let base = cal.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
        let next = cal.date(byAdding: .month, value: delta, to: base)!
        let comps = cal.dateComponents([.year, .month, .day], from: next)
        return CalendarDate(year: comps.year!, month: comps.month!, day: comps.day!)
    }

    /// 1 = Sunday ... 7 = Saturday (Foundation weekday convention).
    public var sundayBasedWeekday: Int {
        let cal = Self.utcGregorian
        let d = cal.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
        return cal.component(.weekday, from: d)
    }

    /// 0 = Sunday ... 6 = Saturday (matches Meeqat Android WeekdayMask bit indices).
    public var sundayZeroWeekdayIndex: Int {
        sundayBasedWeekday - 1
    }

    public var dayOfYear: Int {
        let cal = Self.utcGregorian
        let d = cal.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
        return cal.ordinality(of: .day, in: .year, for: d) ?? 1
    }

    public var isLeapYear: Bool {
        (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0)
    }

    public var epochDay: Int64 {
        let jdn = Self.gregorianToJdn(year: year, month: month, day: day)
        return jdn - 2_440_588
    }

    public static func gregorianToJdn(year: Int, month: Int, day: Int) -> Int64 {
        let a = Int64((14 - month) / 12)
        let y = Int64(year) + 4800 - a
        let m = Int64(month) + 12 * a - 3
        return Int64(day) + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
    }

    public func daysUntil(_ other: CalendarDate) -> Int {
        Int(other.epochDay - self.epochDay)
    }

    public func startOfDay(in timeZone: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let comps = DateComponents(year: year, month: month, day: day, hour: 0, minute: 0, second: 0)
        return cal.date(from: comps) ?? Date()
    }

    public func date(hour: Int, minute: Int, second: Int = 0, in timeZone: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let comps = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second)
        return cal.date(from: comps) ?? startOfDay(in: timeZone)
    }

    public static func parse(_ raw: String) -> CalendarDate? {
        let parts = raw.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]),
              (1...12).contains(m),
              (1...31).contains(d)
        else { return nil }
        return CalendarDate(year: y, month: m, day: d)
    }
}

public struct YearMonthValue: Hashable, Comparable, Codable, Sendable {
    public let year: Int
    public let month: Int

    public init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    public init(from date: CalendarDate) {
        self.year = date.year
        self.month = date.month
    }

    public static func < (lhs: YearMonthValue, rhs: YearMonthValue) -> Bool {
        lhs.year != rhs.year ? lhs.year < rhs.year : lhs.month < rhs.month
    }

    public func addingMonths(_ delta: Int) -> YearMonthValue {
        let total = (year * 12 + (month - 1)) + delta
        let newYear = Int(floor(Double(total) / 12.0))
        let newMonth = ((total % 12) + 12) % 12 + 1
        return YearMonthValue(year: newYear, month: newMonth)
    }

    public var lengthOfMonth: Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = cal.date(from: DateComponents(year: year, month: month, day: 1, hour: 12))!
        return cal.range(of: .day, in: .month, for: date)?.count ?? 30
    }

    public func atDay(_ day: Int) -> CalendarDate {
        CalendarDate(year: year, month: month, day: day)
    }

    public var key: String {
        String(format: "%04d-%02d", year, month)
    }
}
