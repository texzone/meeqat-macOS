import MeeqatCore
import SwiftUI

struct TodayView: View {
    @EnvironmentObject var store: MeeqatStore
    @State private var selectedDayOffset: Int = 0
    @State private var showHijriSheet: Bool = false

    private struct TodayContext {
        let tz: TimeZone
        let today: CalendarDate
        let selectedDate: CalendarDate
        let todayTimes: DailyPrayerTimes
        let browsedTimes: DailyPrayerTimes
        let night: DailyPrayerTimes
        let active: ActivePrayerSnapshot
        let activeWindowAlarms: [ResolvedAlarmOccurrence]
        let nextScheduledAlarm: (rule: PrayerAlarmRule, at: Date)?
        let countdownText: String
        let activePrayerLabel: String
        let nextPrayerLabel: String
        let hijriText: String
        let gregorianShort: String
        let visualPeriod: PrayerType
        let isPostMidnight: Bool
    }

    var body: some View {
        let ctx = buildContext()

        Group {
            switch store.settings.desktopLayoutStyle {
            case .livingCanvas:
                livingCanvasView(ctx: ctx)
            case .editorialSplit:
                editorialSplitView(ctx: ctx)
            case .minimalSanctuary:
                minimalSanctuaryView(ctx: ctx)
            }
        }
        .sheet(isPresented: $showHijriSheet) {
            HijriSheetView(referenceDate: ctx.selectedDate) {
                showHijriSheet = false
            }
            .environmentObject(store)
        }
    }

    private func buildContext() -> TodayContext {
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

        let nextScheduledAlarm: (rule: PrayerAlarmRule, at: Date)? = {
            guard store.settings.alarmsMasterEnabled else { return nil }
            var cache: [CalendarDate: DailyPrayerTimes] = [:]
            var best: (PrayerAlarmRule, Date)?
            for rule in store.effectiveAlarmRules where rule.enabled {
                if let occ = PrayerAlarmCalculator.findNextOccurrence(
                    rule: rule, settings: store.settings, now: store.now, dayTimesCache: &cache, includeSkipped: false
                ) {
                    if best == nil || occ.triggerAt < best!.1 {
                        best = (rule, occ.triggerAt)
                    }
                }
            }
            return best
        }()

        let remSec = max(0, Int(active.nextPrayerStart.timeIntervalSince(store.now)))
        let countdownText = FormattingHelpers.formatCountdown(remSec)
        let activePrayerLabel = store.prayerName(active.currentPrayer)
        let nextPrayerLabel = store.prayerName(active.nextPrayer)
        let hijriText = HijriCalendarEngine.formatHijri(gregorianDate: selectedDate, config: store.settings.hijri, locale: store.locale)
        let gregorianShort = HijriCalendarEngine.formatShortGregorian(date: selectedDate, locale: store.locale)
        let visualPeriod = store.settings.dynamicSkyTheme ? active.currentPrayer : .isha

        return TodayContext(
            tz: tz,
            today: today,
            selectedDate: selectedDate,
            todayTimes: todayTimes,
            browsedTimes: browsedTimes,
            night: night,
            active: active,
            activeWindowAlarms: activeWindowAlarms,
            nextScheduledAlarm: nextScheduledAlarm,
            countdownText: countdownText,
            activePrayerLabel: activePrayerLabel,
            nextPrayerLabel: nextPrayerLabel,
            hijriText: hijriText,
            gregorianShort: gregorianShort,
            visualPeriod: visualPeriod,
            isPostMidnight: isPostMidnight
        )
    }

    // MARK: - Direction A: Living Canvas (Full-bleed 4K art + Floating Hero + 7-Column Frosted Glass Dock)

