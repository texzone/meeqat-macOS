import Foundation

/// Pure-Swift implementation of the Batoul Apps Adhan astronomical algorithms (MIT / Jean Meeus).
public struct AdhanCoordinates: Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct AdhanPrayerAdjustments: Hashable, Sendable {
    public var fajr: Int
    public var sunrise: Int
    public var dhuhr: Int
    public var asr: Int
    public var maghrib: Int
    public var isha: Int

    public init(fajr: Int = 0, sunrise: Int = 0, dhuhr: Int = 0, asr: Int = 0, maghrib: Int = 0, isha: Int = 0) {
        self.fajr = fajr
        self.sunrise = sunrise
        self.dhuhr = dhuhr
        self.asr = asr
        self.maghrib = maghrib
        self.isha = isha
    }
}

public enum AdhanRounding: Sendable {
    case nearest
    case up
    case none
}

public enum AdhanShafaq: Sendable {
    case general
    case ahmer
    case abyad
}

public struct AdhanCalculationParameters: Sendable {
    public var fajrAngle: Double
    public var ishaAngle: Double
    public var ishaInterval: Int
    public var madhab: MadhabOption
    public var highLatitudeRule: HighLatitudeOption
    public var adjustments: AdhanPrayerAdjustments
    public var methodAdjustments: AdhanPrayerAdjustments
    public var rounding: AdhanRounding
    public var shafaq: AdhanShafaq
    public var isMoonsightingCommittee: Bool

    public init(
        fajrAngle: Double,
        ishaAngle: Double,
        ishaInterval: Int = 0,
        madhab: MadhabOption = .shafi,
        highLatitudeRule: HighLatitudeOption = .middleOfTheNight,
        adjustments: AdhanPrayerAdjustments = AdhanPrayerAdjustments(),
        methodAdjustments: AdhanPrayerAdjustments = AdhanPrayerAdjustments(),
        rounding: AdhanRounding = .nearest,
        shafaq: AdhanShafaq = .general,
        isMoonsightingCommittee: Bool = false
    ) {
        self.fajrAngle = fajrAngle
        self.ishaAngle = ishaAngle
        self.ishaInterval = ishaInterval
        self.madhab = madhab
        self.highLatitudeRule = highLatitudeRule
        self.adjustments = adjustments
        self.methodAdjustments = methodAdjustments
        self.rounding = rounding
        self.shafaq = shafaq
        self.isMoonsightingCommittee = isMoonsightingCommittee
    }

    public func nightPortions() -> (fajr: Double, isha: Double) {
        switch highLatitudeRule {
        case .middleOfTheNight:
            return (1.0 / 2.0, 1.0 / 2.0)
        case .seventhOfTheNight:
            return (1.0 / 7.0, 1.0 / 7.0)
        case .twilightAngle:
            return (fajrAngle / 60.0, ishaAngle / 60.0)
        }
    }

    public static func baseParameters(for method: CalculationMethodOption) -> AdhanCalculationParameters {
        switch method {
        case .muslimWorldLeague, .edmonton:
            return AdhanCalculationParameters(
                fajrAngle: 18.0, ishaAngle: 17.0,
                methodAdjustments: AdhanPrayerAdjustments(dhuhr: 1)
            )
        case .egyptian:
            return AdhanCalculationParameters(
                fajrAngle: 19.5, ishaAngle: 17.5,
                methodAdjustments: AdhanPrayerAdjustments(dhuhr: 1)
            )
        case .karachi:
            return AdhanCalculationParameters(
                fajrAngle: 18.0, ishaAngle: 18.0,
                methodAdjustments: AdhanPrayerAdjustments(dhuhr: 1)
            )
        case .ummAlQura:
            return AdhanCalculationParameters(
                fajrAngle: 18.5, ishaAngle: 0.0, ishaInterval: 90
            )
        case .dubai:
            return AdhanCalculationParameters(
                fajrAngle: 18.2, ishaAngle: 18.2,
                methodAdjustments: AdhanPrayerAdjustments(sunrise: -3, dhuhr: 3, asr: 3, maghrib: 3)
            )
        case .moonsightingCommittee:
            return AdhanCalculationParameters(
                fajrAngle: 18.0, ishaAngle: 18.0,
                methodAdjustments: AdhanPrayerAdjustments(dhuhr: 5, maghrib: 3),
                shafaq: .general,
                isMoonsightingCommittee: true
            )
        case .northAmerica:
            return AdhanCalculationParameters(
                fajrAngle: 15.0, ishaAngle: 15.0,
                methodAdjustments: AdhanPrayerAdjustments(dhuhr: 1)
            )
        case .kuwait:
            return AdhanCalculationParameters(fajrAngle: 18.0, ishaAngle: 17.5)
        case .qatar:
            return AdhanCalculationParameters(fajrAngle: 18.0, ishaAngle: 0.0, ishaInterval: 90)
        case .singapore:
            return AdhanCalculationParameters(
                fajrAngle: 20.0, ishaAngle: 18.0,
                methodAdjustments: AdhanPrayerAdjustments(dhuhr: 1),
                rounding: .up
            )
        case .tehran:
            return AdhanCalculationParameters(fajrAngle: 17.7, ishaAngle: 14.0)
        case .turkey:
            return AdhanCalculationParameters(
                fajrAngle: 18.0, ishaAngle: 17.0,
                methodAdjustments: AdhanPrayerAdjustments(sunrise: -7, dhuhr: 5, asr: 4, maghrib: 7)
            )
        case .jordan:
            return AdhanCalculationParameters(
                fajrAngle: 18.0, ishaAngle: 18.0,
                methodAdjustments: AdhanPrayerAdjustments(dhuhr: 1)
            )
        }
    }
}

