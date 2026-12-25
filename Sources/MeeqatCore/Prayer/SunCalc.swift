import Foundation

/// Adapted from Vladimir Agafonkin's SunCalc (BSD 2-Clause License).
public enum SunCalc {
    private static let daySeconds = 86_400.0
    private static let j1970 = 2_440_588.0
    private static let j2000 = 2_451_545.0
    private static let rad = Double.pi / 180.0
    private static let obliquity = rad * 23.4397

    public struct MoonIllumination: Hashable, Sendable {
        public let fraction: Double
        public let phase: Double
        public let angle: Double

        public var isWaxing: Bool { phase < 0.5 }
    }

    private static func toDays(_ date: Date) -> Double {
        (date.timeIntervalSince1970 / daySeconds) - 0.5 + j1970 - j2000
    }

    private static func rightAscension(_ l: Double, _ b: Double) -> Double {
        atan2(sin(l) * cos(obliquity) - tan(b) * sin(obliquity), cos(l))
    }

    private static func declination(_ l: Double, _ b: Double) -> Double {
        asin(sin(b) * cos(obliquity) + cos(b) * sin(obliquity) * sin(l))
    }

    private static func solarMeanAnomaly(_ d: Double) -> Double {
        rad * (357.5291 + 0.98560028 * d)
    }

    private static func eclipticLongitude(_ m: Double) -> Double {
        let c = rad * (1.9148 * sin(m) + 0.02 * sin(2 * m) + 0.0003 * sin(3 * m))
        let p = rad * 102.9372
        return m + c + p + Double.pi
    }

    private static func sunCoords(_ d: Double) -> (dec: Double, ra: Double) {
        let m = solarMeanAnomaly(d)
        let l = eclipticLongitude(m)
        return (declination(l, 0.0), rightAscension(l, 0.0))
    }

    private static func moonCoords(_ d: Double) -> (ra: Double, dec: Double, dist: Double) {
        let l = rad * (218.316 + 13.176396 * d)
        let m = rad * (134.963 + 13.064993 * d)
        let f = rad * (93.272 + 13.229350 * d)
        let lon = l + rad * 6.289 * sin(m)
        let lat = rad * 5.128 * sin(f)
        let dist = 385_001.0 - 20_905.0 * cos(m)
        return (rightAscension(lon, lat), declination(lon, lat), dist)
    }

    public static func getMoonIllumination(at date: Date = Date()) -> MoonIllumination {
        let d = toDays(date)
        let sun = sunCoords(d)
        let moon = moonCoords(d)
        let sDist = 149_598_000.0
        let cosPhi = min(max(-1.0, sin(sun.dec) * sin(moon.dec) + cos(sun.dec) * cos(moon.dec) * cos(sun.ra - moon.ra)), 1.0)
        let phi = acos(cosPhi)
        let inc = atan2(sDist * sin(phi), moon.dist - sDist * cos(phi))
        let angle = atan2(
            cos(sun.dec) * sin(sun.ra - moon.ra),
            sin(sun.dec) * cos(moon.dec) - cos(sun.dec) * sin(moon.dec) * cos(sun.ra - moon.ra)
        )
        let fraction = (1.0 + cos(inc)) / 2.0
        let phase = 0.5 + 0.5 * inc * (angle < 0.0 ? -1.0 : 1.0) / Double.pi
        return MoonIllumination(
            fraction: min(max(0.0, fraction), 1.0),
            phase: (phase.truncatingRemainder(dividingBy: 1.0) + 1.0).truncatingRemainder(dividingBy: 1.0),
            angle: angle
        )
    }
}
