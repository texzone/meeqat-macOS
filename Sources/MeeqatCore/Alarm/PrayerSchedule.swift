import Foundation

/// Single consistent prayer snapshot for widgets, menu bar, and desktop wallpaper.
public struct PrayerSchedule: Sendable {
    public let settings: AppSettings
    public let now: Date
    public let timeZone: TimeZone
    public let yesterday: DailyPrayerTimes
    public let today: DailyPrayerTimes
    public let tomorrow: DailyPrayerTimes
    public let active: ActivePrayerSnapshot
    public let scenePeriod: PrayerType
    public let sceneRefreshAt: Date?
    public let starts: [PrayerType: Date]
    public let upcoming: PrayerType
    public let prayerSlot: Int64
    public let refreshAt: Date

    public init(settings: AppSettings, now: Date) {
        self.settings = settings
        self.now = now
        let zone = settings.location.timeZone
        self.timeZone = zone
        let date = CalendarDate.today(in: zone, now: now)
        let yesterday = PrayerCalculationEngine.calculateDay(date: date.addingDays(-1), settings: settings)
        let today = PrayerCalculationEngine.calculateDay(date: date, settings: settings)
        let tomorrow = PrayerCalculationEngine.calculateDay(date: date.addingDays(1), settings: settings)
        let dayAfter = PrayerCalculationEngine.calculateDay(date: date.addingDays(2), settings: settings)
        let active = PrayerCalculationEngine.resolveActivePrayer(now: now, yesterday: yesterday, today: today, tomorrow: tomorrow)

        self.yesterday = yesterday
        self.today = today
        self.tomorrow = tomorrow
        self.active = active

        let night = now < today.fajr ? yesterday : today
        if active.currentPrayer == .isha && night.lastThirdOfTheNight >= active.currentPrayerStart && now >= night.lastThirdOfTheNight {
            self.scenePeriod = .qiyam
        } else {
            self.scenePeriod = active.currentPrayer
        }
        if active.currentPrayer == .isha && night.lastThirdOfTheNight > now && night.lastThirdOfTheNight < active.nextPrayerStart {
            self.sceneRefreshAt = night.lastThirdOfTheNight
        } else {
            self.sceneRefreshAt = nil
        }

        let days = [yesterday, today, tomorrow]
        var startsMap: [PrayerType: Date] = [:]
        for prayer in PrayerType.obligatoryPrayers {
            if let found = days.first(where: { $0.time(for: prayer) > now }) {
                startsMap[prayer] = found.time(for: prayer)
            } else {
                startsMap[prayer] = dayAfter.time(for: prayer)
            }
        }
        self.starts = startsMap
        let upcomingPrayer = startsMap.min(by: { $0.value < $1.value })?.key ?? .fajr
        self.upcoming = upcomingPrayer

        let upcomingTime = startsMap[upcomingPrayer]!
        let upcomingDay = days.first(where: { $0.time(for: upcomingPrayer) == upcomingTime }) ?? dayAfter
        let prayerIndex = Int64(PrayerType.obligatoryPrayers.firstIndex(of: upcomingPrayer) ?? 0)
        self.prayerSlot = upcomingDay.localDate.epochDay * Int64(PrayerType.obligatoryPrayers.count) + prayerIndex

        var candidates: [Date] = Array(startsMap.values)
        candidates.append(active.nextPrayerStart)
        candidates.append(tomorrow.localDate.startOfDay(in: zone))
        self.refreshAt = candidates.filter { $0 > now }.min() ?? now.addingTimeInterval(60)
    }
}
