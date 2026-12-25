import MeeqatCore
import SwiftUI

struct TodayView: View {
    @EnvironmentObject var store: MeeqatStore
    @State private var selectedDayOffset: Int = 0
    @State private var showHijriSheet: Bool = false

    var body: some View {
        let tz = store.settings.location.timeZone
        let today = CalendarDate.today(in: tz, now: store.now)
        let selectedDate = today.addingDays(selectedDayOffset)
        let yesterdayTimes = PrayerCalculationEngine.calculateDay(date: today.addingDays(-1), settings: store.settings)
        let todayTimes = PrayerCalculationEngine.calculateDay(date: today, settings: store.settings)
        let tomorrowTimes = PrayerCalculationEngine.calculateDay(date: today.addingDays(1), settings: store.settings)
        let browsedTimes = selectedDayOffset == 0 ? todayTimes : PrayerCalculationEngine.calculateDay(date: selectedDate, settings: store.settings)

        let isPostMidnight = store.now < todayTimes.fajr
        let night = isPostMidnight ? yesterdayTimes : todayTimes
        let rawActive = PrayerCalculationEngine.resolveActivePrayer(now: store.now, yesterday: yesterdayTimes, today: todayTimes, tomorrow: tomorrowTimes)
        let active = PrayerCalculationEngine.displayWindow(active: rawActive, night: night, now: store.now)

        let activeWindowAlarms: [ResolvedAlarmOccurrence] = {
            guard store.settings.alarmsMasterEnabled else { return [] }
            let winDay = isPostMidnight ? yesterdayTimes : todayTimes
            let winNext = isPostMidnight ? todayTimes : tomorrowTimes
            return store.effectiveAlarmRules
                .filter { $0.enabled && $0.prayer == active.currentPrayer && store.settings.skippedAlarmDates[$0.id] != winDay.localDate }
                .map {
                    PrayerAlarmCalculator.evaluateForDay(
                        rule: $0, dayTimes: winDay, nextDayTimes: winNext,
                        ishaEndMode: store.settings.ishaWindowEndMode, timeZone: tz
                    )
                }
                .filter { WeekdayMask.isEnabled($0.rule.weekdayMask, date: $0.ringLocalDate) }
        }()

        let remSec = max(0, Int(active.nextPrayerStart.timeIntervalSince(store.now)))
        let countdownText = FormattingHelpers.formatCountdown(remSec)
        let activePrayerLabel = store.prayerName(active.currentPrayer)
        let nextPrayerLabel = store.prayerName(active.nextPrayer)
        let hijriText = HijriCalendarEngine.formatHijri(gregorianDate: selectedDate, config: store.settings.hijri, locale: store.locale)
        let gregorianShort = HijriCalendarEngine.formatShortGregorian(date: selectedDate, locale: store.locale)

        GeometryReader { geo in
            let wide = geo.size.width >= 900
            Group {
                if wide {
                    HStack(spacing: 0) {
                        // Left atmospheric scene face (Lakeside or Architecture)
                        sceneFacePane(
                            period: active.currentPrayer,
                            startTime: FormattingHelpers.formatTime(active.currentPrayerStart, timeZone: tz, locale: store.locale),
                            countdown: store.tf("prayer_countdown", nextPrayerLabel, countdownText),
                            day: todayTimes,
                            night: night,
                            gregorian: gregorianShort,
                            hijri: hijriText,
                            tz: tz
                        )
                        .frame(width: min(440, geo.size.width * 0.44))

                        Divider().overlay(MeeqatColors.subtleBorder)

                        // Right rich schedule & Living Sky hero
                        scheduleDetailsPane(
                            todayTimes: todayTimes,
                            browsedTimes: browsedTimes,
                            night: night,
                            active: active,
                            activePrayerLabel: activePrayerLabel,
                            nextPrayerLabel: nextPrayerLabel,
                            countdownText: countdownText,
                            hijriText: hijriText,
                            gregorianShort: gregorianShort,
                            activeWindowAlarms: activeWindowAlarms,
                            tz: tz
                        )
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            sceneFacePane(
                                period: active.currentPrayer,
                                startTime: FormattingHelpers.formatTime(active.currentPrayerStart, timeZone: tz, locale: store.locale),
                                countdown: store.tf("prayer_countdown", nextPrayerLabel, countdownText),
                                day: todayTimes,
                                night: night,
                                gregorian: gregorianShort,
                                hijri: hijriText,
                                tz: tz
                            )
                            .frame(minHeight: 420)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .padding(.horizontal, 18)
                            .padding(.top, 12)

                            scheduleDetailsContent(
                                todayTimes: todayTimes,
                                browsedTimes: browsedTimes,
                                night: night,
                                active: active,
                                activePrayerLabel: activePrayerLabel,
                                nextPrayerLabel: nextPrayerLabel,
                                countdownText: countdownText,
                                hijriText: hijriText,
                                gregorianShort: gregorianShort,
                                activeWindowAlarms: activeWindowAlarms,
                                tz: tz
                            )
                            .padding(.horizontal, 18)
                            .padding(.bottom, 24)
                        }
                    }
                }
            }
        }
        .background(MeeqatColors.obsidianDeep)
        .sheet(isPresented: $showHijriSheet) {
            HijriSheetView(referenceDate: selectedDate) {
                showHijriSheet = false
            }
            .environmentObject(store)
        }
    }

    private func sceneFacePane(
        period: PrayerType,
        startTime: String,
        countdown: String,
        day: DailyPrayerTimes,
        night: DailyPrayerTimes,
        gregorian: String,
        hijri: String,
        tz: TimeZone
    ) -> some View {
        let visualPeriod = store.settings.dynamicSkyTheme ? period : .isha
        let theme = store.settings.todayTheme
        let ink = SceneImageCache.sceneInk(theme: theme, prayer: visualPeriod)
        let skyTint = theme.isBrightSky(for: visualPeriod) ? Color(hex: 0xFFEBCF) : MeeqatColors.obsidianDeep
        let title = store.prayerName(period)

        return ZStack {
            if let nsImg = SceneImageCache.image(theme: theme, prayer: visualPeriod) {
                Image(nsImage: nsImg)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            } else {
                MeeqatColors.obsidianCard
            }

            LinearGradient(
                stops: [
                    .init(color: MeeqatColors.obsidianDeep.opacity(0.42), location: 0.0),
                    .init(color: skyTint.opacity(0.26), location: 0.22),
                    .init(color: .clear, location: 0.42),
                    .init(color: MeeqatColors.obsidianDeep.opacity(0.68), location: 0.62),
                    .init(color: MeeqatColors.obsidianDeep.opacity(0.88), location: 1.0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(spacing: 14) {
                // Header
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Button {
                            showHijriSheet = true
                        } label: {
                            Text(store.t("app_name"))
                                .font(MeeqatFonts.displaySerif(30))
                                .foregroundStyle(ink)
                        }
                        .buttonStyle(.plain)

                        Button {
                            store.showingLocationSheet = true
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "location.fill")
                                    .font(.system(size: 12))
                                Text(store.locationLabel(store.settings.location))
                                    .font(MeeqatFonts.titleMedium(14))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(ink)
                        }
                        .buttonStyle(.plain)

                        Button {
                            showHijriSheet = true
                        } label: {
                            Text("\(gregorian)  ·  \(hijri)")
                                .font(MeeqatFonts.labelSmall(11.5))
                                .foregroundStyle(ink.opacity(0.9))
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()

                    HStack(spacing: 8) {
                        if store.isAthanPlaying {
                            Button {
                                store.stopPlayingAthan()
                            } label: {
                                Image(systemName: "stop.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundStyle(MeeqatColors.coralAlert)
                            }
                            .buttonStyle(.plain)
                            .help(store.t("stop_audio"))
                        }
                        Button {
                            store.selectedTab = .timetable
                        } label: {
                            Image(systemName: "calendar")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(ink)
                        }
                        .buttonStyle(.plain)
                        .help(store.t("timetable_title"))
                    }
                }

                // Auto Method Update Banner
                if let banner = store.settings.pendingMethodBanner {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(store.t("today_method")) (\(banner.countryCode))")
                            .font(MeeqatFonts.labelLarge(12.5))
                            .foregroundStyle(MeeqatColors.champagneGold)
                        Text("\(store.t(banner.oldMethod.labelKey)) → \(store.t(banner.newMethod.labelKey))")
                            .font(MeeqatFonts.labelSmall())
                            .foregroundStyle(MeeqatColors.mutedIvory)
                        HStack {
                            Spacer()
                            Button(store.t("undo")) { store.undoMethodUpdate() }
                                .buttonStyle(.plain)
                                .foregroundStyle(MeeqatColors.ivoryText)
                            Button(store.t("ok")) { store.acknowledgeMethodUpdate() }
                                .buttonStyle(.plain)
                                .foregroundStyle(MeeqatColors.champagneGold)
                                .fontWeight(.bold)
                        }
                        .font(MeeqatFonts.labelMedium())
                    }
                    .padding(12)
                    .meeqatCard(elevated: true, highlighted: true, radius: 14)
                }

                // Current Prayer Display
                VStack(spacing: 2) {
                    if title != period.arabicName {
                        Text(period.arabicName)
                            .font(MeeqatFonts.arabicCalligraphy(22))
                            .foregroundStyle(ink.opacity(0.92))
                    }
                    Text(title)
                        .font(MeeqatFonts.displaySerif(54))
                        .foregroundStyle(ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                    Text(startTime)
                        .font(MeeqatFonts.headlineSerif(26))
                        .foregroundStyle(ink)
                    Text(countdown)
                        .font(MeeqatFonts.titleMedium(14))
                        .foregroundStyle(ink.opacity(0.95))
                        .padding(.top, 2)
                }
                .padding(.top, 4)

                Spacer(minLength: 10)

                // Seven Times Overlay List
                if store.settings.showSevenTimes {
                    VStack(spacing: 4) {
                        ForEach(PrayerType.todayOrder) { p in
                            let current = period == p && (p == .qiyam || night.localDate == day.localDate)
                            let color = current ? Color(hex: 0xFFD67F) : MeeqatColors.ivoryText
                            let time = (p == .qiyam) ? night.lastThirdOfTheNight : day.time(for: p)
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(current ? color : .clear)
                                    .frame(width: 6, height: 6)
                                Image(systemName: prayerSystemIcon(p))
                                    .font(.system(size: 14))
                                    .foregroundStyle(color)
                                    .frame(width: 18)
                                Text(store.prayerName(p))
                                    .font(MeeqatFonts.headlineSerif(19))
                                    .fontWeight(current ? .bold : .semibold)
                                    .foregroundStyle(color)
                                Spacer()
                                Text(FormattingHelpers.formatTime(time, timeZone: tz, locale: store.locale))
                                    .font(MeeqatFonts.tabularTime(15))
                                    .foregroundStyle(color)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                } else {
                    VStack(spacing: 6) {
                        Text(countdown)
                            .font(MeeqatFonts.headlineSerif(22))
                            .foregroundStyle(MeeqatColors.ivoryText)
                        Text(store.t("all_prayer_times"))
                            .font(MeeqatFonts.labelSmall())
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }
                    .padding(.bottom, 8)
                }
            }
            .padding(22)
        }
    }

    private func scheduleDetailsPane(
        todayTimes: DailyPrayerTimes,
        browsedTimes: DailyPrayerTimes,
        night: DailyPrayerTimes,
        active: ActivePrayerSnapshot,
        activePrayerLabel: String,
        nextPrayerLabel: String,
        countdownText: String,
        hijriText: String,
        gregorianShort: String,
        activeWindowAlarms: [ResolvedAlarmOccurrence],
        tz: TimeZone
    ) -> some View {
        ScrollView {
            scheduleDetailsContent(
                todayTimes: todayTimes,
                browsedTimes: browsedTimes,
                night: night,
                active: active,
                activePrayerLabel: activePrayerLabel,
                nextPrayerLabel: nextPrayerLabel,
                countdownText: countdownText,
                hijriText: hijriText,
                gregorianShort: gregorianShort,
                activeWindowAlarms: activeWindowAlarms,
                tz: tz
            )
            .padding(22)
        }
    }

    private func scheduleDetailsContent(
        todayTimes: DailyPrayerTimes,
        browsedTimes: DailyPrayerTimes,
        night: DailyPrayerTimes,
        active: ActivePrayerSnapshot,
        activePrayerLabel: String,
        nextPrayerLabel: String,
        countdownText: String,
        hijriText: String,
        gregorianShort: String,
        activeWindowAlarms: [ResolvedAlarmOccurrence],
        tz: TimeZone
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            LivingSkyHeroView(
                active: active,
                activePrayerLabel: activePrayerLabel,
                nextPrayerLabel: nextPrayerLabel,
                countdownText: countdownText,
                hijriDateText: hijriText,
                gregorianDateText: gregorianShort,
                activeWindowAlarms: activeWindowAlarms,
                onHijriPillClick: { showHijriSheet = true },
                onAlarmBarClick: { store.selectedTab = .alarms }
            )

            // 7-Day Selector Strip (-1..5)
            HStack(spacing: 8) {
                ForEach(-1...5, id: \.self) { offset in
                    let d = todayTimes.localDate.addingDays(offset)
                    let selected = offset == selectedDayOffset
                    Button {
                        selectedDayOffset = offset
                    } label: {
                        VStack(spacing: 3) {
                            Text(offset == 0 ? store.t("today") : shortWeekday(d))
                                .font(MeeqatFonts.labelSmall(11))
                                .foregroundStyle(selected ? MeeqatColors.obsidianDeep : MeeqatColors.mutedIvory)
                                .fontWeight(selected ? .bold : .medium)
                            Text("\(d.day)")
                                .font(MeeqatFonts.tabularTime(15))
                                .foregroundStyle(selected ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(selected ? MeeqatColors.champagneGold : MeeqatColors.obsidianCard)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(selected ? MeeqatColors.champagneGold : MeeqatColors.subtleBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Prayer Rows
            ForEach(PrayerType.todayOrder) { prayer in
                let highlight = TodayHighlightLogic.computeRowState(
                    prayer: prayer,
                    selectedDayOffset: selectedDayOffset,
                    activeCurrentPrayer: active.currentPrayer,
                    isPostMidnightBeforeFajr: night.localDate != todayTimes.localDate
                )
                let label = store.prayerName(prayer)
                let time = (selectedDayOffset == 0 && prayer == .qiyam) ? night.lastThirdOfTheNight : browsedTimes.time(for: prayer)
                let cfg = store.settings.notificationConfig(for: prayer)
                let alarmDate = (selectedDayOffset == 0 && (prayer == .qiyam || prayer == .isha)) ? night.localDate : browsedTimes.localDate
                let activeAlarms = store.effectiveAlarmRules.filter {
                    $0.enabled && $0.prayer == prayer && store.settings.skippedAlarmDates[$0.id] != alarmDate
                }
                prayerCardRow(
                    prayer: prayer,
                    label: label,
                    timeText: FormattingHelpers.formatTime(time, timeZone: tz, locale: store.locale),
                    highlight: highlight,
                    progress: highlight.isActive ? active.progress : 0,
                    notifConfig: cfg,
                    activeAlarmCount: store.settings.alarmsMasterEnabled ? activeAlarms.count : 0,
                    firstAlarmSummary: activeAlarms.first.map { store.ruleDescription($0) }
                )
            }

            // Islamic Midnight footer
            HStack {
                Text(store.t("islamic_midnight"))
                    .font(MeeqatFonts.labelLarge())
                    .foregroundStyle(MeeqatColors.mutedIvory)
                Spacer()
                let midnight = selectedDayOffset == 0 ? night.middleOfTheNight : browsedTimes.middleOfTheNight
                Text(FormattingHelpers.formatTime(midnight, timeZone: tz, locale: store.locale))
                    .font(MeeqatFonts.tabularTime(15))
                    .foregroundStyle(MeeqatColors.ivoryText)
            }
            .padding(.horizontal, 8)
            .padding(.top, 4)
        }
    }

    private func prayerCardRow(
        prayer: PrayerType,
        label: String,
        timeText: String,
        highlight: PrayerRowHighlight,
        progress: Double,
        notifConfig: PerPrayerNotificationConfig,
        activeAlarmCount: Int,
        firstAlarmSummary: String?
    ) -> some View {
        let titleColor: Color = highlight.isActive ? MeeqatColors.champagneGold : (highlight.isPast ? MeeqatColors.mutedIvory.opacity(0.6) : MeeqatColors.ivoryText)

        return VStack(spacing: 8) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(label)
                            .font(highlight.isActive ? MeeqatFonts.headlineSerif(21) : MeeqatFonts.titleMedium(15.5))
                            .foregroundStyle(titleColor)
                        if label != prayer.arabicName {
                            Text(prayer.arabicName)
                                .font(MeeqatFonts.arabicCalligraphy(15))
                                .foregroundStyle(titleColor.opacity(0.72))
                        }
                    }
                    if activeAlarmCount > 0, let firstAlarmSummary {
                        HStack(spacing: 4) {
                            Image(systemName: "alarm")
                                .font(.system(size: 10.5))
                                .foregroundStyle(MeeqatColors.champagneGold)
                            Text(activeAlarmCount == 1 ? firstAlarmSummary : "\(activeAlarmCount) · \(firstAlarmSummary)")
                                .font(MeeqatFonts.labelSmall(11))
                                .foregroundStyle(MeeqatColors.champagneGold.opacity(0.9))
                                .lineLimit(1)
                        }
                    }
                }
                Spacer()
                Text(timeText)
                    .font(MeeqatFonts.tabularTime(highlight.isActive ? 18 : 15.5))
                    .foregroundStyle(titleColor)

                if prayer != .qiyam {
                    Button {
                        store.updatePrayerNotification(prayer) { $0.athanAlertEnabled.toggle() }
                    } label: {
                        Image(systemName: notifConfig.athanAlertEnabled ? "bell.badge.fill" : "bell.slash")
                            .font(.system(size: 14))
                            .foregroundStyle(notifConfig.athanAlertEnabled ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory.opacity(0.4))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                    .help(store.t("toggle_alert"))
                }
                if prayer.isObligatory {
                    Button {
                        let nextOn = !notifConfig.athanAlertEnabled || !notifConfig.athanSoundEnabled
                        store.updatePrayerNotification(prayer) {
                            if nextOn {
                                $0.athanAlertEnabled = true
                                $0.athanSoundEnabled = true
                            } else {
                                $0.athanSoundEnabled = false
                            }
                        }
                    } label: {
                        let soundOn = notifConfig.athanSoundEnabled && notifConfig.athanAlertEnabled
                        Image(systemName: soundOn ? "speaker.wave.2.fill" : "speaker.slash")
                            .font(.system(size: 14))
                            .foregroundStyle(soundOn ? MeeqatColors.ivoryText.opacity(0.88) : MeeqatColors.mutedIvory.opacity(0.4))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                    .help(store.t("toggle_sound"))
                }
            }

            if highlight.isActive {
                ProgressView(value: progress)
                    .tint(MeeqatColors.champagneGold)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .meeqatCard(elevated: highlight.isActive, highlighted: highlight.isActive, radius: 18)
        .contentShape(Rectangle())
        .onTapGesture {
            store.selectedTab = .alarms
        }
    }

    private func prayerSystemIcon(_ prayer: PrayerType) -> String {
        switch prayer {
        case .fajr: return "sunrise"
        case .sunrise: return "sun.horizon"
        case .dhuhr: return "sun.max"
        case .asr: return "cloud.sun"
        case .maghrib: return "sunset"
        case .isha: return "moon.stars"
        case .qiyam: return "sparkles"
        }
    }

    private func shortWeekday(_ date: CalendarDate) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let d = cal.date(from: DateComponents(year: date.year, month: date.month, day: date.day, hour: 12)) ?? Date()
        let fmt = DateFormatter()
        fmt.calendar = cal
        fmt.timeZone = cal.timeZone
        fmt.locale = store.locale
        fmt.dateFormat = "EEE"
        return fmt.string(from: d)
    }
}
