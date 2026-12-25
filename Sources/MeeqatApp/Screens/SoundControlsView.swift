import MeeqatCore
import SwiftUI

// MARK: - Alarm Sound & Ring Duration Picker

struct AlarmSoundPickerRow: View {
    @EnvironmentObject var store: MeeqatStore
    let selectedSound: MeeqatSound?
    let allowDefault: Bool
    let playback: AlarmPlaybackDuration?
    let onSave: (MeeqatSound?, AlarmPlaybackDuration?) -> Void

    @State private var showingSheet = false

    var body: some View {
        let source = selectedSound ?? store.settings.alarmSound
        let effective = store.settings.alarmPlaybackFor(sound: source, override: playback)
        let sourceMs = AudioDuration.readMs(sound: source, customPath: store.settings.customAudioFilePath)
        let label = selectedSound == nil
            ? "\(store.t("use_default")) · \(store.soundName(store.settings.alarmSound, alarm: true))"
            : store.soundName(source, alarm: true)
        let summary = "\(label) · \(alarmDurationSummary(effective))"
        let previewActive = store.previewPlayer.isPlaying && store.previewPlayer.currentSound == source && store.previewPlayer.isAlarmMode

        HStack(spacing: 8) {
            Button {
                store.previewPlayer.stop()
                showingSheet = true
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.t("alarm_sound"))
                            .font(MeeqatFonts.titleMedium(14))
                            .foregroundStyle(MeeqatColors.ivoryText)
                        Text(summary)
                            .font(MeeqatFonts.labelSmall())
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                .padding(12)
                .meeqatCard(elevated: true, radius: 14)
            }
            .buttonStyle(.plain)

            Button {
                if previewActive {
                    store.previewPlayer.stop()
                } else {
                    store.previewPlayer.playPreview(
                        sound: source,
                        customPath: store.settings.customAudioFilePath,
                        alarm: true,
                        clip: effective.previewRange(sourceDurationMs: sourceMs)
                    )
                }
            } label: {
                Image(systemName: previewActive ? "stop.fill" : "play.fill")
                    .foregroundStyle(previewActive ? MeeqatColors.obsidianDeep : MeeqatColors.champagneGold)
                    .frame(width: 40, height: 40)
                    .background(RoundedRectangle(cornerRadius: 12).fill(previewActive ? MeeqatColors.champagneGold : MeeqatColors.obsidianElevated))
            }
            .buttonStyle(.plain)
        }
        .sheet(isPresented: $showingSheet) {
            AlarmSoundSelectionSheet(
                initialSound: selectedSound,
                allowDefault: allowDefault,
                initialDuration: playback,
                onClose: {
                    store.previewPlayer.stop()
                    showingSheet = false
                },
                onSave: { newSound, newDur in
                    store.previewPlayer.stop()
                    showingSheet = false
                    onSave(newSound, newDur)
                }
            )
            .environmentObject(store)
        }
    }

    private func alarmDurationSummary(_ duration: AlarmPlaybackDuration) -> String {
        switch duration {
        case .timed(let sec): return FormattingHelpers.formatDurationSeconds(sec, language: store.languageCode)
        case .full: return store.t("alarm_full_clip")
        case .custom(_, let range, _): return "\(FormattingHelpers.clipTime(range.startMs)) – \(FormattingHelpers.clipTime(range.endMs))"
        }
    }
}

struct AlarmSoundSelectionSheet: View {
    @EnvironmentObject var store: MeeqatStore
    let initialSound: MeeqatSound?
    let allowDefault: Bool
    let initialDuration: AlarmPlaybackDuration?
    let onClose: () -> Void
    let onSave: (MeeqatSound?, AlarmPlaybackDuration?) -> Void

    @State private var selectedSound: MeeqatSound?
    @State private var duration: AlarmPlaybackDuration?
    @State private var lastTimedSeconds: Int
    @State private var showingTrimmer: Bool = false

    init(
        initialSound: MeeqatSound?,
        allowDefault: Bool,
        initialDuration: AlarmPlaybackDuration?,
        onClose: @escaping () -> Void,
        onSave: @escaping (MeeqatSound?, AlarmPlaybackDuration?) -> Void
    ) {
        self.initialSound = initialSound
        self.allowDefault = allowDefault
        self.initialDuration = initialDuration
        self.onClose = onClose
        self.onSave = onSave
        _selectedSound = State(initialValue: initialSound)
        _duration = State(initialValue: initialDuration)
        let initSec: Int = {
            if case .timed(let s) = initialDuration { return s }
            if case .custom(_, _, let l) = initialDuration, let l { return l }
            return AlarmPlaybackDuration.defaultSeconds
        }()
        _lastTimedSeconds = State(initialValue: initSec)
    }