public struct AdhanPrayerTimesResult: Sendable {
    public let fajr: Date
    public let sunrise: Date
    public let dhuhr: Date
    public let asr: Date
    public let maghrib: Date
    public let isha: Date
}

public enum AdhanEngine {
    private static let degToRad = Double.pi / 180.0
    private static let radToDeg = 180.0 / Double.pi

    private static func toRadians(_ deg: Double) -> Double { deg * degToRad }
    private static func toDegrees(_ rad: Double) -> Double { rad * radToDeg }

    private static func unwindAngle(_ angle: Double) -> Double {
        normalizeToScale(angle, max: 360.0)
    }

    private static func normalizeToScale(_ num: Double, max: Double) -> Double {
        num - (max * floor(num / max))
    }

    private static func quadrantShiftAngle(_ angle: Double) -> Double {
        if angle >= -180.0 && angle <= 180.0 { return angle }
        return angle - (360.0 * (angle / 360.0).rounded())
    }

    // MARK: - Julian Day & Solar Coordinates (Jean Meeus)

    private static func julianDay(year: Int, month: Int, day: Int, hours: Double = 0.0) -> Double {
        let Y = month > 2 ? year : year - 1
        let M = month > 2 ? month : month + 12
        let D = Double(day) + hours / 24.0
        let A = Y / 100
        let B = 2 - A + (A / 4)
        let i0 = Int(365.25 * Double(Y + 4716))
        let i1 = Int(30.6001 * Double(M + 1))
        return Double(i0) + Double(i1) + D + Double(B) - 1524.5
    }

    private static func julianCentury(_ jd: Double) -> Double {
        (jd - 2451545.0) / 36525.0
    }

    private struct SolarCoordinates {
        let declination: Double
        let rightAscension: Double
        let apparentSiderealTime: Double

        init(julianDay: Double) {
            let T = julianCentury(julianDay)
            let L0 = unwindAngle(280.4664567 + 36000.76983 * T + 0.0003032 * T * T)
            let Lp = unwindAngle(218.3165 + 481267.8813 * T)
            let omega = unwindAngle(125.04452 - 1934.136261 * T)
            let M = unwindAngle(357.52911 + 35999.05029 * T - 0.0001537 * T * T)
            let C = (1.914602 - 0.004817 * T - 0.000014 * T * T) * sin(toRadians(M))
                + (0.019993 - 0.000101 * T) * sin(toRadians(2.0 * M))
                + 0.000289 * sin(toRadians(3.0 * M))
            let trueLong = unwindAngle(L0 + C)
            let lambda = unwindAngle(trueLong - 0.00569 - 0.00478 * sin(toRadians(omega)))

            let epsilon0 = 23.0 + (26.0 + ((21.448 - T * (46.8150 + T * (0.00059 - T * 0.001813))) / 60.0)) / 60.0
            let epsilonApp = epsilon0 + 0.00256 * cos(toRadians(omega))

            self.declination = toDegrees(asin(sin(toRadians(epsilonApp)) * sin(toRadians(lambda))))
            self.rightAscension = unwindAngle(toDegrees(atan2(cos(toRadians(epsilonApp)) * sin(toRadians(lambda)), cos(toRadians(lambda)))))

            let theta0 = unwindAngle(280.46061837 + 360.98564736629 * (julianDay - 2451545.0) + 0.000387933 * T * T - (T * T * T) / 38710000.0)
            let dPsi = (-17.2 / 3600.0) * sin(toRadians(omega))
                - (1.32 / 3600.0) * sin(toRadians(2.0 * L0))
                - (0.23 / 3600.0) * sin(toRadians(2.0 * Lp))
                + (0.21 / 3600.0) * sin(toRadians(2.0 * omega))
            let dEps = (9.2 / 3600.0) * cos(toRadians(omega))
                + (0.57 / 3600.0) * cos(toRadians(2.0 * L0))
                + (0.10 / 3600.0) * cos(toRadians(2.0 * Lp))
                - (0.09 / 3600.0) * cos(toRadians(2.0 * omega))
            self.apparentSiderealTime = theta0 + (dPsi * 3600.0 * cos(toRadians(epsilon0 + dEps))) / 3600.0
        }
    }

