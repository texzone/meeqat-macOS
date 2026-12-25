import MeeqatCore
import SwiftUI

/// Native macOS Menu Bar dropdown showing live prayer times, countdown, layout switcher, and quick controls.
struct MenuBarPopoverView: View {
    @EnvironmentObject var store: MeeqatStore
    let onOpenMainWindow: () -> Void
    let onQuit: () -> Void

    var body: some View {
        let sched = store.currentSchedule
        let tz = store.settings.location.timeZone
        let night = store.now < sched.today.fajr ? sched.yesterday : sched.today
        let active = PrayerCalculationEngine.displayWindow(active: sched.active, night: night, now: store.now)
        let remSec = max(0, Int(active.nextPrayerStart.timeIntervalSince(store.now)))
        let visualPeriod = store.settings.dynamicSkyTheme ? active.currentPrayer : .isha
        let today = CalendarDate.today(in: tz, now: store.now)
        let hijri = HijriCalendarEngine.formatHijri(gregorianDate: today, config: store.settings.hijri, locale: store.locale)

        VStack(alignment: .leading, spacing: 12) {
            // Atmospheric Mini Header Banner
            ZStack(alignment: .bottomLeading) {
                if let img = SceneImageCache.image(theme: store.settings.todayTheme, prayer: visualPeriod) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 112)
                        .clipped()
                } else {
                    MeeqatColors.obsidianSurface.frame(height: 112)
                }

                LinearGradient(
                    colors: [Color(hex: 0x070A14, opacity: 0.45), Color(hex: 0x070A14, opacity: 0.88)],
                    startPoint: .top,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(store.locationLabel(store.settings.location))
                                .font(MeeqatFonts.labelMedium(11.5))
                                .foregroundStyle(.white.opacity(0.92))
                            Text(hijri)
                                .font(MeeqatFonts.labelSmall(10.5))
                                .foregroundStyle(MeeqatColors.champagneGold)
                        }
                        Spacer()
                        if store.isAthanPlaying {
                            Button {
                                store.stopPlayingAthan()
                            } label: {
                                Label(store.t("stop_audio"), systemImage: "stop.circle.fill")
                                    .font(MeeqatFonts.labelSmall(10.5))
                                    .foregroundStyle(MeeqatColors.coralAlert)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(Color.black.opacity(0.5)))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Spacer(minLength: 4)

                    HStack(alignment: .firstTextBaseline) {
                        Text(store.prayerName(active.currentPrayer))
                            .font(MeeqatFonts.headlineSerif(24))
                            .foregroundStyle(.white)
                        Spacer()
                        Text(FormattingHelpers.formatCountdown(remSec))
                            .font(MeeqatFonts.tabularHero(20))
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }

                    HStack {
                        Text("→ \(store.prayerName(active.nextPrayer)) · \(FormattingHelpers.formatTime(active.nextPrayerStart, timeZone: tz, locale: store.locale))")
                            .font(MeeqatFonts.labelSmall(11))
                            .foregroundStyle(.white.opacity(0.8))
                        Spacer()
                        Text("\(Int(active.progress * 100))%")
                            .font(MeeqatFonts.tabularTime(10.5))
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }

                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.18))
                            Capsule()
                                .fill(MeeqatColors.champagneGold)
                                .frame(width: max(4, g.size.width * CGFloat(min(max(0, active.progress), 1))))
                        }
                    }
                    .frame(height: 3.5)
                }
                .padding(12)
            }
            .frame(height: 112)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))

            // Hairline 7 Prayer Times
            VStack(spacing: 0) {
                ForEach(Array(PrayerType.todayOrder.enumerated()), id: \.element.id) { idx, prayer in
                    let isCurrent = prayer == active.currentPrayer && (prayer == .qiyam || night.localDate == sched.today.localDate)
                    let time = (prayer == .qiyam) ? night.lastThirdOfTheNight : sched.today.time(for: prayer)
                    if idx > 0 {
                        Rectangle().fill(MeeqatColors.hairline).frame(height: 1).padding(.horizontal, 6)
                    }
                    HStack {
                        Circle()
                            .fill(isCurrent ? MeeqatColors.champagneGold : Color.clear)
                            .frame(width: 5, height: 5)
                        Text(store.prayerName(prayer))
                            .font(MeeqatFonts.titleMedium(13))
                            .foregroundStyle(isCurrent ? MeeqatColors.champagneGold : MeeqatColors.ivoryText)
                        Spacer()
                        Text(FormattingHelpers.formatTime(time, timeZone: tz, locale: store.locale))
                            .font(MeeqatFonts.tabularTime(13))
                            .foregroundStyle(isCurrent ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                    }
                    .padding(.vertical, 6)
                    .padding(.horizontal, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(isCurrent ? MeeqatColors.champagneGold.opacity(0.12) : Color.clear)
                    )
                }
            }
            .padding(4)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(MeeqatColors.obsidianSurface))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(MeeqatColors.subtleBorder, lineWidth: 0.8))

            // 3-Way Window Layout Switcher Right in the Menu Bar Dropdown
            VStack(alignment: .leading, spacing: 6) {
                Text("Window Layout")
                    .font(MeeqatFonts.labelSmall(10.5))
                    .foregroundStyle(MeeqatColors.faintIvory)
                HStack(spacing: 4) {
                    ForEach(DesktopLayoutStyle.allCases) { style in
                        let active = store.settings.desktopLayoutStyle == style
                        Button {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
                                store.updateSettings { $0.desktopLayoutStyle = style }
                                if style != .minimalSanctuary {
                                    store.zenModeEnabled = false
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: style.systemImage)
                                    .font(.system(size: 10))
                                Text(style.shortName)
                                    .font(MeeqatFonts.labelSmall(11))
                            }
                            .foregroundStyle(active ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText.opacity(0.85))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(active ? MeeqatColors.champagneGold : Color.white.opacity(0.06)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Quick Toggles
            HStack {
                Toggle(store.t("all_alarms"), isOn: Binding(
                    get: { store.settings.alarmsMasterEnabled },
                    set: { store.setAlarmsMasterEnabled($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(MeeqatColors.champagneGold)
                .font(MeeqatFonts.labelSmall())
                .foregroundStyle(MeeqatColors.ivoryText)

                Spacer()

                Toggle(store.t("mute_notifications"), isOn: Binding(
                    get: { store.settings.isSilentMode },
                    set: { store.toggleGlobalSilentMode($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(MeeqatColors.champagneGold)
                .font(MeeqatFonts.labelSmall())
                .foregroundStyle(MeeqatColors.ivoryText)
            }

            HStack(spacing: 8) {
                Button(action: onOpenMainWindow) {
                    Text("Open Meeqat")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(MeeqatPrimaryButtonStyle(compact: false))

                Button(action: onQuit) {
                    Image(systemName: "power")
                }
                .buttonStyle(MeeqatSecondaryButtonStyle(compact: false))
                .help("Quit Meeqat")
            }
        }
        .padding(14)
        .frame(width: 320)
        .background(MeeqatColors.obsidianDeep)
    }
}

/// Renders all 3 Meeqat desktop widget designs using the refined translucent glass + live 4K artwork aesthetic.
struct DesktopWidgetCardView: View {
    @EnvironmentObject var store: MeeqatStore
    let style: DesktopWidgetStyle
    var onOpenApp: (() -> Void)? = nil

    var body: some View {
        let sched = store.currentSchedule
        let tz = store.settings.location.timeZone
        let visualPeriod = store.settings.dynamicSkyTheme ? sched.active.currentPrayer : .isha
        let palette = CelestialSkyPalette.forPrayer(sched.active.currentPrayer, dynamic: store.settings.dynamicSkyTheme)

        ZStack {
            GeometryReader { g in
                if let img = SceneImageCache.image(theme: store.settings.todayTheme, prayer: visualPeriod) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: g.size.width, height: g.size.height)
                        .clipped()
                        .blur(radius: 10)
                        .scaleEffect(1.08)
                } else {
                    LinearGradient(
                        colors: [palette.zenith, palette.middle, palette.horizon.opacity(0.85)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }

            LinearGradient(
                colors: [Color(hex: 0x070A14, opacity: 0.56), Color(hex: 0x070A14, opacity: 0.78)],
                startPoint: .top,
                endPoint: .bottom
            )

            switch style {
            case .smallNextPrayer:
                smallBody(sched: sched, tz: tz, accent: palette.accent)
            case .mediumDailySchedule:
                mediumBody(sched: sched, tz: tz, accent: palette.accent)
            case .stripCountdowns:
                stripBody(sched: sched, tz: tz, accent: palette.accent)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.24), MeeqatColors.champagneGold.opacity(0.28)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
        .contentShape(Rectangle())
        .onTapGesture { onOpenApp?() }
    }

    private func smallBody(sched: PrayerSchedule, tz: TimeZone, accent: Color) -> some View {
        let rem = max(0, Int(sched.active.nextPrayerStart.timeIntervalSince(store.now)))
        return VStack(alignment: .leading, spacing: 6) {
            Text(store.locationLabel(store.settings.location))
                .font(MeeqatFonts.labelSmall(10.5))
                .foregroundStyle(.white.opacity(0.78))
                .lineLimit(1)
            Spacer()
            Text(store.tf("widget_next", store.prayerName(sched.active.nextPrayer)))
                .font(MeeqatFonts.labelMedium(12))
                .foregroundStyle(accent)
            Text(FormattingHelpers.formatTime(sched.active.nextPrayerStart, timeZone: tz, locale: store.locale))
                .font(MeeqatFonts.tabularHero(26))
                .foregroundStyle(.white)
            Text(store.tf("widget_in", FormattingHelpers.formatCountdown(rem)))
                .font(MeeqatFonts.tabularTime(12.5))
                .foregroundStyle(MeeqatColors.champagneGold)
            Text(store.tf("widget_now", store.prayerName(sched.active.currentPrayer)))
                .font(MeeqatFonts.labelSmall(10.5))
                .foregroundStyle(MeeqatColors.mutedIvory)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func mediumBody(sched: PrayerSchedule, tz: TimeZone, accent: Color) -> some View {
        let rem = max(0, Int(sched.active.nextPrayerStart.timeIntervalSince(store.now)))
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(store.locationLabel(store.settings.location))
                        .font(MeeqatFonts.labelSmall(10.5))
                        .foregroundStyle(.white.opacity(0.78))
                    Text(store.tf("widget_next", "\(store.prayerName(sched.active.nextPrayer))  \(FormattingHelpers.formatTime(sched.active.nextPrayerStart, timeZone: tz, locale: store.locale))"))
                        .font(MeeqatFonts.titleMedium(13))
                        .foregroundStyle(.white)
                }
                Spacer()
                Text(store.tf("widget_in", FormattingHelpers.formatCountdown(rem)))
                    .font(MeeqatFonts.tabularTime(13))
                    .foregroundStyle(MeeqatColors.champagneGold)
            }

            let rows = [Array(PrayerType.dailyPrayers.prefix(3)), Array(PrayerType.dailyPrayers.suffix(3))]
            ForEach(0..<rows.count, id: \.self) { rowIdx in
                HStack(spacing: 8) {
                    ForEach(rows[rowIdx]) { p in
                        let current = p == sched.active.currentPrayer && store.now >= sched.today.fajr
                        VStack(spacing: 2) {
                            Text(store.prayerName(p))
                                .font(MeeqatFonts.labelSmall(10.5))
                                .foregroundStyle(current ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                            Text(FormattingHelpers.formatTime(sched.today.time(for: p), timeZone: tz, locale: store.locale))
                                .font(MeeqatFonts.tabularTime(12.5))
                                .foregroundStyle(current ? MeeqatColors.champagneGold : .white)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 8).fill(current ? MeeqatColors.champagneGold.opacity(0.18) : Color.black.opacity(0.28)))
                    }
                }
            }
        }
        .padding(14)
    }

    private func stripBody(sched: PrayerSchedule, tz: TimeZone, accent: Color) -> some View {
        HStack(spacing: 8) {
            ForEach(PrayerType.obligatoryPrayers) { p in
                let start = sched.starts[p] ?? sched.today.time(for: p)
                let startDay = CalendarDate.today(in: tz, now: start)
                let tomorrow = startDay > sched.today.localDate
                let isNext = p == sched.upcoming
                let rem = max(0, Int(start.timeIntervalSince(store.now)))

                VStack(spacing: 3) {
                    HStack(spacing: 2) {
                        Text(store.prayerName(p))
                            .font(MeeqatFonts.labelSmall(10.5))
                            .foregroundStyle(isNext ? MeeqatColors.champagneGold : .white.opacity(0.85))
                        if tomorrow {
                            Text("+1")
                                .font(MeeqatFonts.labelSmall(9))
                                .foregroundStyle(MeeqatColors.champagneGold)
                        }
                    }
                    Text(FormattingHelpers.formatTime(start, timeZone: tz, locale: store.locale, force24h: true))
                        .font(MeeqatFonts.tabularTime(15))
                        .foregroundStyle(.white)
                    Text(FormattingHelpers.formatCountdown(rem))
                        .font(MeeqatFonts.tabularTime(10.5))
                        .foregroundStyle(MeeqatColors.champagneGold)
                    Rectangle()
                        .fill(isNext ? MeeqatColors.champagneGold : Color.clear)
                        .frame(height: 2.5)
                        .clipShape(Capsule())
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .padding(.horizontal, 4)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(isNext ? 0.42 : 0.24)))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}
