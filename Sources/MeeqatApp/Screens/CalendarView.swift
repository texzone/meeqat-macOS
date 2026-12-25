import MeeqatCore
import SwiftUI

private struct MonthScheduleBlock: Identifiable {
    let ym: YearMonthValue
    let title: String
    let hasRamadan: Bool
    let rows: [TimetableDay]
    var id: String { ym.key }
}

struct CalendarView: View {
    @EnvironmentObject var store: MeeqatStore
    @Environment(\.meeqatGlassBackdrop) private var glassBackdrop
    @State private var blocks: [MonthScheduleBlock] = []
    @State private var showSyncSheet: Bool = false

    var body: some View {
        let tz = store.settings.location.timeZone
        let today = CalendarDate.today(in: tz, now: store.now)

        VStack(spacing: 0) {
            // Sticky Header
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("timetable_title"))
                        .font(MeeqatFonts.displaySerif(32))
                        .foregroundStyle(MeeqatColors.ivoryText)
                    Text("\(store.t("months_13")) · \(store.locationLabel(store.settings.location))")
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                Spacer()
                Button {
                    store.exportCsvInteractive()
                } label: {
                    Label("CSV", systemImage: "doc.text")
                }
                .buttonStyle(MeeqatSecondaryButtonStyle(compact: true, accent: true))

                Button {
                    store.exportPdfInteractive()
                } label: {
                    Label("PDF", systemImage: "doc.richtext")
                }
                .buttonStyle(MeeqatSecondaryButtonStyle(compact: true, accent: true))

                Button {
                    showSyncSheet = true
                } label: {
                    Label(store.t("sync"), systemImage: "calendar.badge.plus")
                }
                .buttonStyle(MeeqatPrimaryButtonStyle(compact: true))
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
            .background(glassBackdrop ? Color.clear : MeeqatColors.obsidianDeep)

            Rectangle().fill(MeeqatColors.hairline).frame(height: 1)

            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(blocks) { block in
                        monthCard(block: block, today: today, tz: tz)
                    }
                }
                .padding(22)
            }
        }
        .background(glassBackdrop ? Color.clear : MeeqatColors.obsidianDeep)
        .task(id: "\(store.settings.location.name)|\(store.settings.calculationMethod.rawValue)|\(store.settings.madhab.rawValue)|\(store.settings.hijri.mode.rawValue)|\(store.settings.hijri.dayOffset)|\(store.languageCode ?? "")") {
            buildBlocks()
        }
        .sheet(isPresented: $showSyncSheet) {
            CalendarSyncSheetView {
                showSyncSheet = false
            }
            .environmentObject(store)
        }
    }

    private func buildBlocks() {
        let tz = store.settings.location.timeZone
        let startMonth = YearMonthValue(from: CalendarDate.today(in: tz, now: store.now))
        let locale = store.locale
        let monthFmt = DateFormatter()
        monthFmt.locale = locale
        monthFmt.timeZone = TimeZone(secondsFromGMT: 0)!
        monthFmt.dateFormat = "LLLL yyyy"
        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(secondsFromGMT: 0)!

        blocks = (0..<timetableMonthCount).map { offset in
            let ym = startMonth.addingMonths(offset)
            let rows = TimetableBuilder.days(for: ym, settings: store.settings, locale: locale)
            let firstDate = utcCal.date(from: DateComponents(year: ym.year, month: ym.month, day: 1, hour: 12)) ?? Date()
            return MonthScheduleBlock(
                ym: ym,
                title: monthFmt.string(from: firstDate),
                hasRamadan: rows.contains(where: \.isRamadan),
                rows: rows
            )
        }
    }

    private func monthCard(block: MonthScheduleBlock, today: CalendarDate, tz: TimeZone) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(block.title)
                    .font(MeeqatFonts.headlineSerif(24))
                    .foregroundStyle(MeeqatColors.ivoryText)
                Spacer()
                if block.hasRamadan {
                    Text(store.t("ramadan"))
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.champagneGold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(MeeqatColors.champagneGold.opacity(0.16)))
                }
            }

            // Column Header
            HStack(spacing: 4) {
                Text(store.t("day")).frame(width: 40)
                Text(store.t("hijri_day")).frame(width: 48).foregroundStyle(MeeqatColors.champagneGold)
                ForEach(PrayerType.dailyPrayers) { p in
                    Text(store.prayerName(p)).frame(maxWidth: .infinity)
                }
            }
            .font(MeeqatFonts.labelSmall(11.5))
            .foregroundStyle(MeeqatColors.mutedIvory)
            .padding(.vertical, 7)
            .padding(.horizontal, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(MeeqatColors.obsidianElevated))

            // Rows
            VStack(spacing: 2) {
                ForEach(block.rows) { day in
                    if let heading = day.hijriHeading {
                        HStack(spacing: 8) {
                            Text(heading)
                                .font(MeeqatFonts.labelSmall(11.5))
                                .foregroundStyle(MeeqatColors.champagneGold)
                            Rectangle()
                                .fill(MeeqatColors.champagneGold.opacity(0.28))
                                .frame(height: 1)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 5)
                    }

                    let isToday = day.date == today
                    HStack(spacing: 4) {
                        Text("\(day.date.day)")
                            .frame(width: 40)
                            .foregroundStyle(isToday ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                            .fontWeight(isToday ? .bold : .medium)
                        Text("\(day.hijri.day)")
                            .frame(width: 48)
                            .foregroundStyle(MeeqatColors.champagneGold)
                            .fontWeight(isToday ? .bold : .medium)
                        ForEach(PrayerType.dailyPrayers) { p in
                            Text(FormattingHelpers.formatTime(day.times.time(for: p), timeZone: tz, locale: store.locale))
                                .frame(maxWidth: .infinity)
                                .foregroundStyle(isToday ? MeeqatColors.champagneGold : MeeqatColors.ivoryText.opacity(0.9))
                        }
                    }
                    .font(MeeqatFonts.tabularTime(12.5))
                    .padding(.vertical, 5)
                    .padding(.horizontal, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(isToday ? MeeqatColors.champagneGold.opacity(0.18) : (day.isRamadan ? MeeqatColors.champagneGold.opacity(0.06) : Color.clear))
                    )
                }
            }
        }
        .padding(16)
        .meeqatCard(highlighted: block.hasRamadan, radius: 20)
    }
}