    private static func interpolate(_ y2: Double, _ y1: Double, _ y3: Double, _ n: Double) -> Double {
        let a = y2 - y1
        let b = y3 - y2
        let c = b - a
        return y2 + (n / 2.0) * (a + b + n * c)
    }

    private static func interpolateAngles(_ y2: Double, _ y1: Double, _ y3: Double, _ n: Double) -> Double {
        let a = unwindAngle(y2 - y1)
        let b = unwindAngle(y3 - y2)
        let c = b - a
        return y2 + (n / 2.0) * (a + b + n * c)
    }

    private static func approximateTransit(longitude: Double, siderealTime: Double, rightAscension: Double) -> Double {
        let Lw = longitude * -1.0
        return normalizeToScale((rightAscension + Lw - siderealTime) / 360.0, max: 1.0)
    }

    private static func correctedTransit(
        m0: Double,
        longitude: Double,
        siderealTime: Double,
        alpha2: Double,
        alpha1: Double,
        alpha3: Double
    ) -> Double {
        let Lw = longitude * -1.0
        let theta = unwindAngle(siderealTime + 360.985647 * m0)
        let alpha = unwindAngle(interpolateAngles(alpha2, alpha1, alpha3, m0))
        let H = quadrantShiftAngle(theta - Lw - alpha)
        let dm = H / -360.0
        return (m0 + dm) * 24.0
    }

    private static func correctedHourAngle(
        m0: Double,
        h0: Double,
        coordinates: AdhanCoordinates,
        afterTransit: Bool,
        siderealTime: Double,
        alpha2: Double,
        alpha1: Double,
        alpha3: Double,
        delta2: Double,
        delta1: Double,
        delta3: Double
    ) -> Double {
        let Lw = coordinates.longitude * -1.0
        let term1 = sin(toRadians(h0)) - sin(toRadians(coordinates.latitude)) * sin(toRadians(delta2))
        let term2 = cos(toRadians(coordinates.latitude)) * cos(toRadians(delta2))
        let cosH0 = term1 / term2
        if cosH0 < -1.0 || cosH0 > 1.0 { return .nan }
        let H0 = toDegrees(acos(cosH0))
        let m = afterTransit ? m0 + H0 / 360.0 : m0 - H0 / 360.0
        let theta = unwindAngle(siderealTime + 360.985647 * m)
        let alpha = unwindAngle(interpolateAngles(alpha2, alpha1, alpha3, m))
        let delta = interpolate(delta2, delta1, delta3, m)
        let H = theta - Lw - alpha
        let h = toDegrees(asin(
            sin(toRadians(coordinates.latitude)) * sin(toRadians(delta))
            + cos(toRadians(coordinates.latitude)) * cos(toRadians(delta)) * cos(toRadians(H))
        ))
        let dm = (h - h0) / (360.0 * cos(toRadians(delta)) * cos(toRadians(coordinates.latitude)) * sin(toRadians(H)))
        return (m + dm) * 24.0
    }

    private struct SolarTime {
        let observer: AdhanCoordinates
        let solar: SolarCoordinates
        let prevSolar: SolarCoordinates
        let nextSolar: SolarCoordinates
        let approxTransit: Double
        let transit: Double
        let sunrise: Double
        let sunset: Double

