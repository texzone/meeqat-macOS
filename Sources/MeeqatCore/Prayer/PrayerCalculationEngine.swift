import Foundation

public enum PrayerCalculationEngine {
    private static let fallbackLat = 37.3230
    private static let fallbackLon = -122.0322
    private static let edmontonSummerIshaMinutes = 75

    public static func calculateDay(
        date: CalendarDate,
        settings: AppSettings,
        locationOverride: LocationConfig? = nil
    ) -> DailyPrayerTimes {
        let loc = locationOverride ?? settings.location
        let adjustments = AdhanPrayerAdjustments(
            fajr: settings.adjustmentFor(.fajr),
            sunrise: settings.adjustmentFor(.sunrise),
            dhuhr: settings.adjustmentFor(.dhuhr),
            asr: settings.adjustmentFor(.asr),
            maghrib: settings.adjustmentFor(.maghrib),
            isha: settings.adjustmentFor(.isha)
        )
        return calculateDay(
            date: date,
            latitude: loc.latitude,
            longitude: loc.longitude,
            timeZone: loc.timeZone,
            method: settings.calculationMethod,
            madhab: settings.madhab,
            highLatitudeRule: settings.highLatitudeRule,
            adjustments: adjustments
        )
    }

    public static func calculateDay(
        date: CalendarDate,
        latitude: Double,
        longitude: Double,
        timeZone: TimeZone,
        method: CalculationMethodOption,
        madhab: MadhabOption,
        highLatitudeRule: HighLatitudeOption,
        adjustments: AdhanPrayerAdjustments = AdhanPrayerAdjustments()
    ) -> DailyPrayerTimes {
        let safeCoords = AdhanCoordinates(
            latitude: min(max(-90.0, latitude), 90.0),
            longitude: min(max(-180.0, longitude), 180.0)
        )
        if let result = computeForCoordinates(
            date: date,
            coordinates: safeCoords,
            timeZone: timeZone,
            method: method,
            madhab: madhab,
            highLatitudeRule: highLatitudeRule,
            adjustments: adjustments
        ) {
            return result
        }
        return computeForCoordinates(
            date: date,
            coordinates: AdhanCoordinates(latitude: fallbackLat, longitude: fallbackLon),
            timeZone: TimeZone(identifier: "America/Los_Angeles") ?? timeZone,
            method: method,
            madhab: madhab,
            highLatitudeRule: highLatitudeRule,
            adjustments: adjustments
        )!
    }

    private static func computeForCoordinates(
        date: CalendarDate,
        coordinates: AdhanCoordinates,
        timeZone: TimeZone,
        method: CalculationMethodOption,
        madhab: MadhabOption,
        highLatitudeRule: HighLatitudeOption,
        adjustments: AdhanPrayerAdjustments
    ) -> DailyPrayerTimes? {
        let params = buildParameters(
            date: date,
            coordinates: coordinates,
            method: method,
            madhab: madhab,
            highLatitudeRule: highLatitudeRule,
            userAdjustments: adjustments
        )
        let tomorrowDate = date.addingDays(1)
        let tomorrowParams = buildParameters(
            date: tomorrowDate,
            coordinates: coordinates,
            method: method,
            madhab: madhab,
            highLatitudeRule: highLatitudeRule,
            userAdjustments: adjustments
        )
        guard let pt = AdhanEngine.calculatePrayerTimes(coordinates: coordinates, date: date, parameters: params),
              let nextPt = AdhanEngine.calculatePrayerTimes(coordinates: coordinates, date: tomorrowDate, parameters: tomorrowParams)
        else { return nil }

        let sunnah = AdhanEngine.sunnahTimes(today: pt, tomorrow: nextPt)
        guard pt.fajr.timeIntervalSince1970 > 0,
              pt.sunrise.timeIntervalSince1970 > 0,
              pt.dhuhr.timeIntervalSince1970 > 0
        else { return nil }

        return DailyPrayerTimes(
            localDate: date,
            timeZone: timeZone,
            fajr: pt.fajr,
            sunrise: pt.sunrise,
            dhuhr: pt.dhuhr,
            asr: pt.asr,
            maghrib: pt.maghrib,
            isha: pt.isha,
            middleOfTheNight: sunnah.middleOfTheNight,
            lastThirdOfTheNight: sunnah.lastThirdOfTheNight
        )
    }

