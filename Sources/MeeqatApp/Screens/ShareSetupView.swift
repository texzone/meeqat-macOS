import AppKit
import MeeqatCore
import SwiftUI

struct ShareSetupView: View {
    @EnvironmentObject var store: MeeqatStore

    private enum Mode: String, CaseIterable, Identifiable {
        case share
        case importCode

        var id: String { rawValue }
    }

    @State private var mode: Mode = .share
    @State private var shareSelection: Set<ShareCategory> = ShareCategory.allSet
    @State private var importCodeInput: String = ""
    @State private var importSelection: Set<ShareCategory> = []
    @State private var lastDecodedCode: String = ""

    private var generatedCode: String? {
        store.generateShareCode(categories: shareSelection)
    }

    private var decodedResult: Result<ShareableSettingsBundle, ShareCodeError>? {
        let trimmed = importCodeInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return store.decodeShareCode(trimmed)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("", selection: $mode) {
                Text(store.t("share_tab")).tag(Mode.share)
                Text(store.t("import_tab")).tag(Mode.importCode)
            }
            .pickerStyle(.segmented)

            if mode == .share {
                shareTab
            } else {
                importTab
            }
        }
    }

    // MARK: - Share Tab

    private var shareTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(store.t("share_intro"))
                .font(MeeqatFonts.bodyMedium())
                .foregroundStyle(MeeqatColors.mutedIvory)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .meeqatCard(radius: 14)

            HStack {
                Text(store.t("share_choose_categories"))
                    .font(MeeqatFonts.titleMedium())
                    .foregroundStyle(MeeqatColors.champagneGold)
                Spacer()
                Button(store.t("share_select_all")) {
                    shareSelection = ShareCategory.allSet
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(shareSelection.count == ShareCategory.allCases.count)

                Button(store.t("share_clear_selection")) {
                    shareSelection.removeAll()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(shareSelection.isEmpty)
            }

            VStack(spacing: 8) {
                ForEach(ShareCategory.allCases) { category in
                    let isSelected = shareSelection.contains(category)
                    Button {
                        if isSelected { shareSelection.remove(category) }
                        else { shareSelection.insert(category) }
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                                .font(.system(size: 17))
                                .foregroundStyle(isSelected ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(store.t(category.titleKey))
                                        .font(MeeqatFonts.titleMedium(14))
                                        .foregroundStyle(MeeqatColors.ivoryText)
                                    Spacer()
                                    Text(currentCategorySummary(category))
                                        .font(MeeqatFonts.labelSmall(11))
                                        .foregroundStyle(MeeqatColors.champagneGold)
                                        .lineLimit(1)
                                }
                                Text(store.t(category.descriptionKey))
                                    .font(MeeqatFonts.labelSmall())
                                    .foregroundStyle(MeeqatColors.mutedIvory)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(12)
                        .meeqatCard(elevated: isSelected, highlighted: isSelected, radius: 14)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Generated Code Card
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(store.t("share_code_label"))
                        .font(MeeqatFonts.titleMedium())
                        .foregroundStyle(MeeqatColors.champagneGold)
                    Spacer()
                    if let code = generatedCode {
                        Text(store.tf("share_code_chars", code.count))
                            .font(MeeqatFonts.labelSmall())
                            .foregroundStyle(MeeqatColors.mutedIvory)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(MeeqatColors.obsidianElevated))
                    }
                }

                if let code = generatedCode {
                    Text(code)
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(MeeqatColors.ivoryText)
                        .textSelection(.enabled)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(MeeqatColors.obsidianDeep)
                                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(MeeqatColors.subtleBorder))
                        )

                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(code, forType: .string)
                        store.showToast(store.t("share_copied"))
                    } label: {
                        Label(store.t("share_copy_code"), systemImage: "doc.on.doc")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(MeeqatColors.champagneGold)
                    .foregroundStyle(MeeqatColors.obsidianDeep)
                } else {
                    Text(store.t("share_select_at_least_one"))
                        .font(MeeqatFonts.bodyMedium())
                        .foregroundStyle(MeeqatColors.mutedIvory)
                }
            }
            .padding(14)
            .meeqatCard(radius: 16)
        }
    }

    // MARK: - Import Tab

    private var importTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(store.t("import_intro"))
                .font(MeeqatFonts.bodyMedium())
                .foregroundStyle(MeeqatColors.mutedIvory)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .meeqatCard(radius: 14)

            VStack(alignment: .leading, spacing: 10) {
                TextField(store.t("import_code_placeholder"), text: $importCodeInput, axis: .vertical)
                    .font(.system(size: 13, design: .monospaced))
                    .lineLimit(2...4)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: importCodeInput) { _, newValue in
                        syncImportSelection(for: newValue)
                    }

                HStack(spacing: 8) {
                    Button {
                        if let clip = NSPasteboard.general.string(forType: .string) {
                            importCodeInput = clip
                            syncImportSelection(for: clip)
                        }
                    } label: {
                        Label(store.t("import_paste"), systemImage: "doc.on.clipboard")
                    }
                    .buttonStyle(.bordered)
                    .tint(MeeqatColors.champagneGold)

                    if !importCodeInput.isEmpty {
                        Button(store.t("share_clear_selection")) {
                            importCodeInput = ""
                            importSelection = []
                            lastDecodedCode = ""
                        }
                        .buttonStyle(.bordered)
                    }
                    Spacer()
                }
            }
            .padding(14)
            .meeqatCard(radius: 16)

            if let result = decodedResult {
                switch result {
                case .failure(let error):
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(MeeqatColors.amberWarn)
                        Text(errorMessage(for: error))
                            .font(MeeqatFonts.bodyMedium())
                            .foregroundStyle(MeeqatColors.amberWarn)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .meeqatCard(radius: 14)

                case .success(let bundle):
                    let available = bundle.orderedIncludedCategories
                    let effective = importSelection.intersection(bundle.includedCategories)

                    HStack {
                        Text(store.t("import_choose_categories"))
                            .font(MeeqatFonts.titleMedium())
                            .foregroundStyle(MeeqatColors.champagneGold)
                        Spacer()
                        Button(store.t("share_select_all")) {
                            importSelection = bundle.includedCategories
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(effective.count == available.count)

                        Button(store.t("share_clear_selection")) {
                            importSelection.removeAll()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(effective.isEmpty)
                    }

                    VStack(spacing: 8) {
                        ForEach(available) { category in
                            let isSelected = importSelection.contains(category)
                            Button {
                                if isSelected { importSelection.remove(category) }
                                else { importSelection.insert(category) }
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                                        .font(.system(size: 17))
                                        .foregroundStyle(isSelected ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                                        .padding(.top, 2)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(store.t(category.titleKey))
                                            .font(MeeqatFonts.titleMedium(14))
                                            .foregroundStyle(MeeqatColors.ivoryText)
                                        Text(bundleCategorySummary(bundle, category: category))
                                            .font(MeeqatFonts.labelSmall())
                                            .foregroundStyle(MeeqatColors.champagneGold)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer()
                                }
                                .padding(12)
                                .meeqatCard(elevated: isSelected, highlighted: isSelected, radius: 14)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Helpful non-blocking notes
                    let notes = importNotes(for: bundle, selected: effective)
                    if !notes.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(notes, id: \.self) { note in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "info.circle")
                                        .foregroundStyle(MeeqatColors.champagneGold)
                                        .padding(.top, 1)
                                    Text(note)
                                        .font(MeeqatFonts.labelSmall())
                                        .foregroundStyle(MeeqatColors.mutedIvory)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .meeqatCard(radius: 14)
                    }

                    Button {
                        _ = store.importShareBundle(bundle, selectedCategories: effective)
                    } label: {
                        Label(store.t("import_apply"), systemImage: "square.and.arrow.down")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(MeeqatColors.champagneGold)
                    .foregroundStyle(MeeqatColors.obsidianDeep)
                    .disabled(effective.isEmpty)
                }
            } else {
                Text(store.t("import_error_empty"))
                    .font(MeeqatFonts.bodyMedium())
                    .foregroundStyle(MeeqatColors.mutedIvory)
            }
        }
    }

    // MARK: - Helpers

    private func syncImportSelection(for raw: String) {
        let normalized = raw.filter { !$0.isWhitespace }
        guard normalized != lastDecodedCode else { return }
        if case .success(let bundle) = store.decodeShareCode(raw) {
            importSelection = bundle.includedCategories
            lastDecodedCode = normalized
        } else {
            lastDecodedCode = ""
        }
    }

    private func errorMessage(for error: ShareCodeError) -> String {
        switch error {
        case .empty: return store.t("import_error_empty")
        case .invalidPrefix: return store.t("import_error_prefix")
        case .unsupportedVersion: return store.t("import_error_version")
        case .invalidBase64, .corrupted, .invalidChecksum, .emptySelection:
            return store.t("import_error_invalid")
        }
    }

    private func importNotes(for bundle: ShareableSettingsBundle, selected: Set<ShareCategory>) -> [String] {
        var notes: [String] = []
        if bundle.referencesCustomAudio(for: selected) && !store.hasLocalCustomAudio {
            notes.append(store.t("import_note_custom_audio"))
        }
        if bundle.referencesCustomPhoto(for: selected) && (!store.hasLocalAlarmPhoto || !store.hasLocalWallpaperPhoto) {
            notes.append(store.t("import_note_custom_photo"))
        }
        if bundle.referencesNightSkies(for: selected) {
            notes.append(store.t("import_note_night_skies"))
        }
        if bundle.ignoredPlatformExtrasCount > 0 {
            notes.append(store.t("import_note_platform_ignored"))
        }
        return notes
    }

    private func currentCategorySummary(_ category: ShareCategory) -> String {
        let s = store.settings
        switch category {
        case .calculation:
            return "\(store.t(s.calculationMethod.labelKey)) · \(store.t(s.madhab.labelKey))"
        case .sounds:
            return "\(store.soundName(s.notificationSound, alarm: false)) · \(store.soundName(s.alarmSound, alarm: true))"
        case .notifications:
            return s.isSilentMode ? store.t("summary_silent") : store.t("summary_alerts")
        case .alarms:
            let active = store.alarmRules.filter(\.enabled).count
            return store.tf("share_preview_alarms_count", active)
        case .themes:
            return "\(store.t(s.todayTheme.labelKey)) · \(store.t(s.showSevenTimes ? "seven_times" : "swipe_up"))"
        case .wallpaper:
            if store.wallpaperStyle.background == .skies {
                return store.tf("share_preview_skies_count", store.wallpaperStyle.skies.count)
            }
            return store.t(store.wallpaperStyle.background.labelKey)
        case .personalization:
            let langLabel = s.appLanguageCode.flatMap { code in
                MeeqatLanguage.supported.first(where: { $0.code == code })?.displayName
            } ?? store.t("system_language")
            let count = s.customNames.values.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
            return count > 0 ? "\(langLabel) · \(store.tf("share_preview_custom_names_count", count))" : langLabel
        case .appPreferences:
            return store.t(s.updateCheckInterval.labelKey)
        }
    }

    private func bundleCategorySummary(_ bundle: ShareableSettingsBundle, category: ShareCategory) -> String {
        switch category {
        case .calculation:
            guard let c = bundle.calculation else { return "" }
            var parts = [store.t(c.calculationMethod.labelKey), store.t(c.madhab.labelKey), store.t(c.hijri.mode.labelKey)]
            if c.hijri.clampedOffset != 0 {
                parts.append(String(format: "%+d d", c.hijri.clampedOffset))
            }
            return parts.joined(separator: " · ")
        case .sounds:
            guard let s = bundle.sounds else { return "" }
            return "\(store.soundName(s.notificationSound, alarm: false)) · \(store.soundName(s.alarmSound, alarm: true))"
        case .notifications:
            guard let n = bundle.notifications else { return "" }
            let allMuted = PrayerType.obligatoryPrayers.allSatisfy { !(n.perPrayer[$0]?.athanSoundEnabled ?? true) }
            return allMuted ? store.t("summary_silent") : store.t("summary_alerts")
        case .alarms:
            guard let a = bundle.alarms else { return "" }
            var parts = [
                store.tf("share_preview_alarms_count", a.rules.count),
                store.t(a.ishaWindowEndMode.labelKey),
                store.t(a.alarmBackground.labelKey),
            ]
            if a.snoozeOptions.superEnabled { parts.append(store.t("super_snooze")) }
            if a.snoozeOptions.finalEnabled { parts.append(store.t("final_reminder")) }
            return parts.joined(separator: " · ")
        case .themes:
            guard let t = bundle.themes else { return "" }
            return "\(store.t(t.todayTheme.labelKey)) · \(store.t(t.showSevenTimes ? "seven_times" : "swipe_up"))"
        case .wallpaper:
            guard let w = bundle.wallpaper else { return "" }
            var parts = [
                w.style.background == .skies
                    ? store.tf("share_preview_skies_count", w.style.skies.count)
                    : store.t(w.style.background.labelKey),
                "\(w.style.size)pt",
            ]
            if w.style.gold { parts.append(store.t("wall_gold")) }
            return parts.joined(separator: " · ")
        case .personalization:
            guard let p = bundle.personalization else { return "" }
            let langLabel = p.appLanguageCode.flatMap { code in
                MeeqatLanguage.supported.first(where: { $0.code == code })?.displayName
            } ?? store.t("system_language")
            return p.customNames.isEmpty
                ? langLabel
                : "\(langLabel) · \(store.tf("share_preview_custom_names_count", p.customNames.count))"
        case .appPreferences:
            guard let a = bundle.appPreferences else { return "" }
            return store.t(a.updateCheckInterval.labelKey)
        }
    }
}