        init(date: CalendarDate, coordinates: AdhanCoordinates) {
            let jd = julianDay(year: date.year, month: date.month, day: date.day)
            let solar = SolarCoordinates(julianDay: jd)
            let prevSolar = SolarCoordinates(julianDay: jd - 1.0)
            let nextSolar = SolarCoordinates(julianDay: jd + 1.0)
            let approx = approximateTransit(longitude: coordinates.longitude, siderealTime: solar.apparentSiderealTime, rightAscension: solar.rightAscension)
            let solarAltitude = -50.0 / 60.0

            self.observer = coordinates
            self.solar = solar
            self.prevSolar = prevSolar
            self.nextSolar = nextSolar
            self.approxTransit = approx
            self.transit = correctedTransit(
                m0: approx, longitude: coordinates.longitude, siderealTime: solar.apparentSiderealTime,
                alpha2: solar.rightAscension, alpha1: prevSolar.rightAscension, alpha3: nextSolar.rightAscension
            )
            self.sunrise = correctedHourAngle(
                m0: approx, h0: solarAltitude, coordinates: coordinates, afterTransit: false,
                siderealTime: solar.apparentSiderealTime,
                alpha2: solar.rightAscension, alpha1: prevSolar.rightAscension, alpha3: nextSolar.rightAscension,
                delta2: solar.declination, delta1: prevSolar.declination, delta3: nextSolar.declination
            )
            self.sunset = correctedHourAngle(
                m0: approx, h0: solarAltitude, coordinates: coordinates, afterTransit: true,
                siderealTime: solar.apparentSiderealTime,
                alpha2: solar.rightAscension, alpha1: prevSolar.rightAscension, alpha3: nextSolar.rightAscension,
                delta2: solar.declination, delta1: prevSolar.declination, delta3: nextSolar.declination
            )
        }

        func hourAngle(angle: Double, afterTransit: Bool) -> Double {
            correctedHourAngle(
                m0: approxTransit, h0: angle, coordinates: observer, afterTransit: afterTransit,
                siderealTime: solar.apparentSiderealTime,
                alpha2: solar.rightAscension, alpha1: prevSolar.rightAscension, alpha3: nextSolar.rightAscension,
                delta2: solar.declination, delta1: prevSolar.declination, delta3: nextSolar.declination
            )
        }

        func afternoon(shadowLength: Double) -> Double {
            let tangent = abs(observer.latitude - solar.declination)
            let inverse = shadowLength + tan(toRadians(tangent))
            let angle = toDegrees(atan(1.0 / inverse))
            return hourAngle(angle: angle, afterTransit: true)
        }
    }

    private static func utcDate(date: CalendarDate, fractionalHours: Double) -> Date? {
        guard fractionalHours.isFinite else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        guard let midnight = cal.date(from: DateComponents(year: date.year, month: date.month, day: date.day, hour: 0, minute: 0, second: 0)) else {
            return nil
        }
        return midnight.addingTimeInterval(fractionalHours * 3600.0)
    }

    private static func roundedMinute(_ date: Date, rounding: AdhanRounding) -> Date {
        let t = date.timeIntervalSince1970
        let secs = floor(t)
        let rem = Int(secs.truncatingRemainder(dividingBy: 60.0) + 60.0) % 60
        switch rounding {
        case .none:
            return date
        case .nearest:
            let base = secs - Double(rem)
            return Date(timeIntervalSince1970: rem >= 30 ? base + 60.0 : base)
        case .up:
            let base = secs - Double(rem)
            return Date(timeIntervalSince1970: rem > 0 ? base + 60.0 : base)
        }
    }

    // MARK: - Moonsighting Committee Seasonal Twilight

    private static func daysSinceSolstice(dayOfYear: Int, year: Int, latitude: Double) -> Int {
        let northernOffset = 10
        let isLeap = (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0)
        let southernOffset = isLeap ? 173 : 172
        let daysInYear = isLeap ? 366 : 365
        if latitude >= 0 {
            var d = dayOfYear + northernOffset
            if d >= daysInYear { d -= daysInYear }
            return d
        } else {
            var d = dayOfYear - southernOffset
            if d < 0 { d += daysInYear }
            return d
        }
    }