    public static func buildParameters(
        date: CalendarDate,
        coordinates: AdhanCoordinates,
        method: CalculationMethodOption,
        madhab: MadhabOption,
        highLatitudeRule: HighLatitudeOption,
        userAdjustments: AdhanPrayerAdjustments
    ) -> AdhanCalculationParameters {
        var params = AdhanCalculationParameters.baseParameters(for: method)
        params.madhab = madhab
        params.highLatitudeRule = highLatitudeRule
        params.adjustments = userAdjustments

        switch method {
        case .jordan:
            params.adjustments.maghrib += 5
        case .edmonton:
            params = applyEdmontonSeasonalRules(params: params, coordinates: coordinates, date: date)
        case .ummAlQura:
            let eveDate = date.addingDays(1)
            let hijri = HijriCalendarEngine.toHijri(gregorianDate: eveDate, mode: .ummAlQura, dayOffset: 0)
            if hijri.month == 9 {
                params.adjustments.isha += 30
            }
        default:
            break
        }
        return params
    }

    private static func applyEdmontonSeasonalRules(
        params: AdhanCalculationParameters,
        coordinates: AdhanCoordinates,
        date: CalendarDate
    ) -> AdhanCalculationParameters {
        let monthDay = date.month * 100 + date.day
        let year = date.year
        var plain = params
        plain.adjustments = AdhanPrayerAdjustments()
        plain.ishaInterval = 0

        func ishaGapMinutes(day: CalendarDate) -> Double? {
            guard let pt = AdhanEngine.calculatePrayerTimes(coordinates: coordinates, date: day, parameters: plain) else {
                return nil
            }
            return pt.isha.timeIntervalSince(pt.maghrib) / 60.0
        }

        func fajrFraction(coords: AdhanCoordinates, day: CalendarDate) -> Double? {
            guard let todayPt = AdhanEngine.calculatePrayerTimes(coordinates: coords, date: day, parameters: plain),
                  let prevPt = AdhanEngine.calculatePrayerTimes(coordinates: coords, date: day.addingDays(-1), parameters: plain)
            else { return nil }
            let nightSec = todayPt.sunrise.timeIntervalSince(prevPt.maghrib)
            guard nightSec > 0 else { return nil }
            return todayPt.sunrise.timeIntervalSince(todayPt.fajr) / nightSec
        }

        var updated = params
        if (421...820).contains(monthDay) {
            updated.ishaInterval = edmontonSummerIshaMinutes
        } else if (321...420).contains(monthDay) {
            let startDate = CalendarDate(year: year, month: 3, day: 20)
            let endDate = CalendarDate(year: year, month: 4, day: 21)
            if let startGap = ishaGapMinutes(day: startDate) {
                let span = Double(startDate.daysUntil(endDate))
                let elapsed = Double(startDate.daysUntil(date))
                if span > 0 {
                    updated.ishaInterval = Int((startGap + (Double(edmontonSummerIshaMinutes) - startGap) * (elapsed / span)).rounded())
                }
            }
        } else if (821...920).contains(monthDay) {
            let startDate = CalendarDate(year: year, month: 8, day: 21)
            let endDate = CalendarDate(year: year, month: 9, day: 21)
            if let endGap = ishaGapMinutes(day: endDate) {
                let span = Double(startDate.daysUntil(endDate))
                let elapsed = Double(startDate.daysUntil(date))
                if span > 0 {
                    updated.ishaInterval = Int((Double(edmontonSummerIshaMinutes) + (endGap - Double(edmontonSummerIshaMinutes)) * (elapsed / span)).rounded())
                }
            }
        }

        let fraction: Double?
        if (521...720).contains(monthDay) {
            fraction = fajrFraction(coords: AdhanCoordinates(latitude: 45.0, longitude: coordinates.longitude), day: date)
        } else if (421...520).contains(monthDay) {
            fraction = fajrFraction(coords: coordinates, day: CalendarDate(year: year, month: 4, day: 20))
        } else if (721...820).contains(monthDay) {
            fraction = fajrFraction(coords: coordinates, day: CalendarDate(year: year, month: 8, day: 21))
        } else {
            fraction = nil
        }

        if let fraction,
           let todayPt = AdhanEngine.calculatePrayerTimes(coordinates: coordinates, date: date, parameters: plain),
           let prevPt = AdhanEngine.calculatePrayerTimes(coordinates: coordinates, date: date.addingDays(-1), parameters: plain) {
            let nightSec = todayPt.sunrise.timeIntervalSince(prevPt.maghrib)
            if nightSec > 0 {
                let targetFajr = todayPt.sunrise.addingTimeInterval(-fraction * nightSec)
                let shiftMin = Int((targetFajr.timeIntervalSince(todayPt.fajr) / 60.0).rounded())
                updated.adjustments.fajr += shiftMin
            }
        }
        return updated
    }

