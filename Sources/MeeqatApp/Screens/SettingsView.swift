import AppKit
import MeeqatCore
import SwiftUI

enum SettingsSection: String, CaseIterable, Identifiable {
    case calculation
    case alerts
    case alarms
    case permissionsWidgets
    case themes
    case wallpaper
    case appearance
    case share
    case updates
    case about

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .calculation: return "calculation_title"
        case .alerts: return "audio_notifications_title"
        case .alarms: return "alarm_settings"
        case .permissionsWidgets: return "reliability_title"
        case .themes: return "themes_title"
        case .wallpaper: return "wall_title"
        case .appearance: return "personalization_title"
        case .share: return "share_settings_title"
        case .updates: return "updates_title"
        case .about: return "privacy_title"
        }
    }

    var icon: String {
        switch self {
        case .calculation: return "clock.badge.checkmark"
        case .alerts: return "bell.badge"
        case .alarms: return "alarm"
        case .permissionsWidgets: return "macwindow.on.rectangle"
        case .themes: return "paintpalette"
        case .wallpaper: return "photo.artframe"
        case .appearance: return "globe"
        case .share: return "square.and.arrow.up.on.square"
        case .updates: return "arrow.down.circle"
        case .about: return "shield.lefthalf.filled"
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: MeeqatStore
    @Environment(\.meeqatGlassBackdrop) private var glassBackdrop
    @State private var selectedSection: SettingsSection = .calculation
    @State private var selectedAlertPrayer: PrayerType? = nil
    @State private var previewThemePrayer: PrayerType = .maghrib
    @State private var previewAlarmPrayer: PrayerType = .fajr
    @State private var showingAlarmSkyGallery: Bool = false
    @State private var patDraft: String = ""
    @State private var showAdvancedUpdater: Bool = false
    @State private var editingCustomNamePrayer: PrayerType? = nil
    @State private var customNameDraft: String = ""
    @State private var selectedLicenseFile: URL? = nil
    @State private var showBeforePrayerEndsPrayers: Bool = false

    var body: some View {
        HStack(spacing: 0) {
            // Left Settings Categories Rail
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text(store.t("settings"))
                        .font(MeeqatFonts.displaySerif(30))
                        .foregroundStyle(MeeqatColors.ivoryText)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 6)

                    // Location Shortcut
                    Button {
                        store.showingLocationSheet = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "location.fill")
                                .foregroundStyle(MeeqatColors.champagneGold)
                                .frame(width: 20)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.t("location")).font(MeeqatFonts.titleMedium(13.5)).foregroundStyle(MeeqatColors.ivoryText)
                                Text(store.locationLabel(store.settings.location)).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.champagneGold).lineLimit(1)
                            }
                            Spacer()
                        }
                        .padding(10)
                        .meeqatCard(radius: 12)
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 6)

                    ForEach(SettingsSection.allCases) { sec in
                        let active = selectedSection == sec
                        Button {
                            selectedSection = sec
                            selectedAlertPrayer = nil
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: sec.icon)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                                    .frame(width: 20)
                                Text(store.t(sec.titleKey))
                                    .font(MeeqatFonts.labelLarge(13))
                                    .foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.ivoryText.opacity(0.9))
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .meeqatHoverRow(selected: active, radius: 10)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
            }
            .frame(width: 232)
            .background(glassBackdrop ? Color(hex: 0x080C18, opacity: 0.44) : MeeqatColors.obsidianSurface)

            Rectangle().fill(MeeqatColors.hairline).frame(width: 1)

            // Right Detail Pane
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(store.t(selectedSection.titleKey))
                        .font(MeeqatFonts.headlineSerif(28))
                        .foregroundStyle(MeeqatColors.ivoryText)

                    switch selectedSection {
                    case .calculation: calculationSection
                    case .alerts: alertsSection
                    case .alarms: alarmSettingsSection
                    case .permissionsWidgets: permissionsAndWidgetsSection
                    case .themes: themesSection
                    case .wallpaper: WallpaperEditorView()
                    case .appearance: appearanceSection
                    case .share: ShareSetupView()
                    case .updates: updatesSection
                    case .about: aboutSection
                    }
                }
                .padding(24)
                .frame(maxWidth: 740, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(glassBackdrop ? Color.clear : MeeqatColors.obsidianDeep)
        .onAppear { store.refreshReliability() }
        .sheet(isPresented: $showingAlarmSkyGallery) {
            let current = NightSky.fromAssetName(store.settings.alarmSky).map { [$0] } ?? []
            NightSkyGallerySheet(initialSelection: current, allowRotation: false) { skies in
                if let sky = skies.first {
                    store.updateSettings {
                        $0.alarmBackground = .sky
                        $0.alarmSky = sky.asset.name
                    }
                }
                showingAlarmSkyGallery = false
            } onClose: {
                showingAlarmSkyGallery = false
            }
            .environmentObject(store)
        }
        .alert(
            editingCustomNamePrayer.map { store.t($0.labelKey) } ?? "",
            isPresented: Binding(get: { editingCustomNamePrayer != nil }, set: { if !$0 { editingCustomNamePrayer = nil } })
        ) {
            TextField(store.t("default_label"), text: $customNameDraft)
            Button(store.t("save")) {
                if let p = editingCustomNamePrayer {
                    let trimmed = customNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    store.updateSettings {
                        if trimmed.isEmpty { $0.customNames.removeValue(forKey: p) }
                        else { $0.customNames[p] = trimmed }
                    }
                }
                editingCustomNamePrayer = nil
            }
            Button(store.t("cancel"), role: .cancel) { editingCustomNamePrayer = nil }
        }
    }

    // MARK: - 1. Calculation

    private var calculationSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(store.t("calculation_method")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)
                Picker("", selection: Binding(
                    get: { store.settings.calculationMethod },
                    set: { m in store.updateSettings { $0.calculationMethod = m } }
                )) {
                    ForEach(CalculationMethodOption.allCases) { m in
                        Text(store.t(m.labelKey)).tag(m)
                    }
                }
                .labelsHidden()
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .meeqatCard(radius: 16)

            VStack(alignment: .leading, spacing: 8) {
                Text(store.t("asr_method")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)
                Picker("", selection: Binding(
                    get: { store.settings.madhab },
                    set: { m in store.updateSettings { $0.madhab = m } }
                )) {
                    ForEach(MadhabOption.allCases) { m in
                        Text(store.t(m.labelKey)).tag(m)
                    }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .meeqatCard(radius: 16)

            VStack(alignment: .leading, spacing: 8) {
                Text(store.t("high_lat_rule")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)
                Picker("", selection: Binding(
                    get: { store.settings.highLatitudeRule },
                    set: { r in store.updateSettings { $0.highLatitudeRule = r } }
                )) {
                    ForEach(HighLatitudeOption.allCases) { r in
                        Text(store.t(r.labelKey)).tag(r)
                    }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()

                let rec = HighLatitudeOption.recommendedFor(latitude: store.settings.location.latitude)
                Text("\(store.tf("recommended_for", store.locationLabel(store.settings.location))) · \(store.t(rec.labelKey))")
                    .font(MeeqatFonts.labelSmall())
                    .foregroundStyle(MeeqatColors.mutedIvory)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .meeqatCard(radius: 16)
        }
    }

    // MARK: - 2. Sound & Notifications

    private var alertsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let prayer = selectedAlertPrayer {
                let cfg = store.settings.notificationConfig(for: prayer)
                Button {
                    selectedAlertPrayer = nil
                } label: {
                    Label(store.t("back"), systemImage: "chevron.left")
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                .buttonStyle(.plain)

                Text(store.prayerName(prayer))
                    .font(MeeqatFonts.headlineSerif(22))
                    .foregroundStyle(MeeqatColors.ivoryText)

                PrayerNotificationControlsView(prayer: prayer, cfg: cfg)

                // Time Offset (±190 min)
                VStack(alignment: .leading, spacing: 8) {
                    Text(store.t("time_offset")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.ivoryText)
                    Text(store.t("one_tap")).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)
                    HStack {
                        let adj = cfg.timeAdjustmentMinutes
                        Text((adj > 0 ? "+" : "") + store.tf("minute_count", adj))
                            .font(MeeqatFonts.tabularTime(18))
                            .foregroundStyle(MeeqatColors.champagneGold)
                        Spacer()
                        Stepper("", value: Binding(
                            get: { cfg.timeAdjustmentMinutes },
                            set: { v in store.updatePrayerNotification(prayer) { $0.timeAdjustmentMinutes = min(max(-190, v), 190) } }
                        ), in: -190...190)
                        .labelsHidden()
                        Button(store.t("reset_offset")) {
                            store.updatePrayerNotification(prayer) { $0.timeAdjustmentMinutes = 0 }
                        }
                        .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                        .disabled(cfg.timeAdjustmentMinutes == 0)
                    }
                }
                .padding(14).meeqatCard(radius: 16)
            } else {
                Text(store.t("default_sounds")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)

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

                VStack(alignment: .leading, spacing: 10) {
                    Toggle(isOn: Binding(
                        get: { store.settings.isSilentMode },
                        set: { store.toggleGlobalSilentMode($0) }
                    )) {
                        VStack(alignment: .leading) {
                            Text(store.t("mute_notifications")).foregroundStyle(MeeqatColors.ivoryText)
                            Text(store.t("alarms_stay_on")).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)
                        }
                    }
                    .toggleStyle(.switch).tint(MeeqatColors.champagneGold)

                    Button {
                        store.importCustomAudioInteractive()
                    } label: {
                        Label(store.t("import_audio"), systemImage: "waveform.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(MeeqatSecondaryButtonStyle(accent: true))

                    if let imported = store.settings.customAudioDisplayName {
                        Text("\(store.t("sound_custom")): \(imported)")
                            .font(MeeqatFonts.labelSmall())
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }
                }
                .padding(14).meeqatCard(radius: 16)

                Text(store.t("bpe_section_title")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)
                beforePrayerEndsCard

                VStack(alignment: .leading, spacing: 8) {
                    Text(store.t("alert_progress_title"))
                        .font(MeeqatFonts.titleMedium(14))
                        .foregroundStyle(MeeqatColors.ivoryText)
                    Text(store.t("alert_progress_desc"))
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.mutedIvory)
                    Picker("", selection: Binding(
                        get: { store.settings.alertProgressDisplay },
                        set: { mode in store.updateSettings { $0.alertProgressDisplay = mode } }
                    )) {
                        ForEach(AlertProgressDisplay.allCases) { mode in
                            Text(store.t(mode.labelKey)).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    Text(store.t(store.settings.alertProgressDisplay.exampleKey))
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .meeqatCard(radius: 16)

                Text(store.t("prayer_notifications")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)

                VStack(spacing: 8) {
                    ForEach(PrayerType.dailyPrayers) { p in
                        let cfg = store.settings.notificationConfig(for: p)
                        let alertStr = cfg.athanAlertEnabled
                            ? (cfg.athanSoundEnabled ? store.soundName(cfg.soundOverride ?? store.settings.notificationSound, alarm: false) : store.t("silent"))
                            : store.t("off_state")
                        let remStr = cfg.reminderEnabled ? store.tf("reminder_early", cfg.reminderMinutesBefore) : store.t("no_reminder")
                        let offStr = cfg.timeAdjustmentMinutes == 0 ? "" : " · \(cfg.timeAdjustmentMinutes > 0 ? "+" : "")\(store.tf("minute_count", cfg.timeAdjustmentMinutes))"

                        Button {
                            selectedAlertPrayer = p
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(store.prayerName(p)).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.ivoryText)
                                    Text("\(alertStr) · \(remStr)\(offStr)").font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(MeeqatColors.champagneGold)
                            }
                            .padding(12).meeqatCard(radius: 14)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Before Prayer Ends Card

    private var beforePrayerEndsCard: some View {
        let cfg = store.settings.beforePrayerEnds
        return VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: Binding(
                get: { cfg.enabled },
                set: { on in
                    store.updateSettings {
                        $0.beforePrayerEnds.enabled = on
                        if on && $0.beforePrayerEnds.enabledTargetsMask == 0 {
                            $0.beforePrayerEnds.enabledTargetsMask = BeforePrayerEndsTarget.allMask
                        }
                    }
                }
            )) {
                Text(store.t("bpe_toggle"))
                    .font(MeeqatFonts.titleMedium(14))
                    .foregroundStyle(MeeqatColors.ivoryText)
            }
            .toggleStyle(.switch)
            .tint(MeeqatColors.champagneGold)

            if cfg.enabled {
                Divider().overlay(MeeqatColors.subtleBorder)

                // Lead time before next prayer
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(store.t("bpe_start_before"))
                            .font(MeeqatFonts.bodyMedium())
                            .foregroundStyle(MeeqatColors.ivoryText)
                        Spacer()
                        Text(store.tf("bpe_min_value", cfg.leadMinutes))
                            .font(MeeqatFonts.tabularTime(14))
                            .foregroundStyle(MeeqatColors.champagneGold)
                        Stepper("", value: Binding(
                            get: { cfg.leadMinutes },
                            set: { v in store.updateSettings { $0.beforePrayerEnds.leadMinutes = v } }
                        ), in: BeforePrayerEndsConfig.leadRange)
                        .labelsHidden()
                    }
                    HStack(spacing: 8) {
                        ForEach(BeforePrayerEndsConfig.leadPresets, id: \.self) { mins in
                            let selected = cfg.leadMinutes == mins
                            Button {
                                store.updateSettings { $0.beforePrayerEnds.leadMinutes = mins }
                            } label: {
                                Text(store.tf("bpe_preset_min", mins))
                                    .font(MeeqatFonts.labelMedium())
                                    .foregroundStyle(selected ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(selected ? MeeqatColors.champagneGold : MeeqatColors.obsidianElevated))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Divider().overlay(MeeqatColors.subtleBorder)

                // Repeat until prayer time
                Toggle(isOn: Binding(
                    get: { cfg.repeatEnabled },
                    set: { on in store.updateSettings { $0.beforePrayerEnds.repeatEnabled = on } }
                )) {
                    Text(store.t("bpe_repeat_toggle"))
                        .font(MeeqatFonts.bodyMedium())
                        .foregroundStyle(MeeqatColors.ivoryText)
                }
                .toggleStyle(.switch)
                .tint(MeeqatColors.champagneGold)

                if cfg.repeatEnabled {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(store.t("bpe_repeat_every"))
                                .font(MeeqatFonts.bodyMedium())
                                .foregroundStyle(MeeqatColors.ivoryText)
                            Spacer()
                            Text(store.tf("bpe_min_value", cfg.repeatIntervalMinutes))
                                .font(MeeqatFonts.tabularTime(14))
                                .foregroundStyle(MeeqatColors.champagneGold)
                            Stepper("", value: Binding(
                                get: { cfg.repeatIntervalMinutes },
                                set: { v in store.updateSettings { $0.beforePrayerEnds.repeatIntervalMinutes = v } }
                            ), in: BeforePrayerEndsConfig.repeatRange)
                            .labelsHidden()
                        }
                        HStack(spacing: 8) {
                            ForEach(BeforePrayerEndsConfig.repeatPresets, id: \.self) { mins in
                                let selected = cfg.repeatIntervalMinutes == mins
                                Button {
                                    store.updateSettings { $0.beforePrayerEnds.repeatIntervalMinutes = mins }
                                } label: {
                                    Text(store.tf("bpe_every_min", mins))
                                        .font(MeeqatFonts.labelMedium())
                                        .foregroundStyle(selected ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(selected ? MeeqatColors.champagneGold : MeeqatColors.obsidianElevated))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Divider().overlay(MeeqatColors.subtleBorder)

                Toggle(isOn: Binding(
                    get: { cfg.playSound },
                    set: { on in store.updateSettings { $0.beforePrayerEnds.playSound = on } }
                )) {
                    Text(store.t("bpe_play_sound"))
                        .font(MeeqatFonts.bodyMedium())
                        .foregroundStyle(MeeqatColors.ivoryText)
                }
                .toggleStyle(.switch)
                .tint(MeeqatColors.champagneGold)

                Divider().overlay(MeeqatColors.subtleBorder)

                DisclosureGroup(store.t("bpe_apply_to_prayers"), isExpanded: $showBeforePrayerEndsPrayers) {
                    VStack(spacing: 8) {
                        ForEach(BeforePrayerEndsTarget.allCases) { target in
                            Toggle(isOn: Binding(
                                get: { cfg.isTargetEnabled(target) },
                                set: { on in
                                    store.updateSettings { $0.beforePrayerEnds.setTarget(target, enabled: on) }
                                }
                            )) {
                                Text(store.beforePrayerEndsTargetLabel(target))
                                    .font(MeeqatFonts.bodyMedium())
                                    .foregroundStyle(MeeqatColors.ivoryText)
                            }
                            .toggleStyle(.switch)
                            .tint(MeeqatColors.champagneGold)
                        }
                    }
                    .padding(.top, 8)
                }
                .foregroundStyle(MeeqatColors.champagneGold)
            }

            Text(store.beforePrayerEndsSummary(cfg))
                .font(MeeqatFonts.labelSmall())
                .foregroundStyle(MeeqatColors.mutedIvory)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .meeqatCard(radius: 16)
    }

    // MARK: - 3. Alarm Settings (Backgrounds, Snooze Options, Ring Duration)

    private var alarmSettingsSection: some View {
        let sampleSpec = RepeatSpec.alarm(
            id: -1,
            start: store.now,
            minutes: 0,
            end: store.now.addingTimeInterval(29 * 60),
            windowStart: store.now.addingTimeInterval(-29 * 60)
        )
        let samplePayload = ActiveAlarmPayload(
            ruleId: -1,
            prayer: previewAlarmPrayer,
            prayerName: store.prayerName(previewAlarmPrayer),
            ruleDescription: store.t("desc_punctual"),
            customLabel: "",
            progressDisplay: store.settings.alertProgressDisplay,
            sound: store.settings.alarmSound,
            playbackDuration: store.settings.alarmPlaybackDuration,
            crescendo: true,
            snoozeMinutes: 5,
            snoozeOptions: store.settings.snoozeOptions,
            background: store.settings.alarmBackground,
            alarmSky: store.settings.alarmSky,
            alarmPhotoPath: store.settings.alarmPhotoPath,
            todayTheme: store.settings.todayTheme,
            dynamicSkyTheme: store.settings.dynamicSkyTheme,
            customAudioFilePath: store.settings.customAudioFilePath,
            occurrence: sampleSpec,
            isTest: true
        )

        return VStack(alignment: .leading, spacing: 14) {
            Text(store.t("alarm_delivery_title")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)
            VStack(spacing: 8) {
                ForEach(AlarmDeliveryMode.allCases) { mode in
                    let active = store.settings.alarmDeliveryMode == mode
                    Button {
                        store.updateSettings { $0.alarmDeliveryMode = mode }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: active ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.t(mode.labelKey))
                                    .font(MeeqatFonts.titleMedium(14))
                                    .foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.ivoryText)
                                Text(store.t(mode.descriptionKey))
                                    .font(MeeqatFonts.labelSmall())
                                    .foregroundStyle(MeeqatColors.mutedIvory)
                            }
                            Spacer()
                        }
                        .padding(12)
                        .meeqatCard(elevated: active, highlighted: active, radius: 14)
                    }
                    .buttonStyle(.plain)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(store.t("alert_progress_title")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)
                Text(store.t("alert_progress_desc")).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)
            }
            VStack(spacing: 8) {
                ForEach(AlertProgressDisplay.allCases) { mode in
                    let active = store.settings.alertProgressDisplay == mode
                    Button {
                        store.updateSettings { $0.alertProgressDisplay = mode }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: active ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.t(mode.labelKey))
                                    .font(MeeqatFonts.titleMedium(14))
                                    .foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.ivoryText)
                                Text(store.t(mode.exampleKey))
                                    .font(MeeqatFonts.labelSmall())
                                    .foregroundStyle(MeeqatColors.mutedIvory)
                            }
                            Spacer()
                        }
                        .padding(12)
                        .meeqatCard(elevated: active, highlighted: active, radius: 14)
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(store.t("alarm_background")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)

            HStack(alignment: .top, spacing: 16) {
                AlarmRingingView(payload: samplePayload, preview: true, onDismiss: {}, onSnooze: { _ in })
                    .frame(width: 210, height: 340)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(MeeqatColors.subtleBorder, lineWidth: 1))

                VStack(spacing: 8) {
                    ForEach(AlarmBackground.allCases) { opt in
                        let active = store.settings.alarmBackground == opt
                        Button {
                            switch opt {
                            case .sky: showingAlarmSkyGallery = true
                            case .photo: store.importAlarmPhotoInteractive()
                            default:
                                store.updateSettings {
                                    $0.alarmBackground = opt
                                    $0.alarmSky = nil
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: active ? "largecircle.fill.circle" : "circle")
                                    .foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(store.t(opt.labelKey)).font(MeeqatFonts.bodyMedium()).foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.ivoryText)
                                    if opt == .prayer {
                                        Text(store.t(store.settings.todayTheme.labelKey)).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)
                                    } else if opt == .sky, let sky = NightSky.fromAssetName(store.settings.alarmSky) {
                                        Text(store.t(sky.labelKey)).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)
                                    }
                                }
                                Spacer()
                            }
                            .padding(10)
                            .meeqatCard(elevated: active, highlighted: active, radius: 12)
                        }
                        .buttonStyle(.plain)
                    }

                    if store.settings.alarmBackground == .prayer {
                        Picker(store.t("preview_prayer"), selection: $previewAlarmPrayer) {
                            ForEach(PrayerType.allCases) { p in
                                Text(store.prayerName(p)).tag(p)
                            }
                        }
                    }
                }
            }

            Text(store.t("alarm_actions")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)
            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: Binding(
                    get: { store.settings.snoozeOptions.superEnabled },
                    set: { on in store.updateSettings { $0.snoozeOptions.superEnabled = on } }
                )) {
                    VStack(alignment: .leading) {
                        Text(store.t("super_snooze")).foregroundStyle(MeeqatColors.ivoryText)
                        Text(store.t("super_hint")).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)
                    }
                }
                .toggleStyle(.switch).tint(MeeqatColors.champagneGold)

                Divider().overlay(MeeqatColors.subtleBorder)

                Toggle(isOn: Binding(
                    get: { store.settings.snoozeOptions.finalEnabled },
                    set: { on in store.updateSettings { $0.snoozeOptions.finalEnabled = on } }
                )) {
                    VStack(alignment: .leading) {
                        Text(store.t("final_reminder")).foregroundStyle(MeeqatColors.ivoryText)
                        Text(store.t("final_hint")).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)
                    }
                }
                .toggleStyle(.switch).tint(MeeqatColors.champagneGold)

                if store.settings.snoozeOptions.finalEnabled {
                    Stepper(
                        store.tf("minutes_before_end", store.settings.snoozeOptions.minutesBeforeEnd),
                        value: Binding(
                            get: { store.settings.snoozeOptions.minutesBeforeEnd },
                            set: { v in store.updateSettings { $0.snoozeOptions.minutesBeforeEnd = v } }
                        ),
                        in: SnoozeOptions.minutesRange
                    )
                    .foregroundStyle(MeeqatColors.champagneGold)
                }

                Text(store.t("prayer_delay_warning"))
                    .font(MeeqatFonts.labelSmall())
                    .foregroundStyle(MeeqatColors.champagneGold)
            }
            .padding(14).meeqatCard(radius: 16)

            Text(store.t("alarm_ring_duration")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)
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

            Button {
                store.scheduleTestAlarm5s()
            } label: {
                Text("\(store.t("test_alarm")) · 5 s").frame(maxWidth: .infinity)
            }
            .buttonStyle(MeeqatSecondaryButtonStyle(accent: true))
        }
    }

    // MARK: - 4. Permissions, Menu Bar & Desktop Widgets

    private var permissionsAndWidgetsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                healthRow(label: store.t("notifications"), ok: store.reliability.notificationsGranted, action: store.t("grant")) {
                    store.requestNotificationPermission()
                }
                Toggle("Show live countdown in macOS Menu Bar", isOn: Binding(
                    get: { store.settings.showMenuBarCountdown },
                    set: { on in store.updateSettings { $0.showMenuBarCountdown = on } }
                ))
                .toggleStyle(.switch).tint(MeeqatColors.champagneGold).foregroundStyle(MeeqatColors.ivoryText)

                Toggle("Launch Meeqat automatically at login", isOn: Binding(
                    get: { store.settings.launchAtLogin },
                    set: { store.setLaunchAtLogin($0) }
                ))
                .toggleStyle(.switch).tint(MeeqatColors.champagneGold).foregroundStyle(MeeqatColors.ivoryText)

                Text(store.t("battery_hint"))
                    .font(MeeqatFonts.labelSmall())
                    .foregroundStyle(MeeqatColors.mutedIvory)

                Divider().overlay(MeeqatColors.subtleBorder)

                Text(store.t("test_delay")).font(MeeqatFonts.labelMedium()).foregroundStyle(MeeqatColors.ivoryText)
                HStack(spacing: 10) {
                    Button(store.t("test_alarm")) { store.scheduleTestAlarm5s() }
                        .buttonStyle(MeeqatSecondaryButtonStyle(compact: true, accent: true))
                    Button(store.t("test_athan")) { store.scheduleTestAthan5s() }
                        .buttonStyle(MeeqatSecondaryButtonStyle(compact: true, accent: true))
                }
            }
            .padding(14).meeqatCard(radius: 16)

            // Floating Desktop Widgets Section (Ports all 3 Android Home Screen Widgets!)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Desktop Widgets")
                        .font(MeeqatFonts.headlineSerif(22))
                        .foregroundStyle(MeeqatColors.ivoryText)
                    Spacer()
                    if store.settings.floatingWidgetStyle != nil {
                        Button("Hide Floating Widget") {
                            store.setFloatingWidget(nil)
                        }
                        .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                    }
                }
                Text("Pin any Meeqat widget style directly on your macOS desktop.")
                    .font(MeeqatFonts.labelSmall())
                    .foregroundStyle(MeeqatColors.mutedIvory)

                // Strip 4x1 Widget
                widgetPreviewOption(
                    style: .stripCountdowns,
                    title: store.t("widget_strip_label"),
                    desc: store.t("widget_strip_desc"),
                    height: 92
                )

                HStack(alignment: .top, spacing: 12) {
                    widgetPreviewOption(
                        style: .smallNextPrayer,
                        title: store.t("widget_small_label"),
                        desc: store.t("widget_small_desc"),
                        height: 156
                    )
                    widgetPreviewOption(
                        style: .mediumDailySchedule,
                        title: store.t("widget_medium_label"),
                        desc: store.t("widget_medium_desc"),
                        height: 156
                    )
                }
            }
            .padding(14).meeqatCard(radius: 16)
        }
    }

    private func widgetPreviewOption(style: DesktopWidgetStyle, title: String, desc: String, height: CGFloat) -> some View {
        let active = store.settings.floatingWidgetStyle == style
        return VStack(alignment: .leading, spacing: 6) {
            DesktopWidgetCardView(style: style)
                .frame(height: height)
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(MeeqatFonts.labelMedium()).foregroundStyle(MeeqatColors.ivoryText)
                    Text(desc).font(MeeqatFonts.labelSmall(10.5)).foregroundStyle(MeeqatColors.mutedIvory)
                }
                Spacer()
                Button(active ? "Pinned" : "Pin to Desktop") {
                    store.setFloatingWidget(active ? nil : style)
                }
                .buttonStyle(MeeqatSecondaryButtonStyle(compact: true, accent: !active))
            }
        }
        .padding(10)
        .meeqatCard(elevated: active, highlighted: active, radius: 14)
    }

    private func healthRow(label: String, ok: Bool, action: String, onFix: @escaping () -> Void) -> some View {
        HStack {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(ok ? MeeqatColors.emeraldReady : MeeqatColors.amberWarn)
            Text(label).font(MeeqatFonts.bodyMedium()).foregroundStyle(MeeqatColors.ivoryText)
            Spacer()
            if ok {
                Text(store.t("ready")).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.emeraldReady)
            } else {
                Button(action, action: onFix)
                    .buttonStyle(MeeqatSecondaryButtonStyle(compact: true, accent: true))
            }
        }
        .padding(10)
        .meeqatCard(elevated: true, radius: 12)
    }

    // MARK: - 5. Themes & macOS Window Layout

    private var themesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("macOS Window Layout")
                        .font(MeeqatFonts.titleMedium())
                        .foregroundStyle(MeeqatColors.champagneGold)
                    Spacer()
                    Text("Also in View menu (⌥⌘1–3)")
                        .font(MeeqatFonts.labelSmall(11))
                        .foregroundStyle(MeeqatColors.mutedIvory)
                }

                HStack(spacing: 10) {
                    ForEach(DesktopLayoutStyle.allCases) { style in
                        let active = store.settings.desktopLayoutStyle == style
                        Button {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                                store.updateSettings { $0.desktopLayoutStyle = style }
                                if style != .minimalSanctuary {
                                    store.zenModeEnabled = false
                                }
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: style.systemImage)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                                    Spacer()
                                    if active {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 13))
                                            .foregroundStyle(MeeqatColors.champagneGold)
                                    }
                                }
                                Text(style.displayName)
                                    .font(MeeqatFonts.titleMedium(13.5))
                                    .foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.ivoryText)
                                Text(style.subtitle)
                                    .font(MeeqatFonts.labelSmall(10.5))
                                    .foregroundStyle(MeeqatColors.mutedIvory)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .meeqatCard(elevated: active, highlighted: active, radius: 14)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text(store.t("themes_title"))
                .font(MeeqatFonts.titleMedium())
                .foregroundStyle(MeeqatColors.champagneGold)

            HStack(spacing: 12) {
                ForEach(TodayTheme.allCases) { theme in
                    let active = store.settings.todayTheme == theme
                    Button {
                        store.updateSettings { $0.todayTheme = theme }
                    } label: {
                        ZStack(alignment: .bottomLeading) {
                            if let img = SceneImageCache.image(theme: theme, prayer: previewThemePrayer) {
                                Image(nsImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(height: 150)
                                    .clipped()
                            }
                            LinearGradient(colors: [.clear, MeeqatColors.obsidianDeep.opacity(0.92)], startPoint: .top, endPoint: .bottom)
                            HStack {
                                Text(store.t(theme.labelKey))
                                    .font(MeeqatFonts.titleMedium(16))
                                    .foregroundStyle(MeeqatColors.ivoryText)
                                Spacer()
                                if active {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(MeeqatColors.champagneGold)
                                }
                            }
                            .padding(12)
                        }
                        .frame(height: 150)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(active ? MeeqatColors.champagneGold : MeeqatColors.subtleBorder, lineWidth: active ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                }
            }

            // 7-Scene Preview Switcher
            HStack {
                Text(store.t("preview_scene"))
                    .font(MeeqatFonts.labelLarge())
                    .foregroundStyle(MeeqatColors.mutedIvory)
                Spacer()
                Button {
                    let order = PrayerType.todayOrder
                    let idx = order.firstIndex(of: previewThemePrayer) ?? 0
                    previewThemePrayer = order[(idx - 1 + order.count) % order.count]
                } label: { Image(systemName: "chevron.left") }
                .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                Text(store.prayerName(previewThemePrayer))
                    .font(MeeqatFonts.titleMedium())
                    .foregroundStyle(MeeqatColors.ivoryText)
                    .frame(minWidth: 90)
                Button {
                    let order = PrayerType.todayOrder
                    let idx = order.firstIndex(of: previewThemePrayer) ?? 0
                    previewThemePrayer = order[(idx + 1) % order.count]
                } label: { Image(systemName: "chevron.right") }
                .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
            }
            .padding(12).meeqatCard(radius: 14)

            // Layout Choice (Seven times vs Compact)
            Picker("", selection: Binding(
                get: { store.settings.showSevenTimes },
                set: { show in store.updateSettings { $0.showSevenTimes = show } }
            )) {
                Text(store.t("seven_times")).tag(true)
                Text(store.t("swipe_up")).tag(false)
            }
            .pickerStyle(.segmented)

            Toggle(isOn: Binding(
                get: { store.settings.dynamicSkyTheme },
                set: { on in store.updateSettings { $0.dynamicSkyTheme = on } }
            )) {
                VStack(alignment: .leading) {
                    Text(store.t("living_sky")).foregroundStyle(MeeqatColors.ivoryText)
                    Text(store.t("living_sky_description")).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)
                }
            }
            .toggleStyle(.switch)
            .tint(MeeqatColors.champagneGold)
            .padding(14).meeqatCard(radius: 14)
        }
    }

    // MARK: - 7. Appearance & Language

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(store.t("app_language")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)
                Picker("", selection: Binding<String>(
                    get: { store.settings.appLanguageCode ?? "system" },
                    set: { val in
                        store.updateSettings { $0.appLanguageCode = (val == "system" ? nil : val) }
                    }
                )) {
                    ForEach(MeeqatLanguage.supported) { lang in
                        Text(lang.code == nil ? store.t("system_language") : lang.displayName).tag(lang.id)
                    }
                }
                .labelsHidden()
            }
            .padding(14).meeqatCard(radius: 16)

            Text(store.t("prayer_names")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.champagneGold)
            Text(store.t("blank_default")).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)

            VStack(spacing: 8) {
                ForEach(PrayerType.dailyPrayers) { p in
                    Button {
                        customNameDraft = store.settings.customNames[p] ?? ""
                        editingCustomNamePrayer = p
                    } label: {
                        HStack {
                            Text(store.t(p.labelKey)).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.ivoryText)
                            Spacer()
                            Text(store.settings.customNameOrNull(p) ?? store.t("default_label"))
                                .font(MeeqatFonts.bodyMedium())
                                .foregroundStyle(MeeqatColors.champagneGold)
                            Image(systemName: "pencil").foregroundStyle(MeeqatColors.mutedIvory)
                        }
                        .padding(12).meeqatCard(radius: 12)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 8. App Updates

    private var updatesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Meeqat \(GitHubReleaseClient.appVersion)")
                            .font(MeeqatFonts.titleMedium(15))
                            .foregroundStyle(MeeqatColors.ivoryText)
                        Text(GitHubReleaseClient.defaultRepo)
                            .font(MeeqatFonts.labelSmall(11.5))
                            .foregroundStyle(MeeqatColors.mutedIvory)
                    }
                    Spacer()
                    Button {
                        store.checkForUpdatesNow()
                    } label: {
                        Label(store.t("check_updates"), systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(MeeqatPrimaryButtonStyle(compact: false))
                }

                switch store.updaterState {
                case .idle:
                    EmptyView()
                case .checking:
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(store.t("checking")).font(MeeqatFonts.labelMedium()).foregroundStyle(MeeqatColors.mutedIvory)
                    }
                case .upToDate(let latest):
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(MeeqatColors.emeraldReady)
                        Text("\(store.t("up_to_date")) · \(latest)")
                            .font(MeeqatFonts.labelMedium())
                            .foregroundStyle(MeeqatColors.emeraldReady)
                    }
                case .error(let msg):
                    Text(msg)
                        .font(MeeqatFonts.labelMedium())
                        .foregroundStyle(MeeqatColors.coralAlert)
                case .available(let rel):
                    VStack(alignment: .leading, spacing: 12) {
                        Rectangle().fill(MeeqatColors.hairline).frame(height: 1)
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(store.t("available")) · \(rel.tagName)")
                                .font(MeeqatFonts.titleMedium(15.5))
                                .foregroundStyle(MeeqatColors.champagneGold)
                            Spacer()
                            let meta: [String] = {
                                var parts: [String] = []
                                if let dateStr = ReleaseNotesMarkdown.formatPublishedDate(rel.publishedAt, locale: store.locale) {
                                    parts.append(dateStr)
                                }
                                if let bytes = rel.macAsset?.sizeBytes, bytes > 0 {
                                    parts.append(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
                                }
                                return parts
                            }()
                            if !meta.isEmpty {
                                Text(meta.joined(separator: " · "))
                                    .font(MeeqatFonts.labelSmall(11.5))
                                    .foregroundStyle(MeeqatColors.mutedIvory)
                            }
                        }
                        if !rel.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            ReleaseNotesView(markdown: rel.body)
                        }
                        Button {
                            store.downloadUpdate(rel)
                        } label: {
                            Label(store.t("download_update"), systemImage: "arrow.down.circle")
                        }
                        .buttonStyle(MeeqatPrimaryButtonStyle(compact: false))
                    }
                case .downloading(let rel, let dl, let total):
                    let pct = total > 0 ? Double(dl) / Double(total) : 0
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(store.t("downloading")) \(rel.tagName)… \(Int(pct * 100))%")
                            .font(MeeqatFonts.labelMedium())
                            .foregroundStyle(MeeqatColors.champagneGold)
                        ProgressView(value: pct).tint(MeeqatColors.champagneGold)
                    }
                case .readyToInstall(let rel, let url, let verified):
                    VStack(alignment: .leading, spacing: 10) {
                        Rectangle().fill(MeeqatColors.hairline).frame(height: 1)
                        Text(store.t(verified ? "checksum_ok" : "checksum_missing"))
                            .font(MeeqatFonts.labelMedium())
                            .foregroundStyle(verified ? MeeqatColors.emeraldReady : MeeqatColors.amberWarn)
                        Button("\(store.t("install")) \(rel.tagName)") {
                            NSWorkspace.shared.open(url)
                        }
                        .buttonStyle(MeeqatPrimaryButtonStyle(compact: false))
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .meeqatCard(radius: 16)

            VStack(alignment: .leading, spacing: 10) {
                Text(store.t("automatic_checks"))
                    .font(MeeqatFonts.titleMedium(14))
                    .foregroundStyle(MeeqatColors.ivoryText)
                Picker("", selection: Binding(
                    get: { store.settings.updateCheckInterval },
                    set: { interval in store.updateSettings { $0.updateCheckInterval = interval } }
                )) {
                    ForEach(UpdateCheckInterval.allCases) { i in
                        Text(store.t(i.labelKey)).tag(i)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .meeqatCard(radius: 16)

            DisclosureGroup(store.t(showAdvancedUpdater ? "hide_advanced" : "advanced"), isExpanded: $showAdvancedUpdater) {
                VStack(alignment: .leading, spacing: 10) {
                    SecureField(store.t("github_token"), text: $patDraft)
                        .textFieldStyle(.roundedBorder)
                    HStack(spacing: 8) {
                        Button(store.t("save_token")) {
                            store.saveGithubToken(patDraft)
                            patDraft = ""
                        }
                        .buttonStyle(MeeqatPrimaryButtonStyle(compact: true))
                        .disabled(patDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        if store.hasSavedToken {
                            Button(store.t("clear_token"), role: .destructive) {
                                store.saveGithubToken("")
                            }
                            .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                        }
                    }
                }
                .padding(.top, 8)
            }
            .foregroundStyle(MeeqatColors.champagneGold)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .meeqatCard(radius: 16)
        }
    }

    // MARK: - 9. Privacy & Licenses

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text(store.t("privacy_text"))
                    .font(MeeqatFonts.bodyMedium())
                    .foregroundStyle(MeeqatColors.ivoryText)
                Divider().overlay(MeeqatColors.subtleBorder)
                Text("Meeqat (MIT) · Adhan Astronomical Formulas (MIT) · GeoNames (CC BY 4.0) · SunCalc (BSD-2-Clause) · Aaqib Azeez, Adam-synagda (CC0) · Cormorant Garamond, Amiri, Plus Jakarta Sans (SIL OFL 1.1)")
                    .font(MeeqatFonts.labelSmall())
                    .foregroundStyle(MeeqatColors.mutedIvory)
            }
            .padding(14).meeqatCard(radius: 16)

            let licenses = MeeqatResources.licenseURLs()
            if !licenses.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Bundled Open-Source Licenses")
                        .font(MeeqatFonts.titleMedium())
                        .foregroundStyle(MeeqatColors.champagneGold)
                    ForEach(licenses, id: \.path) { url in
                        DisclosureGroup(url.deletingPathExtension().lastPathComponent) {
                            let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
                            ScrollView {
                                Text(text)
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundStyle(MeeqatColors.mutedIvory)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(8)
                            }
                            .frame(maxHeight: 180)
                        }
                        .foregroundStyle(MeeqatColors.ivoryText)
                    }
                }
                .padding(14).meeqatCard(radius: 16)
            }
        }
    }
}