    var body: some View {
        let source = selectedSound ?? store.settings.alarmSound
        let effective = store.settings.alarmPlaybackFor(sound: source, override: duration)
        let sourceMs = AudioDuration.readMs(sound: source, customPath: store.settings.customAudioFilePath)
        let plan = AlarmPlaybackPlan.resolve(playback: effective, sourceDurationMs: sourceMs)

        let soundOptions: [MeeqatSound?] = {
            var list: [MeeqatSound?] = []
            if allowDefault { list.append(nil) }
            list.append(.systemDefault)
            for s in MeeqatSound.allCases where s != .systemDefault {
                if s == .customImported && (store.settings.customAudioFilePath ?? "").isEmpty { continue }
                list.append(s)
            }
            return list
        }()

        VStack(spacing: 0) {
            HStack {
                Text(store.t("alarm_sound"))
                    .font(MeeqatFonts.headlineSerif(24))
                    .foregroundStyle(MeeqatColors.ivoryText)
                Spacer()
                Button(store.t("cancel"), action: onClose).buttonStyle(.bordered)
                Button(store.t("save")) {
                    onSave(selectedSound, duration)
                }
                .buttonStyle(.borderedProminent)
                .tint(MeeqatColors.champagneGold)
                .foregroundStyle(MeeqatColors.obsidianDeep)
            }
            .padding(16)

            Divider().overlay(MeeqatColors.subtleBorder)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Ring Duration Card
                    VStack(alignment: .leading, spacing: 10) {
                        Text(store.t("alarm_ring_duration"))
                            .font(MeeqatFonts.titleMedium())
                            .foregroundStyle(MeeqatColors.ivoryText)

                        // Preset Chips
                        HStack(spacing: 6) {
                            if allowDefault {
                                chip(store.t("default_label"), selected: duration == nil) {
                                    store.previewPlayer.stop()
                                    duration = nil
                                }
                            }
                            ForEach(AlarmPlaybackDuration.presetSeconds, id: \.self) { sec in
                                let preset = AlarmPlaybackDuration.timed(seconds: sec)
                                chip(FormattingHelpers.formatDurationSeconds(sec, language: store.languageCode), selected: duration == preset) {
                                    store.previewPlayer.stop()
                                    lastTimedSeconds = sec
                                    duration = preset
                                }
                            }
                            if source != .systemDefault {
                                chip(store.t("clip_full"), selected: duration == .full) {
                                    store.previewPlayer.stop()
                                    duration = .full
                                }
                                let isCustom: Bool = { if case .custom = duration { return true }; return false }()
                                chip(store.t("duration_custom"), selected: isCustom) {
                                    store.previewPlayer.stop()
                                    showingTrimmer = true
                                }
                            }
                        }

                        if case .timed(let sec) = effective {
                            HStack {
                                Text(FormattingHelpers.formatDurationSeconds(sec, language: store.languageCode))
                                    .font(MeeqatFonts.tabularTime(15))
                                    .foregroundStyle(MeeqatColors.ivoryText)
                                Spacer()
                                Stepper("", value: Binding(
                                    get: { sec },
                                    set: { next in
                                        store.previewPlayer.stop()
                                        let clamped = min(max(AlarmPlaybackDuration.secondsRange.lowerBound, next), AlarmPlaybackDuration.secondsRange.upperBound)
                                        lastTimedSeconds = clamped
                                        duration = .timed(seconds: clamped)
                                    }
                                ), in: AlarmPlaybackDuration.secondsRange, step: AlarmPlaybackDuration.stepSeconds)
                                .labelsHidden()
                            }
                        }

                        if case .custom(let cSound, let range, let loopSec) = effective {
                            HStack {
                                Button {
                                    store.previewPlayer.stop()
                                    showingTrimmer = true
                                } label: {
                                    Label("\(FormattingHelpers.clipTime(range.startMs)) – \(FormattingHelpers.clipTime(range.endMs)) · \(store.t("edit_alarm_clip"))", systemImage: "scissors")
                                        .font(MeeqatFonts.labelMedium())
                                        .foregroundStyle(MeeqatColors.champagneGold)
                                }
                                .buttonStyle(.plain)
                                Spacer()
                            }
                            let targetSec = loopSec ?? lastTimedSeconds
                            if range.lengthMs < Int64(targetSec) * 1_000 {
                                Toggle(
                                    store.tf("alarm_loop_custom", FormattingHelpers.formatDurationSeconds(targetSec, language: store.languageCode)),
                                    isOn: Binding(
                                        get: { loopSec != nil },
                                        set: { on in
                                            store.previewPlayer.stop()
                                            duration = .custom(sound: cSound, range: range, loopToSeconds: on ? targetSec : nil)
                                        }
                                    )
                                )
                                .toggleStyle(.switch)
                                .tint(MeeqatColors.champagneGold)
                                .foregroundStyle(MeeqatColors.ivoryText)
                            }
                        }

                        if let hint = playbackHint(source: source, effective: effective, sourceMs: sourceMs, plan: plan) {
                            Text(hint)
                                .font(MeeqatFonts.labelMedium())
                                .foregroundStyle(MeeqatColors.champagneGold)
                        }
                    }
                    .padding(14)
                    .meeqatCard(radius: 16)

                    Text(store.t("preview_loop_hint"))
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.mutedIvory)

                    // Sound List
                    VStack(spacing: 6) {
                        ForEach(Array(soundOptions.enumerated()), id: \.offset) { _, option in
                            let optSound = option ?? store.settings.alarmSound
                            let checked = selectedSound == option
                            let playing = store.previewPlayer.isPlaying && store.previewPlayer.currentSound == optSound && store.previewPlayer.isAlarmMode
                            let title = option == nil
                                ? "\(store.t("use_default")) · \(store.soundName(store.settings.alarmSound, alarm: true))"
                                : store.soundName(optSound, alarm: true)
                            HStack {
                                Button {
                                    selectedSound = option
                                    if playing {
                                        store.previewPlayer.stop()
                                    } else {
                                        store.previewPlayer.playPreview(sound: optSound, customPath: store.settings.customAudioFilePath, alarm: true)
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: checked ? "largecircle.fill.circle" : "circle")
                                            .foregroundStyle(checked ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                                        Text(title)
                                            .font(MeeqatFonts.bodyMedium())
                                            .foregroundStyle(checked ? MeeqatColors.champagneGold : MeeqatColors.ivoryText)
                                        Spacer()
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    if playing { store.previewPlayer.stop() }
                                    else { store.previewPlayer.playPreview(sound: optSound, customPath: store.settings.customAudioFilePath, alarm: true) }
                                } label: {
                                    Image(systemName: playing ? "stop.fill" : "play.fill")
                                        .foregroundStyle(playing ? MeeqatColors.obsidianDeep : MeeqatColors.champagneGold)
                                        .frame(width: 32, height: 32)
                                        .background(RoundedRectangle(cornerRadius: 8).fill(playing ? MeeqatColors.champagneGold : MeeqatColors.obsidianElevated))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .meeqatCard(elevated: checked, highlighted: checked, radius: 12)
                        }
                    }
                }
                .padding(18)
            }
        }
        .frame(width: 560, height: 600)
        .background(MeeqatColors.obsidianDeep)
        .sheet(isPresented: $showingTrimmer) {
            let initialRange: ClipRange? = {
                if case .custom(let s, let r, _) = effective, s == source { return r }
                return nil
            }()
            AudioClipEditorSheet(
                sound: source,
                initialRange: initialRange,
                alarm: true,
                onClose: { showingTrimmer = false },
                onSave: { range in
                    let loopSec: Int? = {
                        if case .custom(let s, _, let existingLoop) = effective, s == source {
                            return existingLoop.flatMap { range.lengthMs < Int64($0) * 1_000 ? $0 : nil }
                        }
                        return range.lengthMs < AlarmPlaybackDuration.shortCustomAutoLoopMs ? lastTimedSeconds : nil
                    }()
                    duration = .custom(sound: source, range: range, loopToSeconds: loopSec)
                    showingTrimmer = false
                }
            )
            .environmentObject(store)
        }
    }