    private func livingCanvasView(ctx: TodayContext) -> some View {
        GeometryReader { geo in
            let compactColumns = geo.size.width < 940

            VStack(alignment: .leading, spacing: 14) {
                if let banner = store.settings.pendingMethodBanner {
                    methodBannerView(banner, glass: true)
                }

                Spacer(minLength: 10)

                // Single Editorial Hero Floating Directly Over Open Sky
                HStack(alignment: .bottom, spacing: 20) {
                    VStack(alignment: .leading, spacing: 4) {
                        if ctx.activePrayerLabel != ctx.active.currentPrayer.arabicName {
                            Text(ctx.active.currentPrayer.arabicName)
                                .font(MeeqatFonts.arabicCalligraphy(26))
                                .foregroundStyle(MeeqatColors.champagneGold)
                                .shadow(color: .black.opacity(0.65), radius: 8, y: 2)
                        }
                        Text(ctx.activePrayerLabel)
                            .font(MeeqatFonts.displaySerif(62))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.6), radius: 14, y: 4)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)

                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(ctx.countdownText)
                                .font(MeeqatFonts.tabularHero(38))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.55), radius: 10, y: 2)
                            Text("→ \(ctx.nextPrayerLabel) · \(FormattingHelpers.formatTime(ctx.active.nextPrayerStart, timeZone: ctx.tz, locale: store.locale))")
                                .font(MeeqatFonts.titleMedium(15))
                                .foregroundStyle(Color.white.opacity(0.9))
                                .shadow(color: .black.opacity(0.65), radius: 6, y: 1)
                        }
                        .padding(.top, 2)

                        // Sleek Elapsed Window Hairline with Alarm Dots
                        windowProgressBar(ctx: ctx, maxWidth: 340)
                            .padding(.top, 10)
                    }

                    Spacer(minLength: 16)

                    // Right Floating Glass Telemetry Chip (Non-duplicative!)
                    VStack(alignment: .leading, spacing: 8) {
                        Button {
                            store.selectedTab = .alarms
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: store.settings.alarmsMasterEnabled ? "alarm.fill" : "alarm")
                                    .font(.system(size: 13))
                                    .foregroundStyle(MeeqatColors.champagneGold)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(alarmChipTitle(ctx: ctx))
                                        .font(MeeqatFonts.labelLarge(12.5))
                                        .foregroundStyle(MeeqatColors.ivoryText)
                                        .lineLimit(1)
                                    Text(alarmChipSubtitle(ctx: ctx))
                                        .font(MeeqatFonts.labelSmall(11))
                                        .foregroundStyle(MeeqatColors.mutedIvory)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(MeeqatColors.champagneGold)
                            }
                        }
                        .buttonStyle(.plain)

                        Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1)

                        HStack {
                            let midnight = selectedDayOffset == 0 ? ctx.night.middleOfTheNight : ctx.browsedTimes.middleOfTheNight
                            Text(store.t("islamic_midnight"))
                                .font(MeeqatFonts.labelSmall(11))
                                .foregroundStyle(MeeqatColors.mutedIvory)
                            Spacer()
                            Text(FormattingHelpers.formatTime(midnight, timeZone: ctx.tz, locale: store.locale))
                                .font(MeeqatFonts.tabularTime(12))
                                .foregroundStyle(MeeqatColors.ivoryText)
                        }
                    }
                    .padding(14)
                    .frame(width: 264)
                    .meeqatGlass(opacity: 0.54, radius: 18)
                }
                .padding(.horizontal, 12)

                // Floating Frosted Glass 7-Prayer Horizontal Dock
                VStack(spacing: 12) {
                    // Dock Header: 7-day strip + subtle shortcuts
                    HStack(spacing: 8) {
                        dayStrip(today: ctx.today, compact: true)
                        Spacer(minLength: 8)
                        Button {
                            store.selectedTab = .timetable
                        } label: {
                            Label(store.t("timetable_title"), systemImage: "calendar")
                                .font(MeeqatFonts.labelSmall(11.5))
                                .foregroundStyle(MeeqatColors.ivoryText.opacity(0.85))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Color.white.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                    }

                    Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1)

                    // 7-Prayer Glass Grid
                    let cols = Array(
                        repeating: GridItem(.flexible(), spacing: 8),
                        count: compactColumns ? 4 : 7
                    )
                    LazyVGrid(columns: cols, spacing: 8) {
                        ForEach(PrayerType.todayOrder) { prayer in
                            canvasPrayerTile(prayer: prayer, ctx: ctx)
                        }
                    }
                }
                .padding(14)
                .meeqatGlass(opacity: 0.58, radius: 22)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
            .padding(.top, 6)
        }
    }

    private func canvasPrayerTile(prayer: PrayerType, ctx: TodayContext) -> some View {
        let highlight = TodayHighlightLogic.computeRowState(
            prayer: prayer,
            selectedDayOffset: selectedDayOffset,
            activeCurrentPrayer: ctx.active.currentPrayer,
            isPostMidnightBeforeFajr: ctx.isPostMidnight
        )
        let label = store.prayerName(prayer)
        let time = (selectedDayOffset == 0 && prayer == .qiyam) ? ctx.night.lastThirdOfTheNight : ctx.browsedTimes.time(for: prayer)
        let cfg = store.settings.notificationConfig(for: prayer)
        let activeAlarms = alarmsForPrayer(prayer, ctx: ctx)
        let isActive = highlight.isActive

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(label)
                    .font(MeeqatFonts.labelLarge(12.5))
                    .foregroundStyle(isActive ? MeeqatColors.champagneGold : (highlight.isPast ? MeeqatColors.faintIvory : MeeqatColors.ivoryText))
                    .lineLimit(1)
                Spacer(minLength: 2)
                if prayer != .qiyam {
                    Button {
                        store.updatePrayerNotification(prayer) { $0.athanAlertEnabled.toggle() }
                    } label: {
                        Image(systemName: cfg.athanAlertEnabled ? "bell.fill" : "bell.slash")
                            .font(.system(size: 10.5))
                            .foregroundStyle(cfg.athanAlertEnabled ? MeeqatColors.champagneGold : Color.white.opacity(0.25))
                    }
                    .buttonStyle(.plain)
                    .help(store.t("toggle_alert"))
                }
                if prayer.isObligatory {
                    Button {
                        togglePrayerSound(prayer, cfg: cfg)
                    } label: {
                        let soundOn = cfg.athanSoundEnabled && cfg.athanAlertEnabled
                        Image(systemName: soundOn ? "speaker.wave.2.fill" : "speaker.slash")
                            .font(.system(size: 10.5))
                            .foregroundStyle(soundOn ? MeeqatColors.ivoryText.opacity(0.8) : Color.white.opacity(0.25))
                    }
                    .buttonStyle(.plain)
                    .help(store.t("toggle_sound"))
                }
            }

            if label != prayer.arabicName {
                Text(prayer.arabicName)
                    .font(MeeqatFonts.arabicCalligraphy(13))
                    .foregroundStyle(isActive ? MeeqatColors.champagneGold.opacity(0.85) : Color.white.opacity(0.35))
                    .lineLimit(1)
            }

            Text(FormattingHelpers.formatTime(time, timeZone: ctx.tz, locale: store.locale))
                .font(MeeqatFonts.tabularTime(15.5))
                .foregroundStyle(isActive ? .white : (highlight.isPast ? MeeqatColors.faintIvory : MeeqatColors.ivoryText))
                .padding(.top, 2)

            if isActive {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.16))
                        Capsule()
                            .fill(MeeqatColors.champagneGold)
                            .frame(width: max(4, g.size.width * CGFloat(min(max(0, ctx.active.progress), 1))))
                    }
                }
                .frame(height: 3.5)
            } else if let first = activeAlarms.first {
                HStack(spacing: 3) {
                    Image(systemName: "alarm")
                        .font(.system(size: 9))
                    Text(store.ruleDescription(first))
                        .font(MeeqatFonts.labelSmall(10))
                        .lineLimit(1)
                }
                .foregroundStyle(MeeqatColors.champagneGold.opacity(0.85))
            } else {
                Text(" ")
                    .font(MeeqatFonts.labelSmall(10))
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isActive ? MeeqatColors.champagneGold.opacity(0.16) : Color.white.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isActive ? MeeqatColors.champagneGold.opacity(0.60) : Color.white.opacity(0.08), lineWidth: isActive ? 1.2 : 0.75)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            store.selectedTab = .alarms
        }
    }

    // MARK: - Direction B: Editorial Split (Wide 4K Cinema Banner + Hairline Schedule Table + Live Day Inspector)

    private func editorialSplitView(ctx: TodayContext) -> some View {
        GeometryReader { geo in
            let wideBento = geo.size.width >= 760

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let banner = store.settings.pendingMethodBanner {
                        methodBannerView(banner, glass: false)
                    }

                    // Top Full-Width 4K Panoramic Cinema Banner
                    ZStack {
                        if let img = SceneImageCache.image(theme: store.settings.todayTheme, prayer: ctx.visualPeriod) {
                            Image(nsImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(maxWidth: .infinity, minHeight: 214, maxHeight: 214)
                                .clipped()
                        } else {
                            MeeqatColors.obsidianSurface
                        }

                        LinearGradient(
                            stops: [
                                .init(color: Color(hex: 0x070A14, opacity: 0.84), location: 0.0),
                                .init(color: Color(hex: 0x070A14, opacity: 0.48), location: 0.50),
                                .init(color: Color(hex: 0x070A14, opacity: 0.24), location: 1.0),
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Button {
                                    showHijriSheet = true
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "calendar")
                                            .font(.system(size: 11))
                                            .foregroundStyle(MeeqatColors.champagneGold)
                                        Text("\(ctx.gregorianShort)  ·  \(ctx.hijriText)")
                                            .font(MeeqatFonts.labelSmall(11.5))
                                            .foregroundStyle(.white.opacity(0.92))
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(Color.black.opacity(0.42)))
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8))
                                }
                                .buttonStyle(.plain)

                                Spacer()

                                Text(store.t(store.settings.todayTheme.labelKey))
                                    .font(MeeqatFonts.labelSmall(11))
                                    .foregroundStyle(MeeqatColors.champagneGold)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(Color.black.opacity(0.42)))
                                    .overlay(Capsule().strokeBorder(MeeqatColors.champagneGold.opacity(0.28), lineWidth: 0.8))
                            }

                            Spacer(minLength: 6)

                            HStack(alignment: .bottom, spacing: 20) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                                        Text(ctx.activePrayerLabel)
                                            .font(MeeqatFonts.displaySerif(46))
                                            .foregroundStyle(.white)
                                        if ctx.activePrayerLabel != ctx.active.currentPrayer.arabicName {
                                            Text(ctx.active.currentPrayer.arabicName)
                                                .font(MeeqatFonts.arabicCalligraphy(22))
                                                .foregroundStyle(MeeqatColors.champagneGold)
                                        }
                                    }
                                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                                        Text(ctx.countdownText)
                                            .font(MeeqatFonts.tabularHero(28))
                                            .foregroundStyle(MeeqatColors.champagneGold)
                                        Text("→ \(ctx.nextPrayerLabel) (\(FormattingHelpers.formatTime(ctx.active.nextPrayerStart, timeZone: ctx.tz, locale: store.locale)))")
                                            .font(MeeqatFonts.bodyMedium(13.5))
                                            .foregroundStyle(.white.opacity(0.86))
                                    }
                                }
                                Spacer(minLength: 12)
                                windowProgressBar(ctx: ctx, maxWidth: 256)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.black.opacity(0.46)))
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
                            }
                        }
                        .padding(20)
                    }
                    .frame(height: 214)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.10), lineWidth: 0.9))

                    // Two-Column Precision Bento Below Banner
                    if wideBento {
                        HStack(alignment: .top, spacing: 16) {
                            editorialScheduleTable(ctx: ctx)
                                .frame(maxWidth: .infinity)
                            editorialInspectorColumn(ctx: ctx)
                                .frame(width: min(320, max(260, geo.size.width * 0.34)))
                        }
                    } else {
                        VStack(spacing: 16) {
                            editorialScheduleTable(ctx: ctx)
                            editorialInspectorColumn(ctx: ctx)
                        }
                    }
                }
                .padding(22)
            }
            .background(MeeqatColors.obsidianDeep)
        }
    }

    private func editorialScheduleTable(ctx: TodayContext) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            dayStrip(today: ctx.today, compact: false)
                .padding(14)

            Rectangle().fill(MeeqatColors.hairline).frame(height: 1)

            VStack(spacing: 0) {
                ForEach(Array(PrayerType.todayOrder.enumerated()), id: \.element.id) { idx, prayer in
                    if idx > 0 {
                        Rectangle()
                            .fill(MeeqatColors.hairline)
                            .frame(height: 1)
                            .padding(.horizontal, 14)
                    }
                    hairlinePrayerRow(prayer: prayer, ctx: ctx, showAlarmSubtitle: true)
                }
            }
            .padding(.vertical, 6)

            Rectangle().fill(MeeqatColors.hairline).frame(height: 1)

            HStack {
                Text(store.t("islamic_midnight"))
                    .font(MeeqatFonts.labelMedium(12))
                    .foregroundStyle(MeeqatColors.mutedIvory)
                Spacer()
                let midnight = selectedDayOffset == 0 ? ctx.night.middleOfTheNight : ctx.browsedTimes.middleOfTheNight
                Text(FormattingHelpers.formatTime(midnight, timeZone: ctx.tz, locale: store.locale))
                    .font(MeeqatFonts.tabularTime(13.5))
                    .foregroundStyle(MeeqatColors.ivoryText)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .meeqatCard(radius: 18)
    }

    private func editorialInspectorColumn(ctx: TodayContext) -> some View {
        let moon = SunCalc.getMoonIllumination(at: store.now)
        let loc = store.settings.location
        let qiblaBearing = PrayerCalculationEngine.qiblaDirection(latitude: loc.latitude, longitude: loc.longitude)
        let distKm = Int(CalculationMethodOption.distanceToMakkahKm(lat: loc.latitude, lon: loc.longitude).rounded())
        let cardinal = CompassMath.cardinalLabel(for: qiblaBearing, language: store.languageCode)

        return VStack(spacing: 14) {
            // 1. Lunar & Night Phase Telemetry Card
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Celestial Phase")
                        .font(MeeqatFonts.labelSmall(11))
                        .foregroundStyle(MeeqatColors.faintIvory)
                        .textCase(.uppercase)
                    Spacer()
                    Text("\(Int((moon.fraction * 100).rounded()))% lit")
                        .font(MeeqatFonts.tabularTime(11.5))
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(moonPhaseName(moon))
                            .font(MeeqatFonts.headlineSerif(20))
                            .foregroundStyle(MeeqatColors.ivoryText)
                        Text("\(store.prayerName(.qiyam)) · \(FormattingHelpers.formatTime(ctx.night.lastThirdOfTheNight, timeZone: ctx.tz, locale: store.locale))")
                            .font(MeeqatFonts.labelSmall(11.5))
                            .foregroundStyle(MeeqatColors.mutedIvory)
                        Text("\(store.t("islamic_midnight")) · \(FormattingHelpers.formatTime(ctx.night.middleOfTheNight, timeZone: ctx.tz, locale: store.locale))")
                            .font(MeeqatFonts.labelSmall(11.5))
                            .foregroundStyle(MeeqatColors.mutedIvory)
                    }
                    Spacer()
                    lunarOrbMini(moon: moon)
                        .frame(width: 48, height: 48)
                }
            }
            .padding(16)
            .meeqatCard(radius: 18)

            // 2. Upcoming Alert & Reminder Card
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(store.t("tab_alarms"))
                        .font(MeeqatFonts.labelSmall(11))
                        .foregroundStyle(MeeqatColors.faintIvory)
                        .textCase(.uppercase)
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.settings.alarmsMasterEnabled },
                        set: { store.setAlarmsMasterEnabled($0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .tint(MeeqatColors.champagneGold)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(alarmChipTitle(ctx: ctx))
                        .font(MeeqatFonts.titleMedium(14))
                        .foregroundStyle(MeeqatColors.ivoryText)
                    Text(alarmChipSubtitle(ctx: ctx))
                        .font(MeeqatFonts.labelSmall(11.5))
                        .foregroundStyle(MeeqatColors.champagneGold)
                }

                if store.settings.beforePrayerEnds.enabled {
                    HStack(spacing: 6) {
                        Image(systemName: "bell.badge")
                            .font(.system(size: 11))
                            .foregroundStyle(MeeqatColors.emeraldReady)
                        Text(store.beforePrayerEndsSummary(store.settings.beforePrayerEnds))
                            .font(MeeqatFonts.labelSmall(11))
                            .foregroundStyle(MeeqatColors.mutedIvory)
                            .lineLimit(2)
                    }
                    .padding(.top, 2)
                }

                Button {
                    store.selectedTab = .alarms
                } label: {
                    HStack {
                        Text(store.t("prayer_alarms_title"))
                            .font(MeeqatFonts.labelMedium(12))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(MeeqatColors.champagneGold)
                    .padding(.top, 4)
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .meeqatCard(radius: 18)

            // 3. Qibla Mini-Compass Card
            Button {
                store.selectedTab = .qibla
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .strokeBorder(MeeqatColors.subtleBorder, lineWidth: 1)
                            .frame(width: 42, height: 42)
                        Image(systemName: "location.north.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(MeeqatColors.champagneGold)
                            .rotationEffect(.degrees(qiblaBearing))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.t("tab_qibla"))
                            .font(MeeqatFonts.labelSmall(11))
                            .foregroundStyle(MeeqatColors.faintIvory)
                            .textCase(.uppercase)
                        Text("\(Int(qiblaBearing.rounded()))° \(cardinal)")
                            .font(MeeqatFonts.tabularTime(16))
                            .foregroundStyle(MeeqatColors.ivoryText)
                        Text(store.tf("qibla_distance", distKm))
                            .font(MeeqatFonts.labelSmall(11))
                            .foregroundStyle(MeeqatColors.mutedIvory)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                .padding(16)
                .meeqatCard(radius: 18)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Direction C: Minimal Sanctuary (Unobstructed 60/40 Timepiece + Zen Mode)

    private func minimalSanctuaryView(ctx: TodayContext) -> some View {
        GeometryReader { geo in
            let isZen = store.zenModeEnabled
            let splitWide = geo.size.width >= 760

            Group {
                if splitWide || isZen {
                    HStack(spacing: 0) {
                        sanctuaryArtPane(ctx: ctx, isZen: isZen)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        if !isZen {
                            Rectangle().fill(MeeqatColors.hairline).frame(width: 1)
                            sanctuaryRailPane(ctx: ctx)
                                .frame(width: min(460, geo.size.width * 0.42))
                        }
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            sanctuaryArtPane(ctx: ctx, isZen: false)
                                .frame(height: 360)
                            Rectangle().fill(MeeqatColors.hairline).frame(height: 1)
                            sanctuaryRailPane(ctx: ctx)
                        }
                    }
                }
            }
        }
        .background(MeeqatColors.obsidianDeep)
    }

    private func sanctuaryArtPane(ctx: TodayContext, isZen: Bool) -> some View {
        ZStack {
            GeometryReader { g in
                if let img = SceneImageCache.image(theme: store.settings.todayTheme, prayer: ctx.visualPeriod) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: g.size.width, height: g.size.height)
                        .clipped()
                } else {
                    MeeqatColors.obsidianDeep
                }
            }

            // Quiet bottom editorial vignette — leaves center painting crystal clear
            LinearGradient(
                stops: [
                    .init(color: Color(hex: 0x060914, opacity: 0.38), location: 0.0),
                    .init(color: Color.clear, location: 0.32),
                    .init(color: Color.clear, location: 0.55),
                    .init(color: Color(hex: 0x060914, opacity: 0.84), location: 1.0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 14) {
                if !isZen {
                    HStack {
                        Button {
                            showHijriSheet = true
                        } label: {
                            Text("\(ctx.gregorianShort)  ·  \(ctx.hijriText)")
                                .font(MeeqatFonts.labelSmall(12))
                                .foregroundStyle(.white.opacity(0.88))
                                .shadow(color: .black.opacity(0.6), radius: 6, y: 1)
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Text(store.t(store.settings.todayTheme.labelKey))
                            .font(MeeqatFonts.labelSmall(11))
                            .foregroundStyle(.white.opacity(0.70))
                    }
                }

                if let banner = store.settings.pendingMethodBanner {
                    methodBannerView(banner, glass: true)
                }

                Spacer()

                HStack(alignment: .bottom, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        if ctx.activePrayerLabel != ctx.active.currentPrayer.arabicName {
                            Text(ctx.active.currentPrayer.arabicName)
                                .font(MeeqatFonts.arabicCalligraphy(24))
                                .foregroundStyle(MeeqatColors.champagneGold)
                                .shadow(color: .black.opacity(0.65), radius: 8, y: 2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Text(ctx.activePrayerLabel)
                            .font(MeeqatFonts.displaySerif(56))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.6), radius: 14, y: 3)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(ctx.countdownText)
                                .font(MeeqatFonts.tabularHero(34))
                                .foregroundStyle(.white)
                            Text("→ \(ctx.nextPrayerLabel) · \(FormattingHelpers.formatTime(ctx.active.nextPrayerStart, timeZone: ctx.tz, locale: store.locale))")
                                .font(MeeqatFonts.bodyMedium(14))
                                .foregroundStyle(.white.opacity(0.86))
                        }

                        windowProgressBar(ctx: ctx, maxWidth: isZen ? 420 : 340)
                            .padding(.top, 8)
                    }

                    Spacer()

                    if isZen {
                        VStack(alignment: .trailing, spacing: 6) {
                            Button {
                                showHijriSheet = true
                            } label: {
                                Text("\(ctx.gregorianShort) · \(ctx.hijriText)")
                                    .font(MeeqatFonts.labelSmall(12))
                                    .foregroundStyle(.white.opacity(0.82))
                            }
                            .buttonStyle(.plain)

                            Button {
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                                    store.zenModeEnabled = false
                                }
                            } label: {
                                Label("Show Schedule (⌘\\)", systemImage: "sidebar.right")
                                    .font(MeeqatFonts.labelSmall(11.5))
                                    .foregroundStyle(MeeqatColors.ivoryText)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .meeqatGlass(opacity: 0.50, radius: 99)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(isZen ? 36 : 26)
            .padding(.top, isZen ? 36 : 0)
        }
    }

    private func sanctuaryRailPane(ctx: TodayContext) -> some View {
        VStack(spacing: 0) {
            dayStrip(today: ctx.today, compact: false)
                .padding(.horizontal, 18)
                .padding(.vertical, 16)

            Rectangle().fill(MeeqatColors.hairline).frame(height: 1)

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(PrayerType.todayOrder.enumerated()), id: \.element.id) { idx, prayer in
                        if idx > 0 {
                            Rectangle()
                                .fill(MeeqatColors.hairline)
                                .frame(height: 1)
                                .padding(.horizontal, 18)
                        }
                        hairlinePrayerRow(prayer: prayer, ctx: ctx, showAlarmSubtitle: true)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                    }
                }
                .padding(.vertical, 8)
            }

            Rectangle().fill(MeeqatColors.hairline).frame(height: 1)

            HStack {
                let midnight = selectedDayOffset == 0 ? ctx.night.middleOfTheNight : ctx.browsedTimes.middleOfTheNight
                Text("\(store.t("islamic_midnight")) · ")
                    .font(MeeqatFonts.labelSmall(11.5))
                    .foregroundStyle(MeeqatColors.mutedIvory)
                + Text(FormattingHelpers.formatTime(midnight, timeZone: ctx.tz, locale: store.locale))
                    .font(MeeqatFonts.tabularTime(12))
                    .foregroundStyle(MeeqatColors.ivoryText)
                Spacer()
                Button {
                    store.selectedTab = .timetable
                } label: {
                    Text(store.t("timetable_title"))
                        .font(MeeqatFonts.labelSmall(11.5))
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
        }
        .background(MeeqatColors.obsidianSurface)
    }

    // MARK: - Shared Precision Components

    private func hairlinePrayerRow(prayer: PrayerType, ctx: TodayContext, showAlarmSubtitle: Bool) -> some View {
        let highlight = TodayHighlightLogic.computeRowState(
            prayer: prayer,
            selectedDayOffset: selectedDayOffset,
            activeCurrentPrayer: ctx.active.currentPrayer,
            isPostMidnightBeforeFajr: ctx.isPostMidnight
        )
        let label = store.prayerName(prayer)
        let time = (selectedDayOffset == 0 && prayer == .qiyam) ? ctx.night.lastThirdOfTheNight : ctx.browsedTimes.time(for: prayer)
        let cfg = store.settings.notificationConfig(for: prayer)
        let activeAlarms = alarmsForPrayer(prayer, ctx: ctx)
        let titleColor: Color = highlight.isActive
            ? MeeqatColors.champagneGold
            : (highlight.isPast ? MeeqatColors.faintIvory : MeeqatColors.ivoryText)

        return HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(highlight.isActive ? MeeqatColors.champagneGold : Color.clear)
                .frame(width: 3, height: highlight.isActive ? 26 : 16)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(label)
                        .font(highlight.isActive ? MeeqatFonts.titleMedium(15.5) : MeeqatFonts.bodyMedium(14))
                        .fontWeight(highlight.isActive ? .semibold : .medium)
                        .foregroundStyle(titleColor)
                    if label != prayer.arabicName {
                        Text(prayer.arabicName)
                            .font(MeeqatFonts.arabicCalligraphy(14))
                            .foregroundStyle(titleColor.opacity(0.62))
                    }
                }
                if showAlarmSubtitle, let first = activeAlarms.first {
                    HStack(spacing: 4) {
                        Image(systemName: "alarm")
                            .font(.system(size: 9.5))
                        Text(activeAlarms.count == 1 ? store.ruleDescription(first) : "\(activeAlarms.count) · \(store.ruleDescription(first))")
                            .font(MeeqatFonts.labelSmall(10.5))
                            .lineLimit(1)
                    }
                    .foregroundStyle(MeeqatColors.champagneGold.opacity(0.85))
                }
            }

            Spacer(minLength: 8)

            Text(FormattingHelpers.formatTime(time, timeZone: ctx.tz, locale: store.locale))
                .font(MeeqatFonts.tabularTime(highlight.isActive ? 15.5 : 14))
                .foregroundStyle(titleColor)

            HStack(spacing: 2) {
                if prayer != .qiyam {
                    Button {
                        store.updatePrayerNotification(prayer) { $0.athanAlertEnabled.toggle() }
                    } label: {
                        Image(systemName: cfg.athanAlertEnabled ? "bell.badge.fill" : "bell.slash")
                            .font(.system(size: 12.5))
                            .foregroundStyle(cfg.athanAlertEnabled ? MeeqatColors.champagneGold : Color.white.opacity(0.24))
                            .frame(width: 26, height: 26)
                    }
                    .buttonStyle(.plain)
                    .help(store.t("toggle_alert"))
                } else {
                    Spacer().frame(width: 26)
                }

                if prayer.isObligatory {
                    Button {
                        togglePrayerSound(prayer, cfg: cfg)
                    } label: {
                        let soundOn = cfg.athanSoundEnabled && cfg.athanAlertEnabled
                        Image(systemName: soundOn ? "speaker.wave.2.fill" : "speaker.slash")
                            .font(.system(size: 12.5))
                            .foregroundStyle(soundOn ? MeeqatColors.ivoryText.opacity(0.8) : Color.white.opacity(0.24))
                            .frame(width: 26, height: 26)
                    }
                    .buttonStyle(.plain)
                    .help(store.t("toggle_sound"))
                } else {
                    Spacer().frame(width: 26)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .meeqatHoverRow(selected: highlight.isActive, radius: 10)
        .contentShape(Rectangle())
        .onTapGesture {
            store.selectedTab = .alarms
        }
    }

    private func dayStrip(today: CalendarDate, compact: Bool) -> some View {
        HStack(spacing: 6) {
            ForEach(-1...5, id: \.self) { offset in
                let d = today.addingDays(offset)
                let selected = offset == selectedDayOffset
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selectedDayOffset = offset
                    }
                } label: {
                    Group {
                        if compact {
                            HStack(spacing: 4) {
                                Text(offset == 0 ? store.t("today") : shortWeekday(d))
                                    .font(MeeqatFonts.labelSmall(11))
                                Text("\(d.day)")
                                    .font(MeeqatFonts.tabularTime(11.5))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                        } else {
                            VStack(spacing: 2) {
                                Text(offset == 0 ? store.t("today") : shortWeekday(d))
                                    .font(MeeqatFonts.labelSmall(10.5))
                                Text("\(d.day)")
                                    .font(MeeqatFonts.tabularTime(13.5))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                        }
                    }
                    .foregroundStyle(selected ? MeeqatColors.obsidianDeep : MeeqatColors.mutedIvory)
                    .fontWeight(selected ? .semibold : .medium)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(selected ? MeeqatColors.champagneGold : Color.white.opacity(0.04))
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func windowProgressBar(ctx: TodayContext, maxWidth: CGFloat) -> some View {
        let spanSec = max(1.0, ctx.active.nextPrayerStart.timeIntervalSince(ctx.active.currentPrayerStart))
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(FormattingHelpers.formatTime(ctx.active.currentPrayerStart, timeZone: ctx.tz, locale: store.locale))
                    .font(MeeqatFonts.tabularTime(11))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
                Text(store.tf("elapsed", Int(ctx.active.progress * 100)))
                    .font(MeeqatFonts.tabularTime(11))
                    .foregroundStyle(MeeqatColors.champagneGold)
                Spacer()
                Text(FormattingHelpers.formatTime(ctx.active.nextPrayerStart, timeZone: ctx.tz, locale: store.locale))
                    .font(MeeqatFonts.tabularTime(11))
                    .foregroundStyle(.white.opacity(0.75))
            }

            GeometryReader { g in
                let w = g.size.width
                let progX = w * CGFloat(min(max(0, ctx.active.progress), 1))
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.20))
                        .frame(height: 4)
                    Capsule()
                        .fill(LinearGradient(colors: [MeeqatColors.champagneGold, .white], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(4, progX), height: 4)

                    ForEach(ctx.activeWindowAlarms, id: \.rule.id) { occ in
                        let frac = min(max(0, occ.triggerAt.timeIntervalSince(ctx.active.currentPrayerStart) / spanSec), 1)
                        let mx = min(max(5, w * CGFloat(frac)), w - 5)
                        Circle()
                            .fill(MeeqatColors.champagneGold)
                            .frame(width: 8, height: 8)
                            .overlay(Circle().strokeBorder(MeeqatColors.obsidianDeep, lineWidth: 1.5))
                            .position(x: mx, y: 6)
                    }
                }
            }
            .frame(height: 12)
        }
        .frame(maxWidth: maxWidth)
    }

    private func methodBannerView(_ banner: MethodUpdateBanner, glass: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "sparkles")
                .foregroundStyle(MeeqatColors.champagneGold)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(store.t("today_method")) (\(banner.countryCode))")
                    .font(MeeqatFonts.labelLarge(12))
                    .foregroundStyle(MeeqatColors.champagneGold)
                Text("\(store.t(banner.oldMethod.labelKey)) → \(store.t(banner.newMethod.labelKey))")
                    .font(MeeqatFonts.labelSmall(11))
                    .foregroundStyle(MeeqatColors.mutedIvory)
            }
            Spacer()
            Button(store.t("undo")) { store.undoMethodUpdate() }
                .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
            Button(store.t("ok")) { store.acknowledgeMethodUpdate() }
                .buttonStyle(MeeqatPrimaryButtonStyle(compact: true))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .modifier(BannerSurfaceModifier(glass: glass))
    }

    private struct BannerSurfaceModifier: ViewModifier {
        let glass: Bool
        func body(content: Content) -> some View {
            if glass {
                content.meeqatGlass(opacity: 0.62, highlighted: true, radius: 14)
            } else {
                content.meeqatCard(elevated: true, highlighted: true, radius: 14)
            }
        }
    }

    private func lunarOrbMini(moon: SunCalc.MoonIllumination) -> some View {
        Canvas { ctx, size in
            let r = min(size.width, size.height) * 0.44
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let glow = Gradient(colors: [MeeqatColors.champagneGold.opacity(0.24), .clear])
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - r * 1.4, y: center.y - r * 1.4, width: r * 2.8, height: r * 2.8)),
                with: .radialGradient(glow, center: center, startRadius: 0, endRadius: r * 1.4)
            )
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                with: .color(Color(hex: 0x13192C))
            )
            let k = min(max(0, moon.fraction), 1)
            let dir: CGFloat = moon.isWaxing ? 1 : -1
            let steps = 36
            var lit = Path()
            for i in 0...steps {
                let theta = -.pi / 2.0 + .pi * (Double(i) / Double(steps))
                let pt = CGPoint(x: center.x + dir * r * CGFloat(cos(theta)), y: center.y + r * CGFloat(sin(theta)))
                if i == 0 { lit.move(to: pt) } else { lit.addLine(to: pt) }
            }
            let term = CGFloat(1.0 - 2.0 * k)
            for i in stride(from: steps, through: 0, by: -1) {
                let theta = -.pi / 2.0 + .pi * (Double(i) / Double(steps))
                lit.addLine(to: CGPoint(x: center.x + dir * r * term * CGFloat(cos(theta)), y: center.y + r * CGFloat(sin(theta))))
            }
            lit.closeSubpath()
            ctx.fill(
                lit,
                with: .radialGradient(
                    Gradient(colors: [Color(hex: 0xFFF8E8), Color(hex: 0xD8BC82)]),
                    center: CGPoint(x: center.x - r * 0.2, y: center.y - r * 0.2),
                    startRadius: 0,
                    endRadius: r * 1.4
                )
            )
            ctx.stroke(
                Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                with: .color(Color.white.opacity(0.22)),
                lineWidth: 0.8
            )
        }
    }

    private func moonPhaseName(_ moon: SunCalc.MoonIllumination) -> String {
        let f = moon.fraction
        if f < 0.04 { return "New Moon" }
        if f > 0.96 { return "Full Moon" }
        if abs(f - 0.5) < 0.06 { return moon.isWaxing ? "First Quarter" : "Last Quarter" }
        if f < 0.5 { return moon.isWaxing ? "Waxing Crescent" : "Waning Crescent" }
        return moon.isWaxing ? "Waxing Gibbous" : "Waning Gibbous"
    }

    private func alarmsForPrayer(_ prayer: PrayerType, ctx: TodayContext) -> [PrayerAlarmRule] {
        guard store.settings.alarmsMasterEnabled else { return [] }
        let alarmDate = (selectedDayOffset == 0 && (prayer == .qiyam || prayer == .isha)) ? ctx.night.localDate : ctx.browsedTimes.localDate
        return store.effectiveAlarmRules.filter {
            $0.enabled && $0.prayer == prayer && store.settings.skippedAlarmDates[$0.id] != alarmDate
        }
    }

    private func alarmChipTitle(ctx: TodayContext) -> String {
        if !store.settings.alarmsMasterEnabled { return store.t("alarms_paused") }
        guard let next = ctx.nextScheduledAlarm else { return store.t("prayer_alarms_title") }
        return "\(store.prayerName(next.rule.prayer)) · \(FormattingHelpers.formatTime(next.at, timeZone: ctx.tz, locale: store.locale))"
    }

    private func alarmChipSubtitle(ctx: TodayContext) -> String {
        if !store.settings.alarmsMasterEnabled { return store.t("resume_hint") }
        guard let next = ctx.nextScheduledAlarm else { return "No active alarms · Click to configure" }
        let styleStr = store.t(store.settings.alarmDeliveryMode.labelKey)
        return "\(store.ruleDescription(next.rule)) · \(styleStr)"
    }

    private func togglePrayerSound(_ prayer: PrayerType, cfg: PerPrayerNotificationConfig) {
        let nextOn = !cfg.athanAlertEnabled || !cfg.athanSoundEnabled
        store.updatePrayerNotification(prayer) {
            if nextOn {
                $0.athanAlertEnabled = true
                $0.athanSoundEnabled = true
            } else {
                $0.athanSoundEnabled = false
            }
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