    private static func seasonAdjustedMorningTwilight(latitude: Double, dayOfYear: Int, year: Int, sunrise: Date) -> Date {
        let a = 75.0 + (28.65 / 55.0) * abs(latitude)
        let b = 75.0 + (19.44 / 55.0) * abs(latitude)
        let c = 75.0 + (32.74 / 55.0) * abs(latitude)
        let d = 75.0 + (48.10 / 55.0) * abs(latitude)
        let dyy = Double(daysSinceSolstice(dayOfYear: dayOfYear, year: year, latitude: latitude))
        let adjustment: Double
        if dyy < 91 {
            adjustment = a + (b - a) / 91.0 * dyy
        } else if dyy < 137 {
            adjustment = b + (c - b) / 46.0 * (dyy - 91.0)
        } else if dyy < 183 {
            adjustment = c + (d - c) / 46.0 * (dyy - 137.0)
        } else if dyy < 229 {
            adjustment = d + (c - d) / 46.0 * (dyy - 183.0)
        } else if dyy < 275 {
            adjustment = c + (b - c) / 46.0 * (dyy - 229.0)
        } else {
            adjustment = b + (a - b) / 91.0 * (dyy - 275.0)
        }
        return sunrise.addingTimeInterval(-round(adjustment * 60.0))
    }

    private static func seasonAdjustedEveningTwilight(latitude: Double, dayOfYear: Int, year: Int, sunset: Date, shafaq: AdhanShafaq) -> Date {
        let a: Double, b: Double, c: Double, d: Double
        switch shafaq {
        case .ahmer:
            a = 62.0 + (17.4 / 55.0) * abs(latitude)
            b = 62.0 - (7.16 / 55.0) * abs(latitude)
            c = 62.0 + (5.12 / 55.0) * abs(latitude)
            d = 62.0 + (19.44 / 55.0) * abs(latitude)
        case .abyad:
            a = 75.0 + (25.6 / 55.0) * abs(latitude)
            b = 75.0 + (7.16 / 55.0) * abs(latitude)
            c = 75.0 + (36.84 / 55.0) * abs(latitude)
            d = 75.0 + (81.84 / 55.0) * abs(latitude)
        case .general:
            a = 75.0 + (25.6 / 55.0) * abs(latitude)
            b = 75.0 + (2.05 / 55.0) * abs(latitude)
            c = 75.0 - (9.21 / 55.0) * abs(latitude)
            d = 75.0 + (6.14 / 55.0) * abs(latitude)
        }
        let dyy = Double(daysSinceSolstice(dayOfYear: dayOfYear, year: year, latitude: latitude))
        let adjustment: Double
        if dyy < 91 {
            adjustment = a + (b - a) / 91.0 * dyy
        } else if dyy < 137 {
            adjustment = b + (c - b) / 46.0 * (dyy - 91.0)
        } else if dyy < 183 {
            adjustment = c + (d - c) / 46.0 * (dyy - 137.0)
        } else if dyy < 229 {
            adjustment = d + (c - d) / 46.0 * (dyy - 183.0)
        } else if dyy < 275 {
            adjustment = c + (b - c) / 46.0 * (dyy - 229.0)
        } else {
            adjustment = b + (a - b) / 91.0 * (dyy - 275.0)
        }
        return sunset.addingTimeInterval(round(adjustment * 60.0))
    }

    // MARK: - Prayer Times Calculation