    private func chip(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(MeeqatFonts.labelSmall(11.5))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(selected ? MeeqatColors.champagneGold : MeeqatColors.obsidianElevated))
                .foregroundStyle(selected ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
        }
        .buttonStyle(.plain)
    }

    private func playbackHint(source: MeeqatSound, effective: AlarmPlaybackDuration, sourceMs: Int64?, plan: AlarmPlaybackPlan) -> String? {
        if source == .systemDefault {
            return store.tf("alarm_system_duration_hint", FormattingHelpers.formatApproxDuration(plan.expectedTotalMs))
        }
        switch effective {
        case .custom:
            if let r = plan.repeatCount, r > 1 {
                return store.tf("alarm_loop_summary", r, FormattingHelpers.formatApproxDuration(plan.expectedTotalMs))
            }
            return store.tf("alarm_trimmed_summary", FormattingHelpers.clipTime(plan.expectedTotalMs))
        case .full:
            if let r = plan.repeatCount, r > 1 {
                return store.tf("alarm_loop_summary", r, FormattingHelpers.formatApproxDuration(plan.expectedTotalMs))
            }
            return sourceMs.map { store.tf("alarm_full_summary", FormattingHelpers.formatApproxDuration($0)) }
        case .timed(let sec):
            if let r = plan.repeatCount, r > 1 {
                return store.tf("alarm_loop_summary", r, FormattingHelpers.formatApproxDuration(plan.expectedTotalMs))
            }
            let targetMs = Int64(sec) * 1_000
            if let sourceMs, sourceMs > targetMs {
                return store.tf("alarm_long_clip_hint", FormattingHelpers.formatApproxDuration(targetMs), FormattingHelpers.formatApproxDuration(sourceMs))
            }
            return sourceMs.map { store.tf("alarm_full_summary", FormattingHelpers.formatApproxDuration($0)) }
        }
    }
}

