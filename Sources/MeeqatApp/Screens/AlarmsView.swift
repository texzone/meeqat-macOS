import MeeqatCore
import SwiftUI

struct AlarmsView: View {
    @EnvironmentObject var store: MeeqatStore
    @Environment(\.meeqatGlassBackdrop) private var glassBackdrop

    @State private var selectedRuleKey: String? = nil
    @State private var draftNewRule: PrayerAlarmRule? = nil
    @State private var sheetEditingRule: PrayerAlarmRule? = nil
    @State private var notificationPrayer: PrayerType? = nil
    @State private var editingDefaults: Bool = false
    @State private var showingOptions: Bool = false
    @State private var addingPrayerPicker: Bool = false
    @State private var confirmProfile: AlarmProfile? = nil
    @State private var travelerInfoExpanded: Bool = false
    @State private var travelerHighlighted: Bool = false

    private struct RuleRowItem: Identifiable {
        let key: String
        let prayer: PrayerType
        let idx: Int
        let rule: PrayerAlarmRule
        let managed: Bool
        var id: String { key }
    }

    var body: some View {
        let effective = store.effectiveAlarmRules
        let selectedProfile = AlarmProfile.selected(from: store.alarmRules)
        let tz = store.settings.location.timeZone
        let todayDate = CalendarDate.today(in: tz, now: store.now)

        let upcomingMap: [Int64: (skipped: ResolvedAlarmOccurrence?, scheduled: ResolvedAlarmOccurrence?)] = {
            var cache: [CalendarDate: DailyPrayerTimes] = [:]
            var map: [Int64: (skipped: ResolvedAlarmOccurrence?, scheduled: ResolvedAlarmOccurrence?)] = [:]
            for rule in effective {
                var cand = rule
                cand.enabled = true
                let first = PrayerAlarmCalculator.findNextOccurrence(
                    rule: cand, settings: store.settings, now: store.now, dayTimesCache: &cache, includeSkipped: true
                )
                let skipped = (first != nil && store.settings.skippedAlarmDates[rule.id] == first!.prayerLocalDate) ? first : nil
                let scheduled = skipped == nil ? first : PrayerAlarmCalculator.findNextOccurrence(
                    rule: cand, settings: store.settings, now: store.now, dayTimesCache: &cache
                )
                map[rule.id] = (skipped, scheduled)
            }
            return map
        }()

        let timesMap: [Int64: Date] = Dictionary(uniqueKeysWithValues: effective.compactMap { rule in
            let pending = store.pendingRepeats.first { $0.forRule(rule.id) }?.at
            guard let date = pending ?? upcomingMap[rule.id]?.scheduled?.triggerAt else { return nil }
            return (rule.id, date)
        })

        let nextRule = effective
            .filter { $0.enabled && timesMap[$0.id] != nil }
            .min { timesMap[$0.id]! < timesMap[$1.id]! }

        let nextSummary: String = {
            if !store.settings.alarmsMasterEnabled { return store.t("alarms_paused") }
            guard let nextRule, let at = timesMap[nextRule.id] else { return store.t("edit_time_hint") }
            let name = store.prayerName(nextRule.prayer)
            let ringDate = CalendarDate.today(in: tz, now: at)
            let dayPart = ringDate == todayDate ? "" : "\(HijriCalendarEngine.formatShortGregorian(date: ringDate, locale: store.locale)) · "
            return "\(store.tf("widget_next", name)) · \(dayPart)\(FormattingHelpers.formatTime(at, timeZone: tz, locale: store.locale))"
        }()

        let rowItems: [RuleRowItem] = PrayerType.alarmOrder.flatMap { prayer -> [RuleRowItem] in
            let rules = effective.filter { $0.prayer == prayer }
            let rows = rules.isEmpty ? [store.alarmDefaults.newRule(for: prayer)] : rules
            return rows.enumerated().map { idx, rule in
                let managed = store.settings.travelerMode && TravelerAlarms.controls(prayer: prayer, primary: idx == 0)
                let key = rule.id != 0 ? "rule-\(rule.id)" : "blank-\(prayer.rawValue)-\(idx)"
                return RuleRowItem(key: key, prayer: prayer, idx: idx, rule: rule, managed: managed)
            }
        }

        let activeInspectorItem: RuleRowItem? = {
            if let draft = draftNewRule {
                return RuleRowItem(key: "new-\(draft.prayer.rawValue)", prayer: draft.prayer, idx: 99, rule: draft, managed: false)
            }
            if let key = selectedRuleKey, let match = rowItems.first(where: { $0.key == key }) {
                return match
            }
            return rowItems.first(where: { $0.rule.enabled })
                ?? rowItems.first(where: { $0.rule.id != 0 })
                ?? rowItems.first
        }()

        GeometryReader { geo in
            let wideInspector = geo.size.width >= 820

            VStack(spacing: 0) {
                // Compact macOS Toolbar Header
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.t("prayer_alarms_title"))
                            .font(MeeqatFonts.headlineSerif(28))
                            .foregroundStyle(MeeqatColors.ivoryText)
                        Text(nextSummary)
                            .font(MeeqatFonts.labelMedium(12.5))
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }
                    Spacer()

                    Button {
                        editingDefaults = true
                    } label: {
                        Label(store.t("alarm_defaults"), systemImage: "slider.horizontal.3")
                    }
                    .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))

                    Button {
                        showingOptions = true
                    } label: {
                        Label(store.t("sounds_options"), systemImage: "speaker.wave.2")
                    }
                    .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))

                    Button {
                        addingPrayerPicker = true
                    } label: {
                        Label(store.t("add_alarm"), systemImage: "plus")
                    }
                    .buttonStyle(MeeqatPrimaryButtonStyle(compact: true))

                    Toggle("", isOn: Binding(
                        get: { store.settings.alarmsMasterEnabled },
                        set: { store.setAlarmsMasterEnabled($0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(MeeqatColors.champagneGold)
                    .help(store.t("all_alarms"))
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 12)

                // Compact Profiles + Traveler Row
                Group {
                    if wideInspector {
                        HStack(alignment: .top, spacing: 12) {
                            alarmProfileCard(selected: selectedProfile)
                                .frame(maxWidth: .infinity)
                            travelerCard
                                .frame(width: min(360, geo.size.width * 0.38))
                        }
                    } else {
                        VStack(spacing: 10) {
                            alarmProfileCard(selected: selectedProfile)
                            travelerCard
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 14)

                // Master-Detail 2-Column Split (Wide) or List (Narrow)
                if wideInspector {
                    HStack(alignment: .top, spacing: 16) {
                        // Left Master Rules List
                        ScrollView {
                            rulesListCard(
                                rowItems: rowItems,
                                activeKey: activeInspectorItem?.key,
                                timesMap: timesMap,
                                upcomingMap: upcomingMap,
                                tz: tz,
                                wideInspector: true
                            )
                        }
                        .frame(width: max(360, min(460, geo.size.width * 0.44)))

                        // Right Live Inline Rule Inspector (pinned Save footer!)
                        if let item = activeInspectorItem {
                            let canDelete = item.rule.id != 0 && (store.alarmRules.filter { $0.prayer == item.rule.prayer }.count > 1 || !item.rule.prayer.isObligatory)
                            let original = store.alarmRules.first { $0.id == item.rule.id }
                            AlarmRuleEditorContent(
                                initial: item.rule,
                                managed: item.managed,
                                inline: true,
                                onSave: { updated in
                                    saveRule(updated, original: original, managed: item.managed, initial: item.rule)
                                    draftNewRule = nil
                                    if updated.id != 0 {
                                        selectedRuleKey = "rule-\(updated.id)"
                                    }
                                },
                                onDelete: canDelete ? {
                                    store.deleteAlarmRule(item.rule.id)
                                    selectedRuleKey = nil
                                } : nil,
                                onDismiss: draftNewRule != nil ? { draftNewRule = nil } : nil
                            )
                            .id("\(item.key)-\(item.rule.enabled)-\(item.rule.timingMode.rawValue)-\(item.rule.value)-\(item.rule.weekdayMask)-\(item.rule.repeatMinutes)-\(item.rule.sound?.rawValue ?? "")")
                            .meeqatCard(radius: 18)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 18)
                } else {
                    ScrollView {
                        rulesListCard(
                            rowItems: rowItems,
                            activeKey: nil,
                            timesMap: timesMap,
                            upcomingMap: upcomingMap,
                            tz: tz,
                            wideInspector: false
                        )
                        .padding(.horizontal, 22)
                        .padding(.bottom, 22)
                    }
                }
            }
        }
        .background(glassBackdrop ? Color.clear : MeeqatColors.obsidianDeep)
        .onAppear {
            if store.settings.suggestTravelerMode {
                travelerHighlighted = true
                store.markTravelerPromptSeen()
            }
        }
        .onDisappear {
            travelerInfoExpanded = false
        }
        .sheet(isPresented: $editingDefaults) {
            AlarmDefaultsSheetView(initial: store.alarmDefaults) { updated in
                store.applyAlarmDefaults(updated)
                editingDefaults = false
            } onCancel: {
                editingDefaults = false
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $showingOptions) {
            SoundsAndOptionsSheetView(onClose: { showingOptions = false })
                .environmentObject(store)
        }
        .sheet(item: $notificationPrayer) { prayer in
            PerPrayerNotificationSheet(prayer: prayer) { notificationPrayer = nil }
                .environmentObject(store)
        }
        .sheet(item: $sheetEditingRule) { draft in
            let canDelete = draft.id != 0 && (store.alarmRules.filter { $0.prayer == draft.prayer }.count > 1 || !draft.prayer.isObligatory)
            let original = store.alarmRules.first { $0.id == draft.id }
            let managed = store.settings.travelerMode && TravelerAlarms.controls(
                prayer: draft.prayer,
                primary: store.alarmRules.first(where: { $0.prayer == draft.prayer })?.id == draft.id
            )
            AlarmRuleEditorSheet(
                initial: draft,
                managed: managed,
                onSave: { updated in
                    saveRule(updated, original: original, managed: managed, initial: draft)
                    sheetEditingRule = nil
                },
                onDelete: canDelete ? {
                    store.deleteAlarmRule(draft.id)
                    sheetEditingRule = nil
                } : nil,
                onDismiss: { sheetEditingRule = nil }
            )
            .environmentObject(store)
        }
        .confirmationDialog(store.t("add_alarm"), isPresented: $addingPrayerPicker) {
            ForEach(PrayerType.alarmOrder) { prayer in
                Button(store.prayerName(prayer)) {
                    var rule = store.alarmDefaults.newRule(for: prayer)
                    rule.enabled = true
                    rule.value = 0
                    draftNewRule = rule
                    selectedRuleKey = "new-\(prayer.rawValue)"
                }
            }
            Button(store.t("cancel"), role: .cancel) {}
        }
        .alert(
            store.t(selectedProfile == nil ? "replace_profile" : "resume_alarms"),
            isPresented: Binding(get: { confirmProfile != nil }, set: { if !$0 { confirmProfile = nil } })
        ) {
            if let target = confirmProfile {
                Button(store.tf("use_profile", store.t(target.titleKey))) {
                    confirmProfile = nil
                    store.applyAlarmProfile(target)
                }
            }
            Button(store.t("cancel"), role: .cancel) { confirmProfile = nil }
        } message: {
            if let target = confirmProfile {
                let extra = store.settings.alarmsMasterEnabled ? "" : " \(store.t("resume_hint"))"
                Text(store.tf("profile_effect", store.t(target.titleKey)) + extra)
            }
        }
    }

    private func saveRule(_ updated: PrayerAlarmRule, original: PrayerAlarmRule?, managed: Bool, initial: PrayerAlarmRule) {
        if !managed {
            store.saveAlarmRule(updated)
        } else if original == nil || updated != initial {
            var kept = updated
            kept.enabled = original?.enabled ?? false
            store.saveAlarmRule(kept)
        }
    }

    private func rulesListCard(
        rowItems: [RuleRowItem],
        activeKey: String?,
        timesMap: [Int64: Date],
        upcomingMap: [Int64: (skipped: ResolvedAlarmOccurrence?, scheduled: ResolvedAlarmOccurrence?)],
        tz: TimeZone,
        wideInspector: Bool
    ) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(store.t("custom_profile"))
                    .font(MeeqatFonts.labelLarge(12))
                    .foregroundStyle(MeeqatColors.mutedIvory)
                Spacer()
                Text(store.t("notify"))
                    .font(MeeqatFonts.labelSmall(11))
                    .foregroundStyle(MeeqatColors.faintIvory)
                    .frame(width: 44)
                Text(store.t("alarm"))
                    .font(MeeqatFonts.labelSmall(11))
                    .foregroundStyle(MeeqatColors.faintIvory)
                    .frame(width: 48)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            ForEach(Array(rowItems.enumerated()), id: \.element.id) { index, item in
                let prayer = item.prayer
                let rule = item.rule
                let name = store.prayerName(prayer)
                let cfg = store.settings.notificationConfig(for: prayer)
                let pending = store.pendingRepeats.first { $0.forRule(rule.id) }
                let title = item.idx == 0 ? name : (rule.label.isEmpty ? "\(name) · \(item.idx + 1)" : rule.label)
                let timeStr = timesMap[rule.id].map { FormattingHelpers.formatTime($0, timeZone: tz, locale: store.locale) }
                let timingText: String? = {
                    if prayer == .qiyam && rule.id == 0 { return store.t("last_third_night") }
                    if rule.id == 0 { return nil }
                    return store.ruleDescription(rule)
                }()
                let isSelected = wideInspector && activeKey == item.key

                if index > 0 {
                    Rectangle().fill(MeeqatColors.hairline).frame(height: 1).padding(.horizontal, 12)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Button {
                            if wideInspector {
                                draftNewRule = nil
                                selectedRuleKey = item.key
                            } else {
                                sheetEditingRule = rule
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Text(title)
                                        .font(MeeqatFonts.titleMedium(14))
                                        .foregroundStyle(isSelected ? MeeqatColors.champagneGold : MeeqatColors.ivoryText)
                                    if item.idx == 0 && title != prayer.arabicName {
                                        Text(prayer.arabicName)
                                            .font(MeeqatFonts.arabicCalligraphy(13))
                                            .foregroundStyle(MeeqatColors.faintIvory)
                                    }
                                }
                                let parts: [String] = [
                                    timeStr ?? (rule.id == 0 ? store.t("add_alarm") : store.t("select_days")),
                                    timingText,
                                    (rule.id != 0 && rule.repeatMinutes > 0) ? repeatIntervalLabel(rule.repeatMinutes) : nil,
                                ].compactMap { $0 }
                                Text(parts.joined(separator: " · "))
                                    .font(MeeqatFonts.labelSmall(11.5))
                                    .foregroundStyle(rule.enabled && store.settings.alarmsMasterEnabled ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if item.idx == 0 && prayer != .qiyam {
                            Button {
                                notificationPrayer = prayer
                            } label: {
                                let icon = cfg.athanAlertEnabled ? "bell.badge.fill" : (cfg.reminderEnabled ? "bell.fill" : "bell.slash")
                                Image(systemName: icon)
                                    .font(.system(size: 13.5))
                                    .foregroundStyle((cfg.athanAlertEnabled || cfg.reminderEnabled) ? MeeqatColors.champagneGold : MeeqatColors.faintIvory)
                                    .frame(width: 44, height: 30)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Spacer().frame(width: 44)
                        }

                        HStack(spacing: 4) {
                            if item.managed {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 10))
                                    .foregroundStyle(MeeqatColors.champagneGold)
                            }
                            Toggle("", isOn: Binding(
                                get: { rule.enabled },
                                set: { store.toggleAlarmRule(rule, enabled: $0) }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                            .tint(MeeqatColors.champagneGold)
                            .disabled(!store.settings.alarmsMasterEnabled || item.managed)
                        }
                        .frame(width: 48)
                    }

                    if let pending {
                        Button {
                            store.acknowledgeRepeat(key: pending.key)
                        } label: {
                            Text(store.t(pending.snoozed ? "dismiss_alarm" : "ack_alarm"))
                                .font(MeeqatFonts.labelSmall(11))
                                .foregroundStyle(MeeqatColors.champagneGold)
                        }
                        .buttonStyle(.plain)
                    } else if rule.enabled && store.settings.alarmsMasterEnabled {
                        let entry = upcomingMap[rule.id]
                        let skipped = entry?.skipped
                        let target = skipped ?? entry?.scheduled
                        if let target, target.triggerAt > store.now {
                            let dateText = HijriCalendarEngine.formatShortGregorian(date: target.ringLocalDate, locale: store.locale)
                            let detail = "\(dateText) · \(FormattingHelpers.formatTime(target.triggerAt, timeZone: tz, locale: store.locale))"
                            HStack {
                                Text(skipped != nil ? store.tf("alarm_skipped", detail) : detail)
                                    .font(MeeqatFonts.labelSmall(10.5))
                                    .foregroundStyle(skipped != nil ? MeeqatColors.champagneGold : MeeqatColors.faintIvory)
                                Spacer()
                                Button {
                                    store.updateSettings { curr in
                                        if skipped != nil {
                                            curr.skippedAlarmDates.removeValue(forKey: rule.id)
                                        } else {
                                            curr.skippedAlarmDates[rule.id] = target.prayerLocalDate
                                        }
                                    }
                                } label: {
                                    Text(store.t(skipped != nil ? "undo" : "skip_next"))
                                        .font(MeeqatFonts.labelSmall(10.5))
                                        .foregroundStyle(MeeqatColors.champagneGold)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if item.idx == 0, let pendingNotif = store.pendingRepeats.first(where: { $0.forNotification(prayer) }) {
                        Button {
                            store.acknowledgeRepeat(key: pendingNotif.key)
                        } label: {
                            Text("\(store.t("ack_notification")) · \(FormattingHelpers.formatTime(pendingNotif.at, timeZone: tz, locale: store.locale))")
                                .font(MeeqatFonts.labelSmall(10.5))
                                .foregroundStyle(MeeqatColors.champagneGold)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .meeqatHoverRow(selected: isSelected, radius: 10)
                .padding(.horizontal, 4)
            }
        }
        .padding(.bottom, 6)
        .meeqatCard(radius: 18)
    }

    private var travelerCard: some View {
        let home = store.settings.homeBase
        let distKm = home.map { Int($0.distanceMeters(to: store.settings.location) / 1000.0) }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "airplane.departure")
                    .font(.system(size: 13))
                    .foregroundStyle(MeeqatColors.champagneGold)
                Text(store.t("traveler_mode"))
                    .font(MeeqatFonts.titleMedium(13.5))
                    .foregroundStyle(MeeqatColors.ivoryText)
                Spacer()
                Button {
                    travelerInfoExpanded.toggle()
                    travelerHighlighted = false
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 12.5))
                        .foregroundStyle(travelerInfoExpanded ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                }
                .buttonStyle(.plain)

                Toggle("", isOn: Binding(
                    get: { store.settings.travelerMode },
                    set: {
                        travelerHighlighted = false
                        store.setTravelerMode($0)
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(MeeqatColors.champagneGold)
            }

            if travelerInfoExpanded {
                Text(store.t("traveler_explanation"))
                    .font(MeeqatFonts.labelSmall(11.5))
                    .foregroundStyle(MeeqatColors.ivoryText.opacity(0.88))
            }

            if travelerHighlighted || store.settings.travelerMode {
                let msg = travelerHighlighted
                    ? store.t("traveler_suggestion")
                    : (!store.settings.alarmsMasterEnabled ? store.t("alarms_paused") : store.t("traveler_active"))
                Text(msg)
                    .font(MeeqatFonts.labelSmall(11))
                    .foregroundStyle(MeeqatColors.champagneGold)
            }

            Button {
                store.showingHomePicker = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "house")
                        .font(.system(size: 11))
                        .foregroundStyle(MeeqatColors.mutedIvory)
                    Text(home.map { store.locationLabel($0) } ?? store.t("set_home"))
                        .font(MeeqatFonts.labelSmall(11.5))
                        .foregroundStyle(MeeqatColors.ivoryText.opacity(0.88))
                        .lineLimit(1)
                    Spacer()
                    if let distKm {
                        Text(store.tf("home_distance", distKm))
                            .font(MeeqatFonts.labelSmall(11))
                            .foregroundStyle(travelerHighlighted ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10))
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .meeqatCard(elevated: travelerHighlighted, highlighted: store.settings.travelerMode || travelerHighlighted, radius: 14)
    }

    private func alarmProfileCard(selected: AlarmProfile?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(store.t("alarm_profiles"))
                    .font(MeeqatFonts.titleMedium(13.5))
                    .foregroundStyle(MeeqatColors.ivoryText)
                Spacer()
                if store.canUndoProfile {
                    Button {
                        store.undoAlarmProfile()
                    } label: {
                        Label(store.t("undo"), systemImage: "arrow.uturn.backward")
                            .font(MeeqatFonts.labelSmall(11.5))
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 6) {
                ForEach(AlarmProfile.allCases) { profile in
                    let active = profile == selected
                    let amount = profile == .punctual ? "+\(store.tf("minute_count", 15))" : "\(profile.value)%"
                    Button {
                        if !store.settings.alarmsMasterEnabled || (selected == nil && store.alarmRules.contains { $0.prayer.isObligatory }) {
                            confirmProfile = profile
                        } else {
                            store.applyAlarmProfile(profile)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(store.t(profile.titleKey))
                                .font(MeeqatFonts.labelMedium(12))
                            Text(amount)
                                .font(MeeqatFonts.labelSmall(10.5))
                                .opacity(0.8)
                        }
                        .foregroundStyle(active ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(active ? MeeqatColors.champagneGold : Color.white.opacity(0.06))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            let descKey: String = {
                switch selected {
                case .punctual: return "desc_punctual"
                case .balanced: return "desc_balanced"
                case .delayed: return "desc_delayed"
                case nil: return "desc_custom"
                }
            }()
            Text(store.t(descKey))
                .font(MeeqatFonts.labelSmall(11))
                .foregroundStyle(MeeqatColors.mutedIvory)
                .lineLimit(1)
        }
        .padding(12)
        .meeqatCard(radius: 14)
    }

    private func repeatIntervalLabel(_ minutes: Int) -> String {
        minutes == 1 ? store.t("every_minute") : store.tf("every_n", minutes)
    }
}

// MARK: - Supporting Controls & Sheets

struct WeekdayPickerRow: View {
    @EnvironmentObject var store: MeeqatStore
    @Binding var mask: Int

    var body: some View {
        let narrow = store.locale.calendar.veryShortWeekdaySymbols
        VStack(alignment: .leading, spacing: 6) {
            Text(store.t("alarm_days"))
                .font(MeeqatFonts.labelMedium())
                .foregroundStyle(MeeqatColors.ivoryText)
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { idx in
                    let on = WeekdayMask.isEnabled(mask, sundayZeroIndex: idx)
                    Button {
                        mask = WeekdayMask.toggle(mask, sundayZeroIndex: idx)
                    } label: {
                        Text(idx < narrow.count ? narrow[idx] : "\(idx)")
                            .font(MeeqatFonts.labelLarge())
                            .foregroundStyle(on ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .background(RoundedRectangle(cornerRadius: 8).fill(on ? MeeqatColors.champagneGold : Color.white.opacity(0.07)))
                    }
                    .buttonStyle(.plain)
                }
            }
            if mask == WeekdayMask.empty {
                Text(store.t("select_day"))
                    .font(MeeqatFonts.labelSmall())
                    .foregroundStyle(MeeqatColors.champagneGold)
            }
        }
    }
}

struct AlarmDefaultsSheetView: View {
    @EnvironmentObject var store: MeeqatStore
    let initial: AlarmDefaults
    let onApply: (AlarmDefaults) -> Void
    let onCancel: () -> Void

    @State private var days: Int
    @State private var repeating: Bool
    @State private var intervalText: String

    init(initial: AlarmDefaults, onApply: @escaping (AlarmDefaults) -> Void, onCancel: @escaping () -> Void) {
        self.initial = initial
        self.onApply = onApply
        self.onCancel = onCancel
        _days = State(initialValue: initial.weekdayMask)
        _repeating = State(initialValue: initial.repeatMinutes > 0)
        _intervalText = State(initialValue: String(initial.repeatMinutes > 0 ? initial.repeatMinutes : defaultRepeatMinutes))
    }

    var body: some View {
        let parsed = Int(intervalText) ?? 0
        let valid = !repeating || (1...maxRepeatMinutes).contains(parsed)

        VStack(alignment: .leading, spacing: 14) {
            Text(store.t("alarm_defaults"))
                .font(MeeqatFonts.headlineSerif(26))
                .foregroundStyle(MeeqatColors.ivoryText)

            WeekdayPickerRow(mask: $days)

            Toggle(store.t("repeat_alarm"), isOn: $repeating)
                .toggleStyle(.switch)
                .tint(MeeqatColors.champagneGold)
                .foregroundStyle(MeeqatColors.ivoryText)

            if repeating {
                HStack {
                    Text(store.t("interval_minutes"))
                        .font(MeeqatFonts.bodyMedium())
                        .foregroundStyle(MeeqatColors.mutedIvory)
                    Spacer()
                    TextField("5", text: $intervalText)
                        .frame(width: 80)
                        .textFieldStyle(.roundedBorder)
                }
                Text(valid ? store.t("repeat_ack") : store.tf("interval_error", maxRepeatMinutes))
                    .font(MeeqatFonts.labelSmall())
                    .foregroundStyle(valid ? MeeqatColors.mutedIvory : MeeqatColors.coralAlert)
            }

            Text(store.t("default_explanation"))
                .font(MeeqatFonts.bodyMedium(12.5))
                .foregroundStyle(MeeqatColors.mutedIvory)

            HStack {
                Button(store.t("cancel"), action: onCancel)
                    .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                Spacer()
                Button(store.t("apply_all")) {
                    onApply(AlarmDefaults(weekdayMask: days, repeatMinutes: repeating ? parsed : 0))
                }
                .buttonStyle(MeeqatPrimaryButtonStyle(compact: false))
                .opacity((days == WeekdayMask.empty || !valid) ? 0.45 : 1.0)
                .disabled(days == WeekdayMask.empty || !valid)
            }
        }
        .padding(22)
        .frame(width: 420)
        .background(MeeqatColors.obsidianDeep)
    }
}

struct SoundsAndOptionsSheetView: View {
    @EnvironmentObject var store: MeeqatStore
    let onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(store.t("default_sounds"))
                        .font(MeeqatFonts.headlineSerif(26))
                        .foregroundStyle(MeeqatColors.ivoryText)
                    Spacer()
                    Button(store.t("done"), action: onClose)
                        .buttonStyle(MeeqatPrimaryButtonStyle(compact: true))
                }

                AlarmSoundPickerRow(
                    selectedSound: store.settings.alarmSound,
                    allowDefault: false,
                    playback: store.settings.alarmPlaybackDuration
                ) { sound, duration in
                    if let sound {
                        store.updateSettings {
                            $0.alarmSound = sound
                            if let duration { $0.alarmPlaybackDuration = duration }
                        }
                    }
                }

                NotificationSoundPickerRow(
                    selectedSound: store.settings.notificationSound,
                    allowDefault: false,
                    muted: false,
                    playback: store.settings.playbackDuration
                ) { sound, _, duration in
                    if let sound {
                        store.updateSettings {
                            $0.notificationSound = sound
                            if let duration { $0.playbackDuration = duration }
                        }
                    }
                }

                Text(store.t("sounds_per_prayer"))
                    .font(MeeqatFonts.bodyMedium(12.5))
                    .foregroundStyle(MeeqatColors.mutedIvory)

                Divider().overlay(MeeqatColors.subtleBorder)

                Picker(store.t("end_isha"), selection: Binding(
                    get: { store.settings.ishaWindowEndMode },
                    set: { mode in store.updateSettings { $0.ishaWindowEndMode = mode } }
                )) {
                    ForEach(IshaWindowEndMode.allCases) { mode in
                        Text(store.t(mode.labelKey)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Button {
                    store.scheduleTestAlarm5s()
                } label: {
                    Text("\(store.t("test_alarm")) · 5 s")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(MeeqatSecondaryButtonStyle(accent: true))
            }
            .padding(22)
        }
        .frame(width: 480, height: 420)
        .background(MeeqatColors.obsidianDeep)
    }
}

struct PerPrayerNotificationSheet: View {
    @EnvironmentObject var store: MeeqatStore
    let prayer: PrayerType
    let onClose: () -> Void

    var body: some View {
        let cfg = store.settings.notificationConfig(for: prayer)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(store.prayerName(prayer))
                    .font(MeeqatFonts.headlineSerif(26))
                    .foregroundStyle(MeeqatColors.ivoryText)
                Spacer()
                Button(store.t("done"), action: onClose)
                    .buttonStyle(MeeqatPrimaryButtonStyle(compact: true))
            }

            PrayerNotificationControlsView(prayer: prayer, cfg: cfg)
        }
        .padding(22)
        .frame(width: 480)
        .background(MeeqatColors.obsidianDeep)
    }
}

struct PrayerNotificationControlsView: View {
    @EnvironmentObject var store: MeeqatStore
    let prayer: PrayerType
    let cfg: PerPrayerNotificationConfig

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: Binding(
                get: { cfg.athanAlertEnabled },
                set: { on in store.updatePrayerNotification(prayer) { $0.athanAlertEnabled = on } }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("prayer_notification"))
                        .font(MeeqatFonts.titleMedium())
                        .foregroundStyle(MeeqatColors.ivoryText)
                    Text(store.t("independent_alarm"))
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.mutedIvory)
                }
            }
            .toggleStyle(.switch)
            .tint(MeeqatColors.champagneGold)

            if cfg.athanAlertEnabled {
                NotificationSoundPickerRow(
                    selectedSound: cfg.soundOverride,
                    allowDefault: true,
                    muted: !cfg.athanSoundEnabled,
                    playback: cfg.playbackOverride
                ) { sound, muted, duration in
                    store.updatePrayerNotification(prayer) {
                        if muted {
                            $0.athanSoundEnabled = false
                        } else {
                            $0.athanSoundEnabled = true
                            $0.soundOverride = sound
                            $0.playbackOverride = duration
                        }
                    }
                }

                HStack {
                    Toggle(store.t("repeat_notification"), isOn: Binding(
                        get: { cfg.repeatMinutes > 0 },
                        set: { on in store.updatePrayerNotification(prayer) { $0.repeatMinutes = on ? defaultRepeatMinutes : 0 } }
                    ))
                    .toggleStyle(.switch)
                    .tint(MeeqatColors.champagneGold)
                    .foregroundStyle(MeeqatColors.ivoryText)

                    if cfg.repeatMinutes > 0 {
                        Stepper(
                            "\(cfg.repeatMinutes) min",
                            value: Binding(
                                get: { cfg.repeatMinutes },
                                set: { v in store.updatePrayerNotification(prayer) { $0.repeatMinutes = v } }
                            ),
                            in: 1...maxRepeatMinutes
                        )
                        .foregroundStyle(MeeqatColors.champagneGold)
                    }
                }
            }

            Divider().overlay(MeeqatColors.subtleBorder)

            Toggle(isOn: Binding(
                get: { cfg.reminderEnabled },
                set: { on in store.updatePrayerNotification(prayer) { $0.reminderEnabled = on } }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("early_reminder"))
                        .font(MeeqatFonts.titleMedium())
                        .foregroundStyle(MeeqatColors.ivoryText)
                    Text(store.t("one_before"))
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.mutedIvory)
                }
            }
            .toggleStyle(.switch)
            .tint(MeeqatColors.champagneGold)

            if cfg.reminderEnabled {
                HStack(spacing: 8) {
                    ForEach([5, 10, 15, 30], id: \.self) { mins in
                        let sel = cfg.reminderMinutesBefore == mins
                        Button {
                            store.updatePrayerNotification(prayer) { $0.reminderMinutesBefore = mins }
                        } label: {
                            Text(store.tf("minute_count", mins))
                                .font(MeeqatFonts.labelMedium())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(sel ? MeeqatColors.champagneGold : Color.white.opacity(0.08)))
                                .foregroundStyle(sel ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .meeqatCard(radius: 16)
    }
}

/// Reusable alarm rule editor used both inline in the 2-column macOS Inspector and inside the narrow modal sheet.
struct AlarmRuleEditorContent: View {
    @EnvironmentObject var store: MeeqatStore
    let initial: PrayerAlarmRule
    let managed: Bool
    let inline: Bool
    let onSave: (PrayerAlarmRule) -> Void
    let onDelete: (() -> Void)?
    let onDismiss: (() -> Void)?

    @State private var enabled: Bool
    @State private var mode: AlarmTimingMode
    @State private var value: Int
    @State private var weekdayMask: Int
    @State private var sound: MeeqatSound?
    @State private var playbackDuration: AlarmPlaybackDuration?
    @State private var crescendo: Bool
    @State private var snoozeMinutes: Int
    @State private var repeatMinutes: Int
    @State private var label: String

    init(
        initial: PrayerAlarmRule,
        managed: Bool,
        inline: Bool,
        onSave: @escaping (PrayerAlarmRule) -> Void,
        onDelete: (() -> Void)?,
        onDismiss: (() -> Void)?
    ) {
        self.initial = initial
        self.managed = managed
        self.inline = inline
        self.onSave = onSave
        self.onDelete = onDelete
        self.onDismiss = onDismiss
        _enabled = State(initialValue: managed ? (initial.id != 0 && initial.enabled) : (initial.enabled || initial.id == 0))
        _mode = State(initialValue: initial.timingMode)
        _value = State(initialValue: initial.value)
        _weekdayMask = State(initialValue: initial.weekdayMask)
        _sound = State(initialValue: initial.sound)
        _playbackDuration = State(initialValue: initial.playbackDuration)
        _crescendo = State(initialValue: initial.crescendo)
        _snoozeMinutes = State(initialValue: initial.snoozeMinutes)
        _repeatMinutes = State(initialValue: initial.repeatMinutes)
        _label = State(initialValue: initial.label)
    }

    var body: some View {
        let tz = store.settings.location.timeZone
        let today = CalendarDate.today(in: tz, now: store.now)
        let qiyam = initial.prayer == .qiyam
        let firstDate = qiyam ? today.addingDays(-1) : today
        let d0 = PrayerCalculationEngine.calculateDay(date: firstDate, settings: store.settings)
        let d1 = PrayerCalculationEngine.calculateDay(date: firstDate.addingDays(1), settings: store.settings)
        let d2 = PrayerCalculationEngine.calculateDay(date: firstDate.addingDays(2), settings: store.settings)

        let draft = PrayerAlarmRule(
            id: initial.id, prayer: initial.prayer, enabled: enabled, timingMode: mode, value: value,
            weekdayMask: weekdayMask, sound: sound, playbackDuration: playbackDuration,
            vibrate: initial.vibrate, crescendo: crescendo, snoozeMinutes: snoozeMinutes,
            label: label, repeatMinutes: repeatMinutes
        )
        let todayPreview = PrayerAlarmCalculator.evaluateForDay(rule: draft, dayTimes: d0, nextDayTimes: d1, ishaEndMode: store.settings.ishaWindowEndMode, timeZone: tz)
        let tomorrowPreview = PrayerAlarmCalculator.evaluateForDay(rule: draft, dayTimes: d1, nextDayTimes: d2, ishaEndMode: store.settings.ishaWindowEndMode, timeZone: tz)
        let range: ClosedRange<Int> = {
            switch mode {
            case .minutesBeforeEnd: return 1...180
            case .percentElapsed: return 1...99
            case .offsetFromStart: return -180...180
            }
        }()

        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            if inline {
                                Text(initial.id == 0 ? "NEW RULE INSPECTOR" : "RULE INSPECTOR")
                                    .font(MeeqatFonts.labelSmall(10))
                                    .foregroundStyle(MeeqatColors.champagneGold)
                            }
                            Text(store.tf("alarm_for", store.prayerName(initial.prayer)))
                                .font(MeeqatFonts.headlineSerif(24))
                                .foregroundStyle(MeeqatColors.ivoryText)
                        }
                        Spacer()
                        Toggle("", isOn: $enabled)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .tint(MeeqatColors.champagneGold)
                            .disabled(managed)
                    }

            if managed {
                Text(store.t("traveler_managed"))
                    .font(MeeqatFonts.labelSmall())
                    .foregroundStyle(MeeqatColors.champagneGold)
            }

            // Live Today/Tomorrow Preview Strip
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(dayName(todayPreview.ringLocalDate, today: today))
                            .font(MeeqatFonts.labelSmall(11))
                            .foregroundStyle(MeeqatColors.mutedIvory)
                        Text(FormattingHelpers.formatTime(todayPreview.triggerAt, timeZone: tz, locale: store.locale))
                            .font(MeeqatFonts.tabularHero(22))
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(dayName(tomorrowPreview.ringLocalDate, today: today))
                            .font(MeeqatFonts.labelSmall(11))
                            .foregroundStyle(MeeqatColors.mutedIvory)
                        Text(FormattingHelpers.formatTime(tomorrowPreview.triggerAt, timeZone: tz, locale: store.locale))
                            .font(MeeqatFonts.tabularTime(17))
                            .foregroundStyle(MeeqatColors.ivoryText)
                    }
                }
                let startLbl = qiyam ? store.t("last_third") : store.t("start")
                let endLbl = initial.prayer == .fajr ? store.t("prayer_sunrise") : (qiyam ? store.t("prayer_fajr") : store.t("end"))
                Text("\(startLbl) \(FormattingHelpers.formatTime(todayPreview.windowStart, timeZone: tz, locale: store.locale)) · \(endLbl) \(FormattingHelpers.formatTime(todayPreview.windowEnd, timeZone: tz, locale: store.locale))")
                    .font(MeeqatFonts.labelSmall(11))
                    .foregroundStyle(MeeqatColors.mutedIvory)
                if todayPreview.wasClampedToStart {
                    Text(store.t("short_window"))
                        .font(MeeqatFonts.labelSmall(11))
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
            }
            .padding(13)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.black.opacity(0.24)))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(MeeqatColors.hairline, lineWidth: 0.8))

            // Timing Mode Picker
            Picker(store.t("measure_from"), selection: $mode) {
                Text(initial.prayer == .fajr ? store.t("before_sunrise") : (qiyam ? store.t("before_fajr") : store.t("before_end")))
                    .tag(AlarmTimingMode.minutesBeforeEnd)
                Text(store.t("alarm_mode_percent_elapsed")).tag(AlarmTimingMode.percentElapsed)
                Text(qiyam ? store.t("qiyam_start") : store.t("prayer_start")).tag(AlarmTimingMode.offsetFromStart)
            }
            .pickerStyle(.segmented)
            .onChange(of: mode) { _, newMode in
                switch newMode {
                case .minutesBeforeEnd: value = 15
                case .percentElapsed: value = 50
                case .offsetFromStart: value = 0
                }
            }

            // Value Stepper & Slider
            HStack {
                Text(store.ruleDescription(draft))
                    .font(MeeqatFonts.titleMedium(14))
                    .foregroundStyle(MeeqatColors.champagneGold)
                Spacer()
                Stepper(
                    mode == .percentElapsed ? "\(value)%" : store.tf("minute_count", value),
                    value: $value,
                    in: range
                )
                .foregroundStyle(MeeqatColors.ivoryText)
            }
            Slider(
                value: Binding(
                    get: { Double(min(max(range.lowerBound, value), range.upperBound)) },
                    set: { value = Int($0.rounded()) }
                ),
                in: Double(range.lowerBound)...Double(range.upperBound)
            )
            .tint(MeeqatColors.champagneGold)

            // Sound & Ring Duration Picker
            AlarmSoundPickerRow(
                selectedSound: sound,
                allowDefault: true,
                playback: playbackDuration
            ) { newSound, newDuration in
                sound = newSound
                playbackDuration = newDuration
            }

            // Repeat Alarm
            HStack {
                Toggle(store.t("repeat_alarm"), isOn: Binding(
                    get: { repeatMinutes > 0 },
                    set: { repeatMinutes = $0 ? defaultRepeatMinutes : 0 }
                ))
                .toggleStyle(.switch)
                .tint(MeeqatColors.champagneGold)
                .foregroundStyle(MeeqatColors.ivoryText)

                if repeatMinutes > 0 {
                    Stepper("\(repeatMinutes) min", value: $repeatMinutes, in: 1...maxRepeatMinutes)
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
            }
            if repeatMinutes > 0 && todayPreview.triggerAt.addingTimeInterval(Double(repeatMinutes * 60)) >= todayPreview.windowEnd {
                Text(store.t("repeat_late"))
                    .font(MeeqatFonts.labelSmall())
                    .foregroundStyle(MeeqatColors.champagneGold)
            }

            WeekdayPickerRow(mask: $weekdayMask)

            Rectangle().fill(MeeqatColors.hairline).frame(height: 1)

            Toggle(store.t("crescendo"), isOn: $crescendo)
                .toggleStyle(.switch)
                .tint(MeeqatColors.champagneGold)
                .foregroundStyle(MeeqatColors.ivoryText)

            HStack {
                Text(store.t("snooze_time"))
                    .font(MeeqatFonts.bodyMedium())
                    .foregroundStyle(MeeqatColors.ivoryText)
                Spacer()
                ForEach([5, 10, 15], id: \.self) { mins in
                    let sel = snoozeMinutes == mins
                    Button {
                        snoozeMinutes = mins
                    } label: {
                        Text(store.tf("minute_count", mins))
                            .font(MeeqatFonts.labelSmall())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(sel ? MeeqatColors.champagneGold : Color.white.opacity(0.08)))
                            .foregroundStyle(sel ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
                    }
                    .buttonStyle(.plain)
                }
            }

                    TextField(store.t("optional_label"), text: $label)
                        .textFieldStyle(.roundedBorder)
                }
                .padding(inline ? 20 : 22)
            }

            Rectangle().fill(MeeqatColors.hairline).frame(height: 1)

            HStack(spacing: 10) {
                if let onDismiss {
                    Button(store.t("cancel"), action: onDismiss)
                        .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                }
                if let onDelete {
                    Button(store.t("delete"), role: .destructive, action: onDelete)
                        .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                }
                Spacer()
                Button(store.t("save_alarm")) {
                    onSave(draft)
                }
                .buttonStyle(MeeqatPrimaryButtonStyle(compact: false))
                .opacity(weekdayMask == WeekdayMask.empty ? 0.45 : 1.0)
                .disabled(weekdayMask == WeekdayMask.empty)
            }
            .padding(.horizontal, inline ? 20 : 22)
            .padding(.vertical, 12)
        }
    }

    private func dayName(_ date: CalendarDate, today: CalendarDate) -> String {
        if date == today { return store.t("today") }
        if date == today.addingDays(1) { return store.t("tomorrow") }
        return HijriCalendarEngine.formatShortGregorian(date: date, locale: store.locale)
    }
}

struct AlarmRuleEditorSheet: View {
    let initial: PrayerAlarmRule
    let managed: Bool
    let onSave: (PrayerAlarmRule) -> Void
    let onDelete: (() -> Void)?
    let onDismiss: () -> Void

    var body: some View {
        AlarmRuleEditorContent(
            initial: initial,
            managed: managed,
            inline: false,
            onSave: onSave,
            onDelete: onDelete,
            onDismiss: onDismiss
        )
        .frame(width: 520, height: 640)
        .background(MeeqatColors.obsidianDeep)
    }
}