    public static func qiblaDirection(latitude: Double, longitude: Double) -> Double {
        AdhanEngine.qiblaDirection(coordinates: AdhanCoordinates(latitude: latitude, longitude: longitude))
    }

    public static func resolveActivePrayer(
        now: Date,
        yesterday: DailyPrayerTimes,
        today: DailyPrayerTimes,
        tomorrow: DailyPrayerTimes
    ) -> ActivePrayerSnapshot {
        let currentPrayer: PrayerType
        let currentStart: Date
        let nextPrayer: PrayerType
        let nextStart: Date

        if now < today.fajr {
            if now < yesterday.isha && now >= yesterday.maghrib {
                currentPrayer = .maghrib
                currentStart = yesterday.maghrib
                nextPrayer = .isha
                nextStart = yesterday.isha
            } else {
                currentPrayer = .isha
                currentStart = yesterday.isha
                nextPrayer = .fajr
                nextStart = today.fajr
            }
        } else if now < today.sunrise {
            currentPrayer = .fajr
            currentStart = today.fajr
            nextPrayer = .sunrise
            nextStart = today.sunrise
        } else if now < today.dhuhr {
            currentPrayer = .sunrise
            currentStart = today.sunrise
            nextPrayer = .dhuhr
            nextStart = today.dhuhr
        } else if now < today.asr {
            currentPrayer = .dhuhr
            currentStart = today.dhuhr
            nextPrayer = .asr
            nextStart = today.asr
        } else if now < today.maghrib {
            currentPrayer = .asr
            currentStart = today.asr
            nextPrayer = .maghrib
            nextStart = today.maghrib
        } else if now < today.isha {
            currentPrayer = .maghrib
            currentStart = today.maghrib
            nextPrayer = .isha
            nextStart = today.isha
        } else {
            currentPrayer = .isha
            currentStart = today.isha
            nextPrayer = .fajr
            nextStart = tomorrow.fajr
        }

        let totalSec = max(0.001, nextStart.timeIntervalSince(currentStart))
        let elapsedSec = min(max(0.0, now.timeIntervalSince(currentStart)), totalSec)
        let progress = min(max(0.0, elapsedSec / totalSec), 1.0)

        return ActivePrayerSnapshot(
            currentPrayer: currentPrayer,
            currentPrayerStart: currentStart,
            nextPrayer: nextPrayer,
            nextPrayerStart: nextStart,
            progress: progress
        )
    }

    /// Qiyam is a visual period within Isha. Alarms and widgets still use the original prayer windows.
    public static func displayWindow(
        active: ActivePrayerSnapshot,
        night: DailyPrayerTimes,
        now: Date
    ) -> ActivePrayerSnapshot {
        let start = night.lastThirdOfTheNight
        guard active.currentPrayer == .isha,
              start >= active.currentPrayerStart,
              now >= start,
              now < active.nextPrayerStart
        else { return active }
        let duration = max(0.001, active.nextPrayerStart.timeIntervalSince(start))
        let progress = min(max(0.0, now.timeIntervalSince(start) / duration), 1.0)
        return ActivePrayerSnapshot(
            currentPrayer: .qiyam,
            currentPrayerStart: start,
            nextPrayer: active.nextPrayer,
            nextPrayerStart: active.nextPrayerStart,
            progress: progress
        )
    }
}