// MARK: - Notification Sound Picker

struct NotificationSoundPickerRow: View {
    @EnvironmentObject var store: MeeqatStore
    let selectedSound: MeeqatSound?
    let allowDefault: Bool
    let muted: Bool
    let playback: AudioPlaybackDuration?
    let onSave: (MeeqatSound?, Bool, AudioPlaybackDuration?) -> Void

    @State private var showingSheet = false

    var body: some View {
        let source = selectedSound ?? store.settings.notificationSound
        let duration = store.settings.playbackFor(sound: source, override: playback)
        let hasDur = !muted && source != .systemDefault
        let label: String = {
            if muted { return store.t("silent") }
            if selectedSound == nil { return "\(store.t("use_default")) · \(store.soundName(store.settings.notificationSound, alarm: false))" }
            return store.soundName(source, alarm: false)
        }()
        let durText: String = {
            if case .custom(_, let r) = duration { return "\(FormattingHelpers.clipTime(r.startMs)) – \(FormattingHelpers.clipTime(r.endMs))" }
            return store.t(duration.labelKey)
        }()
        let summary = hasDur ? "\(label) · \(durText)" : label
        let previewActive = store.previewPlayer.isPlaying && store.previewPlayer.currentSound == source && !store.previewPlayer.isAlarmMode

        HStack(spacing: 8) {
            Button {
                store.previewPlayer.stop()
                showingSheet = true
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.t("notification_sound"))
                            .font(MeeqatFonts.titleMedium(14))
                            .foregroundStyle(MeeqatColors.ivoryText)
                        Text(summary)
                            .font(MeeqatFonts.labelSmall())
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                .padding(12)
                .meeqatCard(elevated: true, radius: 14)
            }
            .buttonStyle(.plain)

            if !muted {
                Button {
                    if previewActive { store.previewPlayer.stop() }
                    else {
                        store.previewPlayer.playPreview(
                            sound: source,
                            customPath: store.settings.customAudioFilePath,
                            alarm: false,
                            clip: hasDur ? duration.previewRange : nil
                        )
                    }
                } label: {
                    Image(systemName: previewActive ? "stop.fill" : "play.fill")
                        .foregroundStyle(previewActive ? MeeqatColors.obsidianDeep : MeeqatColors.champagneGold)
                        .frame(width: 40, height: 40)
                        .background(RoundedRectangle(cornerRadius: 12).fill(previewActive ? MeeqatColors.champagneGold : MeeqatColors.obsidianElevated))
                }
                .buttonStyle(.plain)
            }
        }
        .sheet(isPresented: $showingSheet) {
            NotificationSoundSelectionSheet(
                initialSound: selectedSound,
                allowDefault: allowDefault,
                initialMuted: muted,
                initialDuration: playback,
                onClose: {
                    store.previewPlayer.stop()
                    showingSheet = false
                },
                onSave: { s, m, d in
                    store.previewPlayer.stop()
                    showingSheet = false
                    onSave(s, m, d)
                }
            )
            .environmentObject(store)
        }
    }
}

struct NotificationSoundSelectionSheet: View {
    @EnvironmentObject var store: MeeqatStore
    let allowDefault: Bool
    let onClose: () -> Void
    let onSave: (MeeqatSound?, Bool, AudioPlaybackDuration?) -> Void

    @State private var selectedSound: MeeqatSound?
    @State private var isMuted: Bool
    @State private var duration: AudioPlaybackDuration?
    @State private var showingTrimmer = false

    init(
        initialSound: MeeqatSound?,
        allowDefault: Bool,
        initialMuted: Bool,
        initialDuration: AudioPlaybackDuration?,
        onClose: @escaping () -> Void,
        onSave: @escaping (MeeqatSound?, Bool, AudioPlaybackDuration?) -> Void
    ) {
        self.allowDefault = allowDefault
        self.onClose = onClose
        self.onSave = onSave
        _selectedSound = State(initialValue: initialSound)
        _isMuted = State(initialValue: initialMuted)
        _duration = State(initialValue: initialDuration)
    }

