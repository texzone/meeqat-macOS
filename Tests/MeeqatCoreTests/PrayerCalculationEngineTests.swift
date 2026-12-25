import Foundation
@testable import MeeqatCore
import Testing

@Suite("Prayer Calculation Engine")
struct PrayerCalculationEngineTests {
    @Test func all14MethodsProduceOrderedPrayerTimes() {
        let date = CalendarDate(year: 2026, month: 6, day: 15)
        let tz = TimeZone(identifier: "America/New_York")!
        for method in CalculationMethodOption.allCases {
            let times = PrayerCalculationEngine.calculateDay(
                date: date,
                latitude: 40.7128,
                longitude: -74.0060,
                timeZone: tz,
                method: method,
                madhab: .shafi,
                highLatitudeRule: .middleOfTheNight
            )
            #expect(times.fajr < times.sunrise, "\(method) fajr < sunrise")
            #expect(times.sunrise < times.dhuhr, "\(method) sunrise < dhuhr")
            #expect(times.dhuhr < times.asr, "\(method) dhuhr < asr")
            #expect(times.asr < times.maghrib, "\(method) asr < maghrib")
            #expect(times.maghrib < times.isha, "\(method) maghrib < isha")
        }
    }

    @Test func hanafiAsrIsLaterThanShafiAsr() {
        let date = CalendarDate(year: 2026, month: 4, day: 10)
        let tz = TimeZone(identifier: "America/Chicago")!
        let shafi = PrayerCalculationEngine.calculateDay(
            date: date, latitude: 41.8781, longitude: -87.6298, timeZone: tz,
            method: .northAmerica, madhab: .shafi, highLatitudeRule: .middleOfTheNight
        )
        let hanafi = PrayerCalculationEngine.calculateDay(
            date: date, latitude: 41.8781, longitude: -87.6298, timeZone: tz,
            method: .northAmerica, madhab: .hanafi, highLatitudeRule: .middleOfTheNight
        )
        #expect(hanafi.asr > shafi.asr)
        let diffMinutes = Int(hanafi.asr.timeIntervalSince(shafi.asr) / 60.0)
        #expect((30...90).contains(diffMinutes))
    }

    @Test func jordanMethodAddsFiveMinutesToMaghribOverMwl() {
        let date = CalendarDate(year: 2026, month: 5, day: 1)
        let tz = TimeZone(identifier: "Asia/Amman")!
        let mwl = PrayerCalculationEngine.calculateDay(
            date: date, latitude: 31.9539, longitude: 35.9106, timeZone: tz,
            method: .muslimWorldLeague, madhab: .shafi, highLatitudeRule: .middleOfTheNight
        )
        let jordan = PrayerCalculationEngine.calculateDay(
            date: date, latitude: 31.9539, longitude: 35.9106, timeZone: tz,
            method: .jordan, madhab: .shafi, highLatitudeRule: .middleOfTheNight
        )
        #expect(Int(jordan.maghrib.timeIntervalSince(mwl.maghrib) / 60.0) == 5)
    }

    @Test func edmontonSummerIshaIsFixed75MinutesAfterMaghrib() {
        let date = CalendarDate(year: 2026, month: 6, day: 21)
        let tz = TimeZone(identifier: "America/Edmonton")!
        let times = PrayerCalculationEngine.calculateDay(
            date: date, latitude: 53.5461, longitude: -113.4938, timeZone: tz,
            method: .edmonton, madhab: .shafi, highLatitudeRule: .middleOfTheNight
        )
        #expect(Int(times.isha.timeIntervalSince(times.maghrib) / 60.0) == 75)
    }

    @Test func ummAlQuraRamadanAdds30MinutesToIsha() {
        let tz = TimeZone(identifier: "Asia/Riyadh")!
        let ramadanDate = CalendarDate(year: 2026, month: 3, day: 1)
        let normalDate = CalendarDate(year: 2026, month: 5, day: 1)
        let ramadanTimes = PrayerCalculationEngine.calculateDay(
            date: ramadanDate, latitude: 21.4225, longitude: 39.8262, timeZone: tz,
            method: .ummAlQura, madhab: .shafi, highLatitudeRule: .middleOfTheNight
        )
        let normalTimes = PrayerCalculationEngine.calculateDay(
            date: normalDate, latitude: 21.4225, longitude: 39.8262, timeZone: tz,
            method: .ummAlQura, madhab: .shafi, highLatitudeRule: .middleOfTheNight
        )
        #expect(Int(ramadanTimes.isha.timeIntervalSince(ramadanTimes.maghrib) / 60.0) == 120)
        #expect(Int(normalTimes.isha.timeIntervalSince(normalTimes.maghrib) / 60.0) == 90)
    }

