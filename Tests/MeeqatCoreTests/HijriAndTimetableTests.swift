import Foundation
@testable import MeeqatCore
import Testing

@Suite("Hijri Calendar & Timetable Export")
struct HijriAndTimetableTests {
    private let civil = AppSettings(hijri: HijriConfig(mode: .islamicCivil, dayOffset: 0))

    @Test func december2026ShowsOpeningMonthAndFirstDayOfRajab() {
        let days = TimetableBuilder.days(for: YearMonthValue(year: 2026, month: 12), settings: civil, locale: Locale(identifier: "en"))
        #expect(days.count == 31)
        #expect(days.first?.hijriHeading == "Jumada al-Akhirah 1448")
        #expect(days[9].hijri == HijriCalendarEngine.HijriYmd(year: 1448, month: 6, day: 29))
        #expect(days[10].hijri == HijriCalendarEngine.HijriYmd(year: 1448, month: 7, day: 1))
        #expect(days[10].hijriHeading == "Rajab 1448")
        #expect(days[19].hijri == HijriCalendarEngine.HijriYmd(year: 1448, month: 7, day: 10))
        #expect(days.filter { $0.hijriHeading != nil }.count == 2)
    }

    @Test func threeHijriMonthsCanShareOneGregorianMonth() {
        let days = TimetableBuilder.days(for: YearMonthValue(year: 2035, month: 12), settings: civil, locale: Locale(identifier: "en"))
        #expect(days.filter { $0.hijriHeading != nil }.map { $0.date.day } == [1, 2, 31])
        #expect(days.compactMap(\.hijriHeading) == ["Ramadan 1457", "Shawwal 1457", "Dhu al-Qi'dah 1457"])
        #expect(days.first!.isRamadan)
        #expect(!days[1].isRamadan)
    }

    @Test func calendarModeAndCorrectionDoNotChangePrayerTimes() {
        let month = YearMonthValue(year: 2026, month: 6)
        let baseline = TimetableBuilder.days(for: month, settings: civil, locale: Locale(identifier: "en"))
        #expect(baseline.last { $0.hijriHeading != nil }?.hijriHeading == "Muharram 1448")

        for mode in HijriCalendarMode.allCases {
            for offset in [-2, 0, 2] {
                var settings = civil
                settings.hijri = HijriConfig(mode: mode, dayOffset: offset)
                let days = TimetableBuilder.days(for: month, settings: settings, locale: Locale(identifier: "en"))
                #expect(baseline.map(\.times) == days.map(\.times))
                for (index, day) in days.enumerated() {
                    let shifted = month.atDay(index + 1).addingDays(offset)
                    #expect(HijriCalendarEngine.toHijri(gregorianDate: shifted, mode: mode) == day.hijri)
                    let changed = index == 0 || days[index - 1].hijri.month != day.hijri.month
                    #expect(changed == (day.hijriHeading != nil))
                }
            }
        }
    }

    @Test func csvAndPdfExportWorkAcrossLeapDay() throws {
        let month = YearMonthValue(year: 2028, month: 2)
        var settings = civil
        settings.hijri = HijriConfig(mode: .islamicCivil, dayOffset: -1)

        let csv = CalendarExporter.generateCsvString(
            settings: settings,
            prayerNameResolver: { $0.rawValue.capitalized },
            startMonth: month,
            monthCount: 1,
            locale: Locale(identifier: "en_US")
        )
        let rows = Array(csv.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n").dropFirst(3))
        #expect(rows.count == 29)
        let days = TimetableBuilder.days(for: month, settings: settings, locale: Locale(identifier: "en_US"))
        for (i, day) in days.enumerated() {
            #expect(rows[i].hasPrefix("\(i + 1),\(day.hijri.day)/\(day.hijri.month),"))
        }

        let pdfURL = FileManager.default.temporaryDirectory.appendingPathComponent("meeqat-test-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: pdfURL) }
        try CalendarExporter.writePdfFile(
            to: pdfURL,
            settings: settings,
            prayerNameResolver: { $0.rawValue.capitalized },
            startMonth: month,
            monthCount: 2,
            locale: Locale(identifier: "en_US")
        )
        let pdfData = try Data(contentsOf: pdfURL)
        #expect(pdfData.count > 2_000)
        #expect(String(data: pdfData.prefix(5), encoding: .ascii) == "%PDF-")
    }
}