    var body: some View {
        let source = selectedSound ?? store.settings.notificationSound
        let effective = store.settings.playbackFor(sound: source, override: duration)

        VStack(spacing: 0) {
            HStack {
                Text(store.t("notification_sound"))
                    .font(MeeqatFonts.headlineSerif(24))
                    .foregroundStyle(MeeqatColors.ivoryText)
                Spacer()
                Button(store.t("cancel"), action: onClose).buttonStyle(.bordered)
                Button(store.t("save")) {
                    onSave(selectedSound, isMuted, duration)
                }
                .buttonStyle(.borderedProminent)
                .tint(MeeqatColors.champagneGold)
                .foregroundStyle(MeeqatColors.obsidianDeep)
            }
            .padding(16)

            Divider().overlay(MeeqatColors.subtleBorder)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !isMuted {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(store.t("playback_duration"))
                                .font(MeeqatFonts.titleMedium())
                                .foregroundStyle(MeeqatColors.ivoryText)
                            if source == .systemDefault {
                                Text(store.t("system_duration"))
                                    .font(MeeqatFonts.labelSmall())
                                    .foregroundStyle(MeeqatColors.mutedIvory)
                            } else {
                                HStack(spacing: 6) {
                                    if allowDefault {
                                        chip(store.t("default_label"), selected: duration == nil) { duration = nil }
                                    }
                                    chip(store.t("clip_full"), selected: duration == .full) { duration = .full }
                                    chip(store.tf("clip_seconds", 10), selected: duration == .short10s) { duration = .short10s }
                                    chip(store.tf("clip_seconds", 30), selected: duration == .thirtySeconds) { duration = .thirtySeconds }
                                    let isCust: Bool = { if case .custom = duration { return true }; return false }()
                                    chip(store.t("duration_custom"), selected: isCust) {
                                        store.previewPlayer.stop()
                                        showingTrimmer = true
                                    }
                                }
                                if case .custom(_, let range) = effective {
                                    Button {
                                        store.previewPlayer.stop()
                                        showingTrimmer = true
                                    } label: {
                                        Label("\(FormattingHelpers.clipTime(range.startMs)) – \(FormattingHelpers.clipTime(range.endMs)) · \(store.t("edit_clip"))", systemImage: "scissors")
                                            .font(MeeqatFonts.labelMedium())
                                            .foregroundStyle(MeeqatColors.champagneGold)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(14)
                        .meeqatCard(radius: 16)
                    }

                    VStack(spacing: 6) {
                        if allowDefault {
                            soundRow(label: "\(store.t("use_default")) · \(store.soundName(store.settings.notificationSound, alarm: false))", sound: nil, mutedRow: false)
                            soundRow(label: store.t("silent"), sound: nil, mutedRow: true)
                        }
                        soundRow(label: store.soundName(.systemDefault, alarm: false), sound: .systemDefault, mutedRow: false)
                        ForEach(MeeqatSound.allCases.filter { $0 != .systemDefault }) { s in
                            if s == .customImported && (store.settings.customAudioFilePath ?? "").isEmpty {
                                EmptyView()
                            } else {
                                soundRow(label: store.soundName(s, alarm: false), sound: s, mutedRow: false)
                            }
                        }
                    }
                }
                .padding(18)
            }
        }
        .frame(width: 540, height: 560)
        .background(MeeqatColors.obsidianDeep)
        .sheet(isPresented: $showingTrimmer) {
            let initRange: ClipRange? = {
                if case .custom(let s, let r) = effective, s == source { return r }
                return nil
            }()
            AudioClipEditorSheet(
                sound: source,
                initialRange: initRange,
                alarm: false,
                onClose: { showingTrimmer = false },
                onSave: { range in
                    duration = .custom(sound: source, range: range)
                    showingTrimmer = false
                }
            )
            .environmentObject(store)
        }
    }

    private func soundRow(label: String, sound: MeeqatSound?, mutedRow: Bool) -> some View {
        let checked = (isMuted == mutedRow) && (mutedRow || selectedSound == sound)
        let optSound = sound ?? store.settings.notificationSound
        let playing = !mutedRow && store.previewPlayer.isPlaying && store.previewPlayer.currentSound == optSound && !store.previewPlayer.isAlarmMode

        return HStack {
            Button {
                selectedSound = sound
                isMuted = mutedRow
                if mutedRow || playing {
                    store.previewPlayer.stop()
                } else {
                    store.previewPlayer.playPreview(sound: optSound, customPath: store.settings.customAudioFilePath, alarm: false)
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: checked ? "largecircle.fill.circle" : "circle")
                        .foregroundStyle(checked ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                    Text(label)
                        .font(MeeqatFonts.bodyMedium())
                        .foregroundStyle(checked ? MeeqatColors.champagneGold : MeeqatColors.ivoryText)
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !mutedRow {
                Button {
                    if playing { store.previewPlayer.stop() }
                    else { store.previewPlayer.playPreview(sound: optSound, customPath: store.settings.customAudioFilePath, alarm: false) }
                } label: {
                    Image(systemName: playing ? "stop.fill" : "play.fill")
                        .foregroundStyle(playing ? MeeqatColors.obsidianDeep : MeeqatColors.champagneGold)
                        .frame(width: 32, height: 32)
                        .background(RoundedRectangle(cornerRadius: 8).fill(playing ? MeeqatColors.champagneGold : MeeqatColors.obsidianElevated))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .meeqatCard(elevated: checked, highlighted: checked, radius: 12)
    }

    private func chip(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(MeeqatFonts.labelSmall(11.5))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(selected ? MeeqatColors.champagneGold : MeeqatColors.obsidianElevated))
                .foregroundStyle(selected ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Interactive Waveform Audio Clip Trimmer

struct AudioClipEditorSheet: View {
    @EnvironmentObject var store: MeeqatStore
    let sound: MeeqatSound
    let initialRange: ClipRange?
    let alarm: Bool
    let onClose: () -> Void
    let onSave: (ClipRange) -> Void

    @State private var waveform: WaveformData?
    @State private var loadError: Bool = false
    @State private var startMs: Int64 = 0
    @State private var endMs: Int64 = 1000
    @State private var zoomStartMs: Int64 = 0
    @State private var zoomEndMs: Int64 = 1000
    @State private var autoPreview: Bool = true
    @State private var loopSelection: Bool = false
    @State private var draggingEdge: ClipEdge?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(store.t(alarm ? "edit_alarm_clip" : "edit_clip"))
                    .font(MeeqatFonts.headlineSerif(24))
                    .foregroundStyle(MeeqatColors.ivoryText)
                Spacer()
                Button(store.t("cancel")) {
                    store.previewPlayer.stop()
                    onClose()
                }
                .buttonStyle(.bordered)
            }
            .padding(16)

            Divider().overlay(MeeqatColors.subtleBorder)

            if let wf = waveform {
                let total = wf.durationMs
                let selection = ClipRange(startMs: startMs, endMs: max(startMs + 1, endMs))
                let full = ClipRange(startMs: 0, endMs: total)
                let window = ClipRange(startMs: min(zoomStartMs, startMs), endMs: max(zoomEndMs, endMs))
                let zoomed = window != full
                let selPlaying = store.previewPlayer.isPlaying && store.previewPlayer.currentKind == .selection

                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.soundName(sound, alarm: alarm))
                                .font(MeeqatFonts.titleMedium())
                                .foregroundStyle(MeeqatColors.ivoryText)
                            Text("\(store.t("duration")) · \(FormattingHelpers.clipTime(selection.lengthMs))")
                                .font(MeeqatFonts.bodyMedium())
                                .foregroundStyle(MeeqatColors.champagneGold)
                        }
                        Spacer()
                        Button {
                            let bounds = zoomed ? full : selection.zoomWindow(total: total)
                            zoomStartMs = bounds.startMs
                            zoomEndMs = bounds.endMs
                        } label: {
                            Label(store.t(zoomed ? "clip_zoom_out" : "clip_zoom_in"), systemImage: zoomed ? "minus.magnifyingglass" : "plus.magnifyingglass")
                        }
                        .buttonStyle(.bordered)
                        .disabled(!zoomed && selection.zoomWindow(total: total) == full)

                        Button(store.t("clip_reset")) {
                            store.previewPlayer.stop()
                            startMs = 0; endMs = total; zoomStartMs = 0; zoomEndMs = total
                        }
                        .buttonStyle(.bordered)
                        .disabled(selection == full)
                    }

                    // Waveform Canvas with draggable gold handles
                    VStack(spacing: 6) {
                        HStack {
                            Text(FormattingHelpers.clipTime(window.startMs)).foregroundStyle(MeeqatColors.mutedIvory)
                            Spacer()
                            Text(FormattingHelpers.clipTime(min(max(startMs, store.previewPlayer.positionMs), endMs)))
                                .font(MeeqatFonts.tabularTime(15))
                                .foregroundStyle(MeeqatColors.ivoryText)
                            Spacer()
                            Text(FormattingHelpers.clipTime(window.endMs)).foregroundStyle(MeeqatColors.mutedIvory)
                        }
                        .font(MeeqatFonts.labelSmall())

                        GeometryReader { geo in
                            let margin: CGFloat = 22
                            let width = max(1, geo.size.width - margin * 2)
                            let xFor: (Int64) -> CGFloat = { ms in
                                margin + width * CGFloat(ms - window.startMs) / CGFloat(max(1, window.lengthMs))
                            }
                            let msFor: (CGFloat) -> Int64 = { x in
                                let frac = Double((x - margin) / width)
                                return min(max(window.startMs, window.startMs + Int64((frac * Double(window.lengthMs)).rounded())), window.endMs)
                            }
                            let leftX = xFor(startMs)
                            let rightX = xFor(endMs)
                            let cursorX = xFor(min(max(startMs, store.previewPlayer.positionMs), endMs))

                            Canvas { ctx, size in
                                let inset: CGFloat = 8
                                let h = size.height
                                ctx.fill(
                                    Path(CGRect(x: leftX, y: inset, width: max(1, rightX - leftX), height: h - inset * 2)),
                                    with: .color(MeeqatColors.champagneGold.opacity(0.12))
                                )

                                let bars = max(1, Int(width / 3.5))
                                for i in 0..<bars {
                                    let px = margin + width * (CGFloat(i) + 0.5) / CGFloat(bars)
                                    let binStart = Int((Double(window.startMs) + Double(window.lengthMs) * Double(i) / Double(bars)) * Double(wf.peaks.count) / Double(total))
                                    let binEnd = max(binStart + 1, Int((Double(window.startMs) + Double(window.lengthMs) * Double(i + 1) / Double(bars)) * Double(wf.peaks.count) / Double(total)))
                                    var sum: Float = 0
                                    let clampedStart = min(max(0, binStart), wf.peaks.count - 1)
                                    let clampedEnd = min(max(clampedStart + 1, binEnd), wf.peaks.count)
                                    for j in clampedStart..<clampedEnd { sum += wf.peaks[j] }
                                    let amp = min(1.0, 1.2 * sum / Float(clampedEnd - clampedStart))
                                    let half = max(1.5, CGFloat(amp) * h * 0.38)
                                    var bar = Path()
                                    bar.move(to: CGPoint(x: px, y: h / 2 - half))
                                    bar.addLine(to: CGPoint(x: px, y: h / 2 + half))
                                    let col = (px >= leftX && px <= rightX) ? MeeqatColors.champagneGold : Color(hex: 0x444D68)
                                    ctx.stroke(bar, with: .color(col), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                                }

                                // Gold Trim Handles
                                let gripW: CGFloat = 14
                                for (hx, isLeft) in [(leftX, true), (rightX, false)] {
                                    let rx = isLeft ? hx - gripW : hx
                                    let rect = CGRect(x: rx, y: inset, width: gripW, height: h - inset * 2)
                                    ctx.fill(Path(roundedRect: rect, cornerRadius: 5), with: .color(MeeqatColors.champagneGold))
                                    var line = Path()
                                    line.move(to: CGPoint(x: rx + gripW / 2, y: h / 2 - 10))
                                    line.addLine(to: CGPoint(x: rx + gripW / 2, y: h / 2 + 10))
                                    ctx.stroke(line, with: .color(MeeqatColors.obsidianDeep), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                                }

                                // Playhead
                                var cur = Path()
                                cur.move(to: CGPoint(x: cursorX, y: inset))
                                cur.addLine(to: CGPoint(x: cursorX, y: h - inset))
                                ctx.stroke(cur, with: .color(MeeqatColors.ivoryText), lineWidth: 2)
                                ctx.fill(Path(ellipseIn: CGRect(x: cursorX - 4, y: inset - 4, width: 8, height: 8)), with: .color(MeeqatColors.ivoryText))
                            }
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { val in
                                        let x = val.location.x
                                        if draggingEdge == nil {
                                            let distL = abs(x - leftX)
                                            let distR = abs(x - rightX)
                                            if distL <= 24 || x < leftX { draggingEdge = .start }
                                            else if distR <= 24 || x > rightX { draggingEdge = .end }
                                        }
                                        if let edge = draggingEdge {
                                            let next = selection.adjust(edge, requested: msFor(x), total: total)
                                            startMs = next.startMs
                                            endMs = next.endMs
                                        }
                                    }
                                    .onEnded { val in
                                        if let edge = draggingEdge {
                                            let next = selection.adjust(edge, requested: msFor(val.location.x), total: total)
                                            startMs = next.startMs
                                            endMs = next.endMs
                                            if autoPreview {
                                                audition(edge: edge, range: next)
                                            }
                                        } else {
                                            let tapped = msFor(val.location.x)
                                            let clamped = min(max(startMs, tapped), max(startMs, endMs - 1))
                                            store.previewPlayer.playPreview(
                                                sound: sound, customPath: store.settings.customAudioFilePath, alarm: alarm,
                                                clip: selection, kind: .selection, loop: loopSelection, offsetMs: clamped - startMs
                                            )
                                        }
                                        draggingEdge = nil
                                    }
                            )
                        }
                        .frame(height: 136)
                    }
                    .padding(14)
                    .meeqatCard(radius: 18)

                    Text(store.t("clip_drag"))
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.mutedIvory)

                    // Start / End Fine Controls (±0.1s + Hear Start / Hear End)
                    HStack(spacing: 12) {
                        edgeControlCard(edge: .start, current: startMs, minVal: 0, maxVal: endMs - min(ClipRange.minClipMs, total), total: total, selection: selection)
                        edgeControlCard(edge: .end, current: endMs, minVal: startMs + min(ClipRange.minClipMs, total), maxVal: total, total: total, selection: selection)
                    }

                    // Transport Controls
                    HStack(spacing: 10) {
                        Button {
                            store.previewPlayer.stop()
                        } label: {
                            Image(systemName: "backward.end.fill")
                        }
                        .buttonStyle(.bordered)

                        Button {
                            if selPlaying {
                                store.previewPlayer.pause()
                            } else {
                                store.previewPlayer.playPreview(
                                    sound: sound, customPath: store.settings.customAudioFilePath, alarm: alarm,
                                    clip: selection, kind: .selection, loop: loopSelection
                                )
                            }
                        } label: {
                            Label(store.t(selPlaying ? "clip_pause" : "clip_play"), systemImage: selPlaying ? "pause.fill" : "play.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(MeeqatColors.obsidianElevated)
                        .foregroundStyle(MeeqatColors.ivoryText)

                        Toggle(isOn: $loopSelection) {
                            Image(systemName: "repeat")
                        }
                        .toggleStyle(.button)
                        .tint(MeeqatColors.champagneGold)
                        .onChange(of: loopSelection) { _, newVal in
                            if store.previewPlayer.currentKind == .selection {
                                store.previewPlayer.setLoop(newVal)
                            }
                        }
                    }

                    Toggle(isOn: $autoPreview) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.t("clip_auto")).font(MeeqatFonts.titleMedium(13.5)).foregroundStyle(MeeqatColors.ivoryText)
                            Text(store.t("clip_auto_hint")).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)
                        }
                    }
                    .toggleStyle(.switch)
                    .tint(MeeqatColors.champagneGold)

                    Button {
                        store.previewPlayer.stop()
                        onSave(selection)
                    } label: {
                        Text("\(store.t("clip_save")) · \(FormattingHelpers.clipTime(selection.lengthMs))")
                            .font(MeeqatFonts.labelLarge())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(MeeqatColors.champagneGold)
                    .foregroundStyle(MeeqatColors.obsidianDeep)
                }
                .padding(20)
            } else if loadError {
                Text(store.t("clip_error"))
                    .foregroundStyle(MeeqatColors.coralAlert)
                    .padding(40)
            } else {
                ProgressView().padding(40)
            }
        }
        .frame(width: 620, height: 590)
        .background(MeeqatColors.obsidianDeep)
        .onAppear {
            loadWaveform()
        }
        .onDisappear {
            store.previewPlayer.stop()
        }
    }