    @Test func recommendedMethodMapsCountriesAndEdmontonRadius() {
        #expect(CalculationMethodOption.recommendedFor(isoCountryCode: "JO") == .jordan)
        #expect(CalculationMethodOption.recommendedFor(isoCountryCode: "CA", latitude: 53.5461, longitude: -113.4938) == .edmonton)
        #expect(CalculationMethodOption.recommendedFor(isoCountryCode: "CA", latitude: 43.6532, longitude: -79.3832) == .northAmerica)
        #expect(CalculationMethodOption.recommendedFor(isoCountryCode: "SA") == .ummAlQura)
        #expect(CalculationMethodOption.recommendedFor(isoCountryCode: "TR") == .turkey)
        #expect(CalculationMethodOption.recommendedFor(isoCountryCode: "PK") == .karachi)
        #expect(CalculationMethodOption.recommendedFor(isoCountryCode: "EG") == .egyptian)
        #expect(CalculationMethodOption.recommendedFor(isoCountryCode: "GB") == .muslimWorldLeague)
    }

    @Test func activePrayerResolvesPostMidnightBeforeFajrAsYesterdayIshaAndQiyam() {
        let tz = TimeZone(identifier: "America/Los_Angeles")!
        let today = CalendarDate(year: 2026, month: 10, day: 15)
        let y = PrayerCalculationEngine.calculateDay(date: today.addingDays(-1), latitude: 37.323, longitude: -122.032, timeZone: tz, method: .northAmerica, madhab: .shafi, highLatitudeRule: .middleOfTheNight)
        let t = PrayerCalculationEngine.calculateDay(date: today, latitude: 37.323, longitude: -122.032, timeZone: tz, method: .northAmerica, madhab: .shafi, highLatitudeRule: .middleOfTheNight)
        let tm = PrayerCalculationEngine.calculateDay(date: today.addingDays(1), latitude: 37.323, longitude: -122.032, timeZone: tz, method: .northAmerica, madhab: .shafi, highLatitudeRule: .middleOfTheNight)

        let twoAm = today.date(hour: 2, minute: 0, in: tz)
        let snap = PrayerCalculationEngine.resolveActivePrayer(now: twoAm, yesterday: y, today: t, tomorrow: tm)
        #expect(snap.currentPrayer == .isha)
        #expect(snap.currentPrayerStart == y.isha)
        #expect(snap.nextPrayer == .fajr)
        #expect(snap.nextPrayerStart == t.fajr)
        #expect((0.0...1.0).contains(snap.progress))

        let qiyamNow = y.lastThirdOfTheNight.addingTimeInterval(60)
        let qiyamSnap = PrayerCalculationEngine.resolveActivePrayer(now: qiyamNow, yesterday: y, today: t, tomorrow: tm)
        let visual = PrayerCalculationEngine.displayWindow(active: qiyamSnap, night: y, now: qiyamNow)
        #expect(visual.currentPrayer == .qiyam)
        #expect(visual.nextPrayer == .fajr)
    }

    @Test func qiblaBearingSunCalcAndHijriValues() {
        let nyQibla = PrayerCalculationEngine.qiblaDirection(latitude: 40.7128, longitude: -74.0060)
        #expect(abs(nyQibla - 58.5) < 0.5)
        let nyDist = CalculationMethodOption.distanceToMakkahKm(lat: 40.7128, lon: -74.0060)
        #expect(abs(nyDist - 10300) < 250)

        let formatter = ISO8601DateFormatter()
        let ref = formatter.date(from: "2026-12-17T12:00:00Z")!
        let illum = SunCalc.getMoonIllumination(at: ref)
        #expect((0.0...1.0).contains(illum.fraction))
        #expect((0.0...1.0).contains(illum.phase))

        let date = CalendarDate(year: 2026, month: 12, day: 17)
        for mode in HijriCalendarMode.allCases {
            let ymd = HijriCalendarEngine.toHijri(gregorianDate: date, mode: mode, dayOffset: 0)
            #expect((1445...1450).contains(ymd.year))
            #expect((1...12).contains(ymd.month))
            #expect((1...30).contains(ymd.day))
            #expect(!HijriCalendarEngine.formatHijri(gregorianDate: date, config: HijriConfig(mode: mode, dayOffset: 0)).isEmpty)
        }
    }
}