struct CalendarSyncSheetView: View {
    @EnvironmentObject var store: MeeqatStore
    let onDismiss: () -> Void

    @State private var selectedPrayers: Set<PrayerType> = Set(PrayerType.obligatoryPrayers)
    @State private var monthsAhead: Int = 3
    @State private var addAlert: Bool = false
    @State private var alertMinutes: Int = 10

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(store.t("calendar_sync"))
                .font(MeeqatFonts.headlineSerif(26))
                .foregroundStyle(MeeqatColors.ivoryText)
            Text(store.t("calendar_info"))
                .font(MeeqatFonts.labelSmall())
                .foregroundStyle(MeeqatColors.mutedIvory)

            VStack(spacing: 6) {
                ForEach(PrayerType.dailyPrayers) { p in
                    let checked = selectedPrayers.contains(p)
                    Button {
                        if checked { selectedPrayers.remove(p) } else { selectedPrayers.insert(p) }
                    } label: {
                        HStack {
                            Text(store.prayerName(p))
                                .font(MeeqatFonts.bodyMedium())
                                .foregroundStyle(MeeqatColors.ivoryText)
                            Spacer()
                            Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(checked ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider().overlay(MeeqatColors.subtleBorder)

            Text(store.t("duration"))
                .font(MeeqatFonts.labelMedium())
                .foregroundStyle(MeeqatColors.ivoryText)

            HStack(spacing: 8) {
                ForEach([1, 3, 6, 12], id: \.self) { m in
                    let sel = monthsAhead == m
                    Button {
                        monthsAhead = m
                    } label: {
                        Text(store.tf("months", m))
                            .font(MeeqatFonts.labelSmall())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(sel ? MeeqatColors.champagneGold : MeeqatColors.obsidianElevated))
                            .foregroundStyle(sel ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
                    }
                    .buttonStyle(.plain)
                }
            }

            Toggle(isOn: $addAlert) {
                VStack(alignment: .leading) {
                    Text(store.t("calendar_reminder")).foregroundStyle(MeeqatColors.ivoryText)
                    Text(store.tf("reminder_early", alertMinutes)).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)
                }
            }
            .toggleStyle(.switch)
            .tint(MeeqatColors.champagneGold)

            HStack {
                Button(store.t("cancel"), action: onDismiss).buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                if store.hasSyncedCalendar {
                    Button(store.t("remove_calendar"), role: .destructive) {
                        store.removeAppleCalendar()
                        onDismiss()
                    }
                    .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                }
                Spacer()
                Button(store.t("add_calendar")) {
                    store.syncToAppleCalendar(
                        prayers: selectedPrayers,
                        monthsAhead: monthsAhead,
                        alertMinutes: addAlert ? alertMinutes : nil
                    )
                    onDismiss()
                }
                .buttonStyle(MeeqatPrimaryButtonStyle(compact: false))
                .opacity(selectedPrayers.isEmpty ? 0.45 : 1.0)
                .disabled(selectedPrayers.isEmpty)
            }
        }
        .padding(22)
        .frame(width: 440)
        .background(MeeqatColors.obsidianDeep)
    }
}