    public static func calculatePrayerTimes(
        coordinates: AdhanCoordinates,
        date: CalendarDate,
        parameters: AdhanCalculationParameters
    ) -> AdhanPrayerTimesResult? {
        let solarTime = SolarTime(date: date, coordinates: coordinates)
        let tomorrowDate = date.addingDays(1)
        let tomorrowSolarTime = SolarTime(date: tomorrowDate, coordinates: coordinates)

        guard let transit = utcDate(date: date, fractionalHours: solarTime.transit),
              let sunrise = utcDate(date: date, fractionalHours: solarTime.sunrise),
              let sunset = utcDate(date: date, fractionalHours: solarTime.sunset),
              let tomorrowSunrise = utcDate(date: tomorrowDate, fractionalHours: tomorrowSolarTime.sunrise)
        else { return nil }

        let shadowLength: Double = parameters.madhab == .hanafi ? 2.0 : 1.0
        guard let asrTime = utcDate(date: date, fractionalHours: solarTime.afternoon(shadowLength: shadowLength)) else {
            return nil
        }

        let night = tomorrowSunrise.timeIntervalSince(sunset)
        guard night > 0 else { return nil }
        let portions = parameters.nightPortions()

        // Fajr
        let safeFajr: Date
        if parameters.isMoonsightingCommittee && abs(coordinates.latitude) < 55.0 {
            safeFajr = seasonAdjustedMorningTwilight(latitude: coordinates.latitude, dayOfYear: date.dayOfYear, year: date.year, sunrise: sunrise)
        } else {
            safeFajr = sunrise.addingTimeInterval(-portions.fajr * night)
        }

        var fajrTime: Date
        if parameters.isMoonsightingCommittee && abs(coordinates.latitude) < 55.0 {
            fajrTime = safeFajr
        } else if let computed = utcDate(date: date, fractionalHours: solarTime.hourAngle(angle: -parameters.fajrAngle, afterTransit: false)),
                  computed >= safeFajr {
            fajrTime = computed
        } else {
            fajrTime = safeFajr
        }

        // Isha
        var ishaTime: Date
        if parameters.ishaInterval > 0 {
            ishaTime = sunset.addingTimeInterval(Double(parameters.ishaInterval) * 60.0)
        } else {
            let safeIsha: Date
            if parameters.isMoonsightingCommittee && abs(coordinates.latitude) < 55.0 {
                safeIsha = seasonAdjustedEveningTwilight(latitude: coordinates.latitude, dayOfYear: date.dayOfYear, year: date.year, sunset: sunset, shafaq: parameters.shafaq)
            } else {
                safeIsha = sunset.addingTimeInterval(portions.isha * night)
            }

            if parameters.isMoonsightingCommittee && abs(coordinates.latitude) < 55.0 {
                ishaTime = safeIsha
            } else if let computed = utcDate(date: date, fractionalHours: solarTime.hourAngle(angle: -parameters.ishaAngle, afterTransit: true)),
                      computed <= safeIsha {
                ishaTime = computed
            } else {
                ishaTime = safeIsha
            }
        }

        // Apply adjustments (user + method) and rounding
        let fajrAdj = Double(parameters.adjustments.fajr + parameters.methodAdjustments.fajr) * 60.0
        let sunriseAdj = Double(parameters.adjustments.sunrise + parameters.methodAdjustments.sunrise) * 60.0
        let dhuhrAdj = Double(parameters.adjustments.dhuhr + parameters.methodAdjustments.dhuhr) * 60.0
        let asrAdj = Double(parameters.adjustments.asr + parameters.methodAdjustments.asr) * 60.0
        let maghribAdj = Double(parameters.adjustments.maghrib + parameters.methodAdjustments.maghrib) * 60.0
        let ishaAdj = Double(parameters.adjustments.isha + parameters.methodAdjustments.isha) * 60.0

        fajrTime = roundedMinute(fajrTime.addingTimeInterval(fajrAdj), rounding: parameters.rounding)
        let finalSunrise = roundedMinute(sunrise.addingTimeInterval(sunriseAdj), rounding: parameters.rounding)
        let finalDhuhr = roundedMinute(transit.addingTimeInterval(dhuhrAdj), rounding: parameters.rounding)
        let finalAsr = roundedMinute(asrTime.addingTimeInterval(asrAdj), rounding: parameters.rounding)
        let finalMaghrib = roundedMinute(sunset.addingTimeInterval(maghribAdj), rounding: parameters.rounding)
        ishaTime = roundedMinute(ishaTime.addingTimeInterval(ishaAdj), rounding: parameters.rounding)

        return AdhanPrayerTimesResult(
            fajr: fajrTime,
            sunrise: finalSunrise,
            dhuhr: finalDhuhr,
            asr: finalAsr,
            maghrib: finalMaghrib,
            isha: ishaTime
        )
    }

    public static func sunnahTimes(
        today: AdhanPrayerTimesResult,
        tomorrow: AdhanPrayerTimesResult
    ) -> (middleOfTheNight: Date, lastThirdOfTheNight: Date) {
        let nightDuration = tomorrow.fajr.timeIntervalSince(today.maghrib)
        let middle = roundedMinute(today.maghrib.addingTimeInterval(floor(nightDuration / 2.0)), rounding: .nearest)
        let lastThird = roundedMinute(today.maghrib.addingTimeInterval(floor(nightDuration * (2.0 / 3.0))), rounding: .nearest)
        return (middle, lastThird)
    }

    public static func qiblaDirection(coordinates: AdhanCoordinates) -> Double {
        let makkahLat = toRadians(21.4225241)
        let makkahLon = toRadians(39.8261818)
        let lat = toRadians(coordinates.latitude)
        let lon = toRadians(coordinates.longitude)
        let term1 = sin(makkahLon - lon)
        let term2 = cos(lat) * tan(makkahLat)
        let term3 = sin(lat) * cos(makkahLon - lon)
        let angle = atan2(term1, term2 - term3)
        return unwindAngle(toDegrees(angle))
    }
}
