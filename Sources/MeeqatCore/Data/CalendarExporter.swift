import CoreGraphics
import CoreText
import Foundation

public enum CalendarExporter {
    public static let dedicatedCalendarName = "Meeqat — Prayer Times"

    public static func generateCsvString(
        settings: AppSettings,
        prayerNameResolver: (PrayerType) -> String,
        startMonth: YearMonthValue? = nil,
        monthCount: Int = timetableMonthCount,
        locale: Locale = .current,
        title: String? = nil,
        dayLabel: String = "Day",
        hijriLabel: String = "Hijri"
    ) -> String {
        let tz = settings.location.timeZone
        let firstMonth = startMonth ?? YearMonthValue(from: CalendarDate.today(in: tz))
        let timeFmt = DateFormatter()
        timeFmt.locale = locale
        timeFmt.timeZone = tz
        timeFmt.dateStyle = .none
        timeFmt.timeStyle = .short

        let monthFmt = DateFormatter()
        monthFmt.locale = locale
        monthFmt.timeZone = TimeZone(secondsFromGMT: 0)!
        monthFmt.dateFormat = "LLLL yyyy"
        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(secondsFromGMT: 0)!

        var lines: [String] = []
        lines.append(title ?? "Meeqat Prayer Timetable - \(settings.location.name)")

        for mOffset in 0..<monthCount {
            let ym = firstMonth.addingMonths(mOffset)
            let firstDay = utcCal.date(from: DateComponents(year: ym.year, month: ym.month, day: 1, hour: 12)) ?? Date()
            lines.append(monthFmt.string(from: firstDay))
            let headers = [dayLabel, hijriLabel] + PrayerType.dailyPrayers.map(prayerNameResolver)
            lines.append(headers.joined(separator: ","))

            for day in TimetableBuilder.days(for: ym, settings: settings, locale: locale) {
                let cols = [String(day.date.day), "\(day.hijri.day)/\(day.hijri.month)"]
                    + PrayerType.dailyPrayers.map { timeFmt.string(from: day.times.time(for: $0)) }
                lines.append(cols.joined(separator: ","))
            }
            lines.append("")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    public static func writeCsvFile(
        to url: URL,
        settings: AppSettings,
        prayerNameResolver: (PrayerType) -> String,
        startMonth: YearMonthValue? = nil,
        monthCount: Int = timetableMonthCount,
        locale: Locale = .current,
        title: String? = nil,
        dayLabel: String = "Day",
        hijriLabel: String = "Hijri"
    ) throws {
        let csv = generateCsvString(
            settings: settings,
            prayerNameResolver: prayerNameResolver,
            startMonth: startMonth,
            monthCount: monthCount,
            locale: locale,
            title: title,
            dayLabel: dayLabel,
            hijriLabel: hijriLabel
        )
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try csv.write(to: url, atomically: true, encoding: .utf8)
    }

    /// Generates a clean multi-page A4 PDF timetable (one month per page, matching Meeqat Android).
    public static func writePdfFile(
        to url: URL,
        settings: AppSettings,
        prayerNameResolver: (PrayerType) -> String,
        startMonth: YearMonthValue? = nil,
        monthCount: Int = timetableMonthCount,
        locale: Locale = .current,
        dayLabel: String = "Day",
        hijriLabel: String = "Hijri"
    ) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let tz = settings.location.timeZone
        let firstMonth = startMonth ?? YearMonthValue(from: CalendarDate.today(in: tz))

        let timeFmt = DateFormatter()
        timeFmt.locale = locale
        timeFmt.timeZone = tz
        timeFmt.dateStyle = .none
        timeFmt.timeStyle = .short

        let monthFmt = DateFormatter()
        monthFmt.locale = locale
        monthFmt.timeZone = TimeZone(secondsFromGMT: 0)!
        monthFmt.dateFormat = "LLLL yyyy"
        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(secondsFromGMT: 0)!

        var mediaBox = CGRect(x: 0, y: 0, width: 595, height: 842)
        guard let ctx = CGContext(url as CFURL, mediaBox: &mediaBox, nil) else {
            throw NSError(domain: "MeeqatPDF", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create PDF context"])
        }

        let pageWidth: CGFloat = 595
        let pageHeight: CGFloat = 842
        let margin: CGFloat = 36
        let colX: [CGFloat] = [margin + 6, 78, 124, 197, 270, 343, 416, 489]

        let titleFont = CTFontCreateWithName("Georgia-Bold" as CFString, 18, nil)
        let subtitleFont = CTFontCreateWithName("HelveticaNeue-Medium" as CFString, 10, nil)
        let headerFont = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, 9.5, nil)
        let rowFont = CTFontCreateWithName("HelveticaNeue" as CFString, 9.2, nil)

        let titleColor = CGColor(red: 18/255, green: 24/255, blue: 48/255, alpha: 1)
        let subtitleColor = CGColor(red: 110/255, green: 96/255, blue: 70/255, alpha: 1)
        let headerTextColor = CGColor(red: 245/255, green: 232/255, blue: 200/255, alpha: 1)
        let headerBgColor = CGColor(red: 12/255, green: 18/255, blue: 38/255, alpha: 1)
        let rowTextColor = CGColor(red: 28/255, green: 30/255, blue: 38/255, alpha: 1)
        let altRowBgColor = CGColor(red: 246/255, green: 244/255, blue: 239/255, alpha: 1)
        let lineColor = CGColor(red: 218/255, green: 212/255, blue: 198/255, alpha: 1)

        func drawText(_ string: String, x: CGFloat, topY: CGFloat, font: CTFont, color: CGColor) {
            let attrs: [CFString: Any] = [
                kCTFontAttributeName: font,
                kCTForegroundColorAttributeName: color,
            ]
            let attrStr = CFAttributedStringCreate(kCFAllocatorDefault, string as CFString, attrs as CFDictionary)!
            let line = CTLineCreateWithAttributedString(attrStr)
            ctx.saveGState()
            ctx.textMatrix = .identity
            ctx.textPosition = CGPoint(x: x, y: pageHeight - topY)
            CTLineDraw(line, ctx)
            ctx.restoreGState()
        }

        func fillTopRect(x: CGFloat, topY: CGFloat, width: CGFloat, height: CGFloat, color: CGColor) {
            ctx.saveGState()
            ctx.setFillColor(color)
            ctx.fill(CGRect(x: x, y: pageHeight - topY - height, width: width, height: height))
            ctx.restoreGState()
        }

        for mOffset in 0..<monthCount {
            let ym = firstMonth.addingMonths(mOffset)
            let firstDay = utcCal.date(from: DateComponents(year: ym.year, month: ym.month, day: 1, hour: 12)) ?? Date()
            ctx.beginPDFPage(nil)

            // White page background
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            ctx.fill(mediaBox)

            drawText(monthFmt.string(from: firstDay), x: margin, topY: 46, font: titleFont, color: titleColor)
            drawText("\(settings.location.name)  •  Meeqat", x: margin, topY: 62, font: subtitleFont, color: subtitleColor)

            var y: CGFloat = 78
            fillTopRect(x: margin, topY: y, width: pageWidth - margin * 2, height: 22, color: headerBgColor)
            let headers = [dayLabel, hijriLabel] + PrayerType.dailyPrayers.map(prayerNameResolver)
            for (idx, label) in headers.enumerated() where idx < colX.count {
                drawText(label, x: colX[idx], topY: y + 15, font: headerFont, color: headerTextColor)
            }
            y += 22

            let rowHeight: CGFloat = 21
            for day in TimetableBuilder.days(for: ym, settings: settings, locale: locale) {
                if let heading = day.hijriHeading {
                    drawText(heading, x: colX[0], topY: y + 13, font: subtitleFont, color: subtitleColor)
                    y += 18
                }
                if day.date.day % 2 == 0 {
                    fillTopRect(x: margin, topY: y, width: pageWidth - margin * 2, height: rowHeight, color: altRowBgColor)
                }
                drawText(String(day.date.day), x: colX[0], topY: y + 15, font: rowFont, color: rowTextColor)
                drawText(String(day.hijri.day), x: colX[1], topY: y + 15, font: rowFont, color: rowTextColor)
                for (idx, prayer) in PrayerType.dailyPrayers.enumerated() {
                    drawText(timeFmt.string(from: day.times.time(for: prayer)), x: colX[idx + 2], topY: y + 15, font: rowFont, color: rowTextColor)
                }
                ctx.saveGState()
                ctx.setStrokeColor(lineColor)
                ctx.setLineWidth(0.5)
                let lineY = pageHeight - (y + rowHeight)
                ctx.move(to: CGPoint(x: margin, y: lineY))
                ctx.addLine(to: CGPoint(x: pageWidth - margin, y: lineY))
                ctx.strokePath()
                ctx.restoreGState()
                y += rowHeight
            }
            ctx.endPDFPage()
        }
        ctx.closePDF()
    }
}
