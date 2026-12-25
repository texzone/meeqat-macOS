import MeeqatCore
import SwiftUI

/// Native macOS Menu Bar dropdown showing live prayer times, countdown, and quick controls.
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

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("app_name") + " · ميقات")
                        .font(MeeqatFonts.headlineSerif(20))
                        .foregroundStyle(MeeqatColors.ivoryText)
                    Text(store.locationLabel(store.settings.location))
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                Spacer()
                if store.isAthanPlaying {
                    Button {
                        store.stopPlayingAthan()
                    } label: {
                        Label(store.t("stop_audio"), systemImage: "stop.circle.fill")
                            .font(MeeqatFonts.labelSmall())
                            .foregroundStyle(MeeqatColors.coralAlert)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Active Prayer Hero Pill
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(store.prayerName(active.currentPrayer))
                        .font(MeeqatFonts.headlineSerif(22))
                        .foregroundStyle(MeeqatColors.champagneGold)
                    Spacer()
                    Text(FormattingHelpers.formatCountdown(remSec))
                        .font(MeeqatFonts.tabularTime(18))
                        .foregroundStyle(MeeqatColors.ivoryText)
                }
                Text("→ \(store.prayerName(active.nextPrayer)) · \(FormattingHelpers.formatTime(active.nextPrayerStart, timeZone: tz, locale: store.locale))")
                    .font(MeeqatFonts.labelSmall())
                    .foregroundStyle(MeeqatColors.mutedIvory)
                ProgressView(value: active.progress)
                    .tint(MeeqatColors.champagneGold)
            }
            .padding(12)
            .meeqatCard(elevated: true, highlighted: true, radius: 14)

            // 7 Prayer Times
            VStack(spacing: 4) {
                ForEach(PrayerType.todayOrder) { prayer in
                    let isCurrent = prayer == active.currentPrayer && (prayer == .qiyam || night.localDate == sched.today.localDate)
                    let time = (prayer == .qiyam) ? night.lastThirdOfTheNight : sched.today.time(for: prayer)
                    HStack {
                        Circle()
                            .fill(isCurrent ? MeeqatColors.champagneGold : Color.clear)
                            .frame(width: 6, height: 6)
                        Text(store.prayerName(prayer))
                            .font(MeeqatFonts.titleMedium(13))
                            .foregroundStyle(isCurrent ? MeeqatColors.champagneGold : MeeqatColors.ivoryText)
                        Spacer()
                        Text(FormattingHelpers.formatTime(time, timeZone: tz, locale: store.locale))
                            .font(MeeqatFonts.tabularTime(13))
                            .foregroundStyle(isCurrent ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                    }
                    .padding(.vertical, 3)
                    .padding(.horizontal, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(isCurrent ? MeeqatColors.champagneGold.opacity(0.12) : Color.clear)
                    )
                }
            }

            Divider().overlay(MeeqatColors.subtleBorder)

            // Quick toggles
            HStack {
                Toggle(store.t("all_alarms"), isOn: Binding(
                    get: { store.settings.alarmsMasterEnabled },
                    set: { store.setAlarmsMasterEnabled($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.mini)
                .font(MeeqatFonts.labelSmall())
                .foregroundStyle(MeeqatColors.ivoryText)

                Spacer()

                Toggle(store.t("mute_notifications"), isOn: Binding(
                    get: { store.settings.isSilentMode },
                    set: { store.toggleGlobalSilentMode($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.mini)
                .font(MeeqatFonts.labelSmall())
                .foregroundStyle(MeeqatColors.ivoryText)
            }

            HStack {
                Button(action: onOpenMainWindow) {
                    Text("Open Meeqat")
                        .font(MeeqatFonts.labelLarge(12.5))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(MeeqatColors.champagneGold)
                .foregroundStyle(MeeqatColors.obsidianDeep)

                Button(action: onQuit) {
                    Image(systemName: "power")
                        .padding(6)
                }
                .buttonStyle(.bordered)
                .help("Quit Meeqat")
            }
        }
        .padding(14)
        .frame(width: 310)
        .background(MeeqatColors.obsidianDeep)
    }
}

/// Renders all 3 Meeqat widget designs (Small 2x2 Next Prayer, Medium 4x2 Daily Schedule, 4x1 Countdown Strip).
struct DesktopWidgetCardView: View {
    @EnvironmentObject var store: MeeqatStore
    let style: DesktopWidgetStyle
    var onOpenApp: (() -> Void)? = nil

    var body: some View {
        let sched = store.currentSchedule
        let tz = store.settings.location.timeZone
        let palette = CelestialSkyPalette.forPrayer(sched.active.currentPrayer, dynamic: store.settings.dynamicSkyTheme)

        ZStack {
            LinearGradient(
                colors: [palette.zenith, palette.middle, palette.horizon.opacity(0.85)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Color.black.opacity(0.28)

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
                .strokeBorder(MeeqatColors.champagneGold.opacity(0.35), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { onOpenApp?() }
    }

    private func smallBody(sched: PrayerSchedule, tz: TimeZone, accent: Color) -> some View {
        let rem = max(0, Int(sched.active.nextPrayerStart.timeIntervalSince(store.now)))
        return VStack(alignment: .leading, spacing: 6) {
            Text(store.locationLabel(store.settings.location))
                .font(MeeqatFonts.labelSmall(10.5))
                .foregroundStyle(MeeqatColors.ivoryText.opacity(0.8))
                .lineLimit(1)
            Spacer()
            Text(store.tf("widget_next", store.prayerName(sched.active.nextPrayer)))
                .font(MeeqatFonts.labelMedium(12))
                .foregroundStyle(accent)
            Text(FormattingHelpers.formatTime(sched.active.nextPrayerStart, timeZone: tz, locale: store.locale))
                .font(MeeqatFonts.tabularHero(26))
                .foregroundStyle(MeeqatColors.ivoryText)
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
                        .foregroundStyle(MeeqatColors.ivoryText.opacity(0.8))
                    Text(store.tf("widget_next", "\(store.prayerName(sched.active.nextPrayer))  \(FormattingHelpers.formatTime(sched.active.nextPrayerStart, timeZone: tz, locale: store.locale))"))
                        .font(MeeqatFonts.titleMedium(13))
                        .foregroundStyle(MeeqatColors.ivoryText)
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
                                .foregroundStyle(current ? MeeqatColors.champagneGold : MeeqatColors.ivoryText)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 8).fill(current ? MeeqatColors.champagneGold.opacity(0.16) : Color.black.opacity(0.22)))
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
                            .foregroundStyle(isNext ? MeeqatColors.champagneGold : MeeqatColors.ivoryText.opacity(0.85))
                        if tomorrow {
                            Text("+1")
                                .font(MeeqatFonts.labelSmall(9))
                                .foregroundStyle(MeeqatColors.champagneGold)
                        }
                    }
                    Text(FormattingHelpers.formatTime(start, timeZone: tz, locale: store.locale, force24h: true))
                        .font(MeeqatFonts.tabularTime(15))
                        .foregroundStyle(MeeqatColors.ivoryText)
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
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(isNext ? 0.34 : 0.18)))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}
