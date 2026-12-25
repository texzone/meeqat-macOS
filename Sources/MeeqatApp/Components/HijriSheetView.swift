import MeeqatCore
import SwiftUI

struct HijriSheetView: View {
    @EnvironmentObject var store: MeeqatStore
    let referenceDate: CalendarDate
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("hijri_calendar"))
                        .font(MeeqatFonts.headlineSerif(26))
                        .foregroundStyle(MeeqatColors.ivoryText)
                    Text(HijriCalendarEngine.formatGregorian(date: referenceDate, locale: store.locale))
                        .font(MeeqatFonts.bodyMedium())
                        .foregroundStyle(MeeqatColors.mutedIvory)
                }
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(MeeqatColors.mutedIvory)
                }
                .buttonStyle(.plain)
            }

            Divider().overlay(MeeqatColors.subtleBorder)

            ForEach(HijriCalendarMode.allCases) { mode in
                let selected = store.settings.hijri.mode == mode
                let preview = HijriCalendarEngine.formatHijri(
                    gregorianDate: referenceDate,
                    mode: mode,
                    dayOffset: store.settings.hijri.clampedOffset,
                    locale: store.locale
                )
                Button {
                    store.updateHijri(mode: mode)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                            .foregroundStyle(selected ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.t(mode.labelKey))
                                .font(MeeqatFonts.titleMedium())
                                .foregroundStyle(MeeqatColors.ivoryText)
                            Text(preview)
                                .font(MeeqatFonts.bodyMedium())
                                .foregroundStyle(MeeqatColors.champagneGold)
                        }
                        Spacer()
                    }
                    .padding(12)
                    .meeqatCard(elevated: selected, highlighted: selected, radius: 14)
                }
                .buttonStyle(.plain)
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("hijri_adjust"))
                        .font(MeeqatFonts.titleMedium())
                        .foregroundStyle(MeeqatColors.ivoryText)
                    Text(store.t("moon_adjust"))
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.mutedIvory)
                }
                Spacer()
                HStack(spacing: 10) {
                    Button {
                        if store.settings.hijri.clampedOffset > -2 {
                            store.updateHijri(dayOffset: store.settings.hijri.clampedOffset - 1)
                        }
                    } label: {
                        Image(systemName: "minus")
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(MeeqatColors.obsidianCard))
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }
                    .buttonStyle(.plain)

                    let offset = store.settings.hijri.clampedOffset
                    Text(offset > 0 ? "+\(offset)" : "\(offset)")
                        .font(MeeqatFonts.tabularTime(16))
                        .foregroundStyle(MeeqatColors.ivoryText)
                        .frame(minWidth: 28)

                    Button {
                        if store.settings.hijri.clampedOffset < 2 {
                            store.updateHijri(dayOffset: store.settings.hijri.clampedOffset + 1)
                        }
                    } label: {
                        Image(systemName: "plus")
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(MeeqatColors.obsidianCard))
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(14)
            .meeqatCard(elevated: true, radius: 14)

            HStack {
                Spacer()
                Button(store.t("done"), action: onDismiss)
                    .buttonStyle(.borderedProminent)
                    .tint(MeeqatColors.champagneGold)
                    .foregroundStyle(MeeqatColors.obsidianDeep)
            }
        }
        .padding(22)
        .frame(width: 420)
        .background(MeeqatColors.obsidianDeep)
    }
}