    private func edgeControlCard(edge: ClipEdge, current: Int64, minVal: Int64, maxVal: Int64, total: Int64, selection: ClipRange) -> some View {
        let isStart = edge == .start
        let kind: AuditionKind = isStart ? .start : .end
        let active = store.previewPlayer.isPlaying && store.previewPlayer.currentKind == kind
        return VStack(spacing: 8) {
            Text(store.t(isStart ? "start" : "end"))
                .font(MeeqatFonts.labelSmall())
                .foregroundStyle(MeeqatColors.mutedIvory)
            Text(FormattingHelpers.clipTime(current))
                .font(MeeqatFonts.tabularTime(22))
                .foregroundStyle(MeeqatColors.champagneGold)
            HStack(spacing: 12) {
                Button {
                    let next = selection.adjust(edge, requested: current - ClipRange.stepMs, total: total)
                    startMs = next.startMs; endMs = next.endMs
                    if autoPreview { audition(edge: edge, range: next) }
                } label: {
                    Image(systemName: "minus.circle")
                }
                .buttonStyle(.plain)
                .disabled(current <= minVal)
                .foregroundStyle(MeeqatColors.ivoryText)

                Text("0.1 s").font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)

                Button {
                    let next = selection.adjust(edge, requested: current + ClipRange.stepMs, total: total)
                    startMs = next.startMs; endMs = next.endMs
                    if autoPreview { audition(edge: edge, range: next) }
                } label: {
                    Image(systemName: "plus.circle")
                }
                .buttonStyle(.plain)
                .disabled(current >= maxVal)
                .foregroundStyle(MeeqatColors.ivoryText)
            }

            Button {
                if active { store.previewPlayer.stop() }
                else { audition(edge: edge, range: selection) }
            } label: {
                Label(store.t(active ? "stop_audio" : (isStart ? "clip_start" : "clip_end")), systemImage: active ? "stop.fill" : "play.fill")
                    .font(MeeqatFonts.labelSmall())
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(MeeqatColors.champagneGold)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .meeqatCard(highlighted: active, radius: 16)
    }

    private func audition(edge: ClipEdge, range: ClipRange) {
        let clip = range.audition(edge)
        store.previewPlayer.playPreview(
            sound: sound, customPath: store.settings.customAudioFilePath, alarm: alarm,
            clip: clip, kind: edge == .start ? .start : .end, loop: false
        )
    }

    private func loadWaveform() {
        let path = store.settings.customAudioFilePath
        Task.detached {
            do {
                let wf = try AudioWaveform.read(sound: sound, customPath: path)
                await MainActor.run {
                    self.waveform = wf
                    let validInit = initialRange.flatMap { $0.endMs <= wf.durationMs ? $0 : nil }
                    self.startMs = validInit?.startMs ?? 0
                    self.endMs = validInit?.endMs ?? wf.durationMs
                    self.zoomStartMs = 0
                    self.zoomEndMs = wf.durationMs
                }
            } catch {
                await MainActor.run { self.loadError = true }
            }
        }
    }
}
