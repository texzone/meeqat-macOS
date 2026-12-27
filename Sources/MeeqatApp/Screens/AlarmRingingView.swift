import MeeqatCore
import SwiftUI

struct AlarmRingingView: View {
    @EnvironmentObject var store: MeeqatStore
    let payload: ActiveAlarmPayload
    var preview: Bool = false
    let onDismiss: () -> Void
    let onSnooze: (SnoozeKind) -> Void

    @State private var pulse: Bool = false

    var body: some View {
        let now = store.now
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let tz = store.settings.location.timeZone
        let canSnooze = payload.deadline(kind: .standard, nowMs: nowMs) != nil
        let superDue = payload.deadline(kind: .superSnooze, nowMs: nowMs)
        let finalDue = payload.deadline(kind: .finalReminder, nowMs: nowMs)
        let statusText = payload.dynamicStatusText(at: nowMs, language: store.languageCode)
        let windowEndText: String = payload.occurrence.endMillis == Int64.max
            ? ""
            : FormattingHelpers.formatTime(Date(timeIntervalSince1970: Double(payload.occurrence.endMillis) / 1000.0), timeZone: tz, locale: store.locale)

        ZStack {
            LinearGradient(
                colors: [MeeqatColors.obsidianDeep, Color(hex: 0x121830), Color(hex: 0x1D172B)],
                startPoint: .top,
                endPoint: .bottom
            )

            // Selected Alarm Background Artwork
            if let bgImage = resolvedBackgroundImage() {
                Image(nsImage: bgImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                LinearGradient(
                    colors: [.black.opacity(0.72), .black.opacity(0.38), .black.opacity(0.86)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }

            if payload.background == .classic {
                classicHalo
            }

            VStack(spacing: preview ? 10 : 24) {
                VStack(spacing: preview ? 3 : 8) {
                    Text(store.t("alarm_title").uppercased())
                        .font(MeeqatFonts.labelSmall(preview ? 8 : 12))
                        .tracking(3)
                        .foregroundStyle(MeeqatColors.champagneGold.opacity(0.85))
                    Text(payload.prayer.arabicName)
                        .font(MeeqatFonts.arabicCalligraphy(preview ? 16 : 30))
                        .foregroundStyle(MeeqatColors.champagneGold)
                    Text(payload.prayerName)
                        .font(MeeqatFonts.displaySerif(preview ? 24 : 48))
                        .foregroundStyle(.white)
                    if !statusText.isEmpty {
                        Text(statusText)
                            .font(MeeqatFonts.labelMedium(preview ? 9 : 13))
                            .foregroundStyle(MeeqatColors.champagneGold)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, preview ? 8 : 16)
                            .padding(.vertical, preview ? 3 : 6)
                            .background(Capsule().fill(MeeqatColors.champagneGold.opacity(0.14)))
                            .overlay(Capsule().strokeBorder(MeeqatColors.champagneGold.opacity(0.35), lineWidth: 1))
                    }
                }

                Spacer()

                VStack(spacing: 4) {
                    Text(FormattingHelpers.formatTime(now, timeZone: tz, locale: store.locale))
                        .font(MeeqatFonts.tabularHero(preview ? 28 : 72))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.8), radius: 10)
                    if !windowEndText.isEmpty {
                        Text(store.tf("window_ends", windowEndText))
                            .font(MeeqatFonts.bodyMedium(preview ? 9 : 15))
                            .foregroundStyle(.white.opacity(0.88))
                    }
                }

                Spacer()

                VStack(spacing: preview ? 5 : 10) {
                    Button(action: onDismiss) {
                        Text(store.t(payload.isRepeating ? "acknowledge" : "dismiss_alarm"))
                            .font(MeeqatFonts.labelLarge(preview ? 10 : 16))
                            .tracking(1.2)
                            .frame(maxWidth: preview ? .infinity : 360)
                            .padding(.vertical, preview ? 4 : 8)
                    }
                    .buttonStyle(MeeqatPrimaryButtonStyle(compact: preview))
                    .keyboardShortcut(.return, modifiers: [])

                    snoozeRow(
                        title: canSnooze
                            ? "\(store.t("snooze")) · \(store.tf("minute_count", payload.snoozeMinutes))"
                            : store.t("snooze_exceeds"),
                        enabled: canSnooze
                    ) { onSnooze(.standard) }
                    .keyboardShortcut(.space, modifiers: [])

                    if superDue != nil {
                        snoozeRow(
                            title: "\(store.t("super_snooze")) · \(store.tf("minute_count", payload.snoozeMinutes * 2))",
                            enabled: true
                        ) { onSnooze(.superSnooze) }
                    }
                    if let finalDue {
                        let dueStr = FormattingHelpers.formatTime(Date(timeIntervalSince1970: Double(finalDue) / 1000.0), timeZone: tz, locale: store.locale)
                        snoozeRow(
                            title: "\(store.t("final_reminder")) · \(dueStr)",
                            enabled: true
                        ) { onSnooze(.finalReminder) }
                    }
                }
            }
            .padding(preview ? 14 : 36)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    private func snoozeRow(title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(MeeqatFonts.labelLarge(preview ? 9 : 14))
                .foregroundStyle(.white.opacity(enabled ? 1 : 0.5))
                .frame(maxWidth: preview ? .infinity : 360)
                .padding(.vertical, preview ? 5 : 12)
                .background(Capsule().fill(MeeqatColors.obsidianDeep.opacity(0.6)))
                .overlay(Capsule().strokeBorder(MeeqatColors.champagneGold.opacity(0.55), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private var classicHalo: some View {
        GeometryReader { geo in
            let base = min(geo.size.width, geo.size.height) * 0.32
            let scale: CGFloat = pulse ? 1.15 : 0.88
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [MeeqatColors.champagneGold.opacity(0.26), .clear], center: .center, startRadius: 0, endRadius: base * 1.45 * scale))
                    .frame(width: base * 2.9 * scale, height: base * 2.9 * scale)
                Circle()
                    .strokeBorder(MeeqatColors.champagneGold.opacity(0.32), lineWidth: 1.5)
                    .frame(width: base * 2 * scale, height: base * 2 * scale)
                Circle()
                    .strokeBorder(MeeqatColors.champagneGold.opacity(0.16), lineWidth: 1)
                    .frame(width: base * 2.48 * scale, height: base * 2.48 * scale)
            }
            .position(x: geo.size.width / 2, y: geo.size.height * 0.44)
        }
    }

    private func resolvedBackgroundImage() -> NSImage? {
        switch payload.background {
        case .classic:
            return nil
        case .prayer:
            let p = payload.dynamicSkyTheme ? payload.prayer : .isha
            return SceneImageCache.image(theme: payload.todayTheme, prayer: p)
        case .photo:
            guard let path = payload.alarmPhotoPath,
                  let cg = WallpaperRenderer.loadCGImage(from: URL(fileURLWithPath: path))
            else {
                return SceneImageCache.image(theme: payload.todayTheme, prayer: payload.prayer)
            }
            return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        case .sky:
            if let sky = NightSky.fromAssetName(payload.alarmSky),
               let cg = store.nightSkyStore.loadCGImage(sky: sky) {
                return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
            }
            return SceneImageCache.image(theme: payload.todayTheme, prayer: payload.prayer)
        }
    }
}
