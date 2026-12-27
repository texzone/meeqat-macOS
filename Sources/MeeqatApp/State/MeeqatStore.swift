import AppKit
import CoreLocation
import EventKit
import Foundation
import MeeqatCore
import ServiceManagement
import SwiftUI
@preconcurrency import UserNotifications

public enum AppTab: String, CaseIterable, Identifiable {
    case today
    case alarms
    case qibla
    case timetable
    case settings

    public var id: String { rawValue }
}

public enum UpdaterUiState: Sendable {
    case idle
    case checking
    case upToDate(latestTag: String)
    case available(GitHubReleaseInfo)
    case downloading(release: GitHubReleaseInfo, downloaded: Int64, total: Int64)
    case readyToInstall(release: GitHubReleaseInfo, fileURL: URL, sha256Verified: Bool)
    case error(String)
}

public struct ReliabilityStatus: Sendable {
    public var notificationsGranted: Bool
    public var launchAtLoginEnabled: Bool
    public var locationAuthorized: Bool
    public var calendarAuthorized: Bool
}

@MainActor
public final class MeeqatStore: NSObject, ObservableObject, CLLocationManagerDelegate, UNUserNotificationCenterDelegate {
    @Published public var selectedTab: AppTab = .today
    @Published public var settings: AppSettings
    @Published public var alarmRules: [PrayerAlarmRule]
    @Published public var alarmDefaults: AlarmDefaults
    @Published public var wallpaperStyle: WallpaperStyle
    @Published public var pendingRepeats: [PendingRepeat] = []
    @Published public var now: Date = Date()
    @Published public var cityResults: [OfflineCity] = []
    @Published public var isLocating: Bool = false
    @Published public var statusToast: String?
    @Published public var updaterState: UpdaterUiState = .idle
    @Published public var hasSavedToken: Bool
    @Published public var canUndoProfile: Bool = false
    @Published public var activeAlarm: ActiveAlarmPayload?
    @Published public var isAthanPlaying: Bool = false
    @Published public var reliability = ReliabilityStatus(
        notificationsGranted: false,
        launchAtLoginEnabled: false,
        locationAuthorized: false,
        calendarAuthorized: false
    )
    @Published public var manualCompassHeading: Double = 0
    @Published public var liveHeadingAvailable: Bool = false
    @Published public var showingLocationSheet: Bool = false
    @Published public var showingHomePicker: Bool = false
    @Published public var hasSyncedCalendar: Bool = false
    @Published public var zenModeEnabled: Bool = false
    @Published public var isDownloadingWallpapers: Bool = false

    public let dataStore: MeeqatDataStore
    public let cityDb: OfflineCityDatabase
    public let repeatManager: RepeatStateManager
    public let nightSkyStore: NightSkyStore
    public let tokenStore: SecureTokenStore
    public let previewPlayer = MeeqatAudioPlayer()
    public let alarmPlayer = MeeqatAudioPlayer()
    public let athanPlayer = MeeqatAudioPlayer()

    private struct ProfileChange {
        let alarms: [AlarmTimeChange]
        let resumed: Bool
    }
    private var profileHistory: [ProfileChange] = []
    private var clockTimer: Timer?
    private var scheduledTimers: [Timer] = []
    private var wallpaperTimer: Timer?
    private var locationManager: CLLocationManager?
    private var locationContinuation: CheckedContinuation<CLLocation?, Never>?
    private var activeAthanRepeatKey: String?
    private var toastTask: Task<Void, Never>?
    private var skyHydrationTask: Task<Void, Never>?

    public var onShowAlarmWindow: ((ActiveAlarmPayload) -> Void)?
    public var onCloseAlarmWindow: (() -> Void)?
    public var onUpdateFloatingWidget: ((DesktopWidgetStyle?) -> Void)?

    public override init() {
        let store = MeeqatDataStore()
        self.dataStore = store
        self.cityDb = OfflineCityDatabase()
        self.repeatManager = RepeatStateManager(storageURL: store.repeatStorageURL)
        self.nightSkyStore = NightSkyStore(directory: store.nightSkiesDirectory)
        self.tokenStore = SecureTokenStore()

        self.settings = store.settings
        self.alarmRules = store.alarmRules
        self.alarmDefaults = store.alarmDefaults
        self.wallpaperStyle = store.wallpaperStyle
        self.pendingRepeats = repeatManager.pendingRepeats
        self.hasSavedToken = tokenStore.hasToken()
        super.init()

        self.cityResults = cityDb.topPopularCities(limit: 20)
        if settings.needsLocationSetup {
            showingLocationSheet = true
        }
        setupNotificationCenterIfBundled()
        refreshReliability()
        startClock()
        rescheduleAll()
        cleanupLegacyPhoneNightSkiesIfNeeded()
        if settings.liveDesktopWallpaperEnabled {
            refreshDesktopWallpaperNow(silent: true)
        } else if wallpaperStyle.background == .skies || settings.alarmBackground == .sky {
            ensureSelectedSkiesDownloaded(refreshDesktopAfter: false)
        }
    }

    // MARK: - Localization Shortcuts

    public var languageCode: String? { settings.appLanguageCode }
    public var locale: Locale { MeeqatLocalizer.shared.locale(for: languageCode) }
    public var isRTL: Bool { MeeqatLocalizer.shared.isRTL(languageCode: languageCode) }

    public func t(_ key: String) -> String {
        MeeqatLocalizer.shared.string(key, language: languageCode)
    }

    public func tf(_ key: String, _ args: Any...) -> String {
        MeeqatLocalizer.shared.formatTemplate(t(key), args: args)
    }

    public func prayerName(_ prayer: PrayerType) -> String {
        MeeqatLocalizer.shared.prayerName(prayer, settings: settings, language: languageCode)
    }

    public func locationLabel(_ loc: LocationConfig) -> String {
        MeeqatLocalizer.shared.locationLabel(loc, language: languageCode)
    }

    public func ruleDescription(_ rule: PrayerAlarmRule) -> String {
        MeeqatLocalizer.shared.ruleDescription(rule, language: languageCode)
    }

    public func soundName(_ sound: MeeqatSound, alarm: Bool) -> String {
        MeeqatLocalizer.shared.soundName(sound, settings: settings, alarm: alarm, language: languageCode)
    }

    // MARK: - Live Clock & Schedule

    public var currentSchedule: PrayerSchedule {
        PrayerSchedule(settings: settings, now: now)
    }

    public var effectiveAlarmRules: [PrayerAlarmRule] {
        TravelerAlarms.effective(saved: alarmRules, defaults: alarmDefaults, enabled: settings.travelerMode)
    }

    public var menuBarCountdownLabel: String {
        let sched = currentSchedule
        let name = prayerName(sched.active.nextPrayer)
        let rem = max(0, Int(sched.active.nextPrayerStart.timeIntervalSince(now)))
        let h = rem / 3600
        let m = (rem % 3600) / 60
        if h > 0 {
            return "\(name) \(h)h \(String(format: "%02d", m))m"
        }
        let s = rem % 60
        return "\(name) \(m)m \(String(format: "%02d", s))s"
    }

    private func startClock() {
        clockTimer?.invalidate()
        clockTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.now = Date()
            }
        }
    }

    public func showToast(_ message: String) {
        statusToast = message
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            if !Task.isCancelled {
                self?.statusToast = nil
            }
        }
    }

    // MARK: - Settings & Location

    public func updateSettings(_ transform: (inout AppSettings) -> Void) {
        settings = dataStore.updateSettings(transform)
        rescheduleAll()
        if settings.liveDesktopWallpaperEnabled {
            refreshDesktopWallpaperNow()
        }
    }

    public func searchCities(_ query: String) {
        cityResults = cityDb.searchCities(query: query, limit: 30)
    }

    public func selectOfflineCity(_ city: OfflineCity) {
        applyNewLocation(city.toLocationConfig(useCurrentLocation: false))
    }

    public func selectManualCoordinates(_ raw: String) -> Bool {
        guard let coords = cityDb.parseCoordinates(raw) else { return false }
        let loc = cityDb.resolveCoordinateToLocation(
            latitude: coords.latitude,
            longitude: coords.longitude,
            useCurrentLocation: false
        )
        applyNewLocation(loc)
        return true
    }

    public func dismissLocationSetup() {
        updateSettings { $0.needsLocationSetup = false }
        showingLocationSheet = false
    }

    public func detectCurrentLocation() {
        guard !isLocating else { return }
        isLocating = true
        Task { [weak self] in
            guard let self else { return }
            defer { self.isLocating = false }
            let fix = await self.requestSingleLocationFix()
            guard let fix else {
                self.showToast(self.t("location_error"))
                return
            }
            let loc = self.cityDb.resolveCoordinateToLocation(
                latitude: fix.coordinate.latitude,
                longitude: fix.coordinate.longitude,
                useCurrentLocation: true
            )
            self.applyNewLocation(loc)
            self.showToast(self.tf("location_saved", self.locationLabel(loc)))
        }
    }

    private func applyNewLocation(_ newLoc: LocationConfig) {
        updateSettings { curr in
            let cc = newLoc.countryCode?.uppercased()
            var method = curr.calculationMethod
            var banner = curr.pendingMethodBanner
            var handled = curr.handledAutoMethodCountry
            if let cc, !cc.isEmpty, handled != cc {
                let rec = CalculationMethodOption.recommendedFor(
                    isoCountryCode: cc,
                    latitude: newLoc.latitude,
                    longitude: newLoc.longitude
                )
                if rec != curr.calculationMethod {
                    banner = MethodUpdateBanner(oldMethod: curr.calculationMethod, newMethod: rec, countryCode: cc)
                    method = rec
                }
                handled = cc
            }
            curr = curr.withPrayerLocation(newLoc)
            curr.calculationMethod = method
            curr.highLatitudeRule = HighLatitudeOption.recommendedFor(latitude: newLoc.latitude)
            curr.handledAutoMethodCountry = handled
            curr.pendingMethodBanner = banner
        }
    }

    public func setHomeBase(_ place: LocationConfig) {
        updateSettings { $0 = $0.withHomeBase(place) }
    }

    public func setHomeCoordinates(_ raw: String) -> Bool {
        guard let coords = cityDb.parseCoordinates(raw) else { return false }
        let home = cityDb.resolveCoordinateToLocation(latitude: coords.latitude, longitude: coords.longitude, useCurrentLocation: false)
        setHomeBase(home)
        return true
    }

    public func markTravelerPromptSeen() {
        if settings.suggestTravelerMode {
            updateSettings { $0.travelPromptSeen = true }
        }
    }

    public func setTravelerMode(_ enabled: Bool) {
        guard settings.travelerMode != enabled else { return }
        if enabled {
            dataStore.seedDefaultsIfEmpty()
            dataStore.ensureTravelerTargets()
            alarmRules = dataStore.alarmRules
        }
        let previous = TravelerAlarms.effective(saved: alarmRules, defaults: alarmDefaults, enabled: settings.travelerMode)
        let current = TravelerAlarms.effective(saved: alarmRules, defaults: alarmDefaults, enabled: enabled)
        updateSettings {
            $0.travelerMode = enabled
            $0.travelPromptSeen = true
        }
        for (old, new) in zip(previous, current) where old.enabled && !new.enabled {
            repeatManager.cancelForRule(old.id)
        }
        pendingRepeats = repeatManager.pendingRepeats
        rescheduleAll()
    }

    public func undoMethodUpdate() {
        updateSettings { curr in
            guard let banner = curr.pendingMethodBanner else { return }
            curr.calculationMethod = banner.oldMethod
            curr.pendingMethodBanner = nil
        }
    }

    public func acknowledgeMethodUpdate() {
        updateSettings { $0.pendingMethodBanner = nil }
    }

    public func updateHijri(mode: HijriCalendarMode? = nil, dayOffset: Int? = nil) {
        updateSettings { curr in
            if let mode { curr.hijri.mode = mode }
            if let dayOffset { curr.hijri.dayOffset = min(max(-2, dayOffset), 2) }
        }
    }

    public func updatePrayerNotification(_ prayer: PrayerType, _ transform: (inout PerPrayerNotificationConfig) -> Void) {
        updateSettings { curr in
            var cfg = curr.notificationConfig(for: prayer)
            transform(&cfg)
            curr.prayerNotifications[prayer] = cfg
        }
    }

    public func toggleGlobalSilentMode(_ silent: Bool) {
        updateSettings { curr in
            for p in PrayerType.obligatoryPrayers {
                var cfg = curr.notificationConfig(for: p)
                cfg.athanSoundEnabled = !silent
                curr.prayerNotifications[p] = cfg
            }
        }
    }

    // MARK: - Alarms & Profiles

    public func applyAlarmDefaults(_ defaults: AlarmDefaults) {
        dataStore.applyDefaults(defaults)
        alarmDefaults = dataStore.alarmDefaults
        alarmRules = dataStore.alarmRules
        rescheduleAll()
        showToast(t("saved_defaults"))
    }

    public func applyAlarmProfile(_ profile: AlarmProfile) {
        let changes = dataStore.applyProfile(profile)
        alarmRules = dataStore.alarmRules
        let resumed = !settings.alarmsMasterEnabled
        if resumed {
            updateSettings { $0.alarmsMasterEnabled = true }
        }
        if changes.isEmpty && !resumed { return }
        if profileHistory.count == 5 { profileHistory.removeFirst() }
        profileHistory.append(ProfileChange(alarms: changes, resumed: resumed))
        canUndoProfile = true
        rescheduleAll()
    }

    public func undoAlarmProfile() {
        guard let last = profileHistory.last else { return }
        if !dataStore.undoProfile(last.alarms) {
            profileHistory.removeAll()
            canUndoProfile = false
            showToast(t("undo_conflict"))
            return
        }
        alarmRules = dataStore.alarmRules
        if last.resumed {
            updateSettings { $0.alarmsMasterEnabled = false }
        }
        for change in last.alarms where change.before?.enabled != true {
            repeatManager.cancelForRule(change.after.id)
        }
        pendingRepeats = repeatManager.pendingRepeats
        profileHistory.removeLast()
        canUndoProfile = !profileHistory.isEmpty
        rescheduleAll()
    }

    public func saveAlarmRule(_ rule: PrayerAlarmRule) {
        if !rule.enabled && rule.id != 0 {
            repeatManager.cancelForRule(rule.id)
            pendingRepeats = repeatManager.pendingRepeats
        }
        let primary = alarmRules.first { $0.prayer == rule.prayer }
        _ = dataStore.upsertRule(rule)
        alarmRules = dataStore.alarmRules
        if rule.prayer.isObligatory, primary?.id == rule.id,
           (primary?.value != rule.value || primary?.timingMode != rule.timingMode) {
            profileHistory.removeAll()
            canUndoProfile = false
        }
        rescheduleAll()
    }

    public func toggleAlarmRule(_ rule: PrayerAlarmRule, enabled: Bool) {
        if !enabled {
            repeatManager.cancelForRule(rule.id)
            pendingRepeats = repeatManager.pendingRepeats
        }
        _ = dataStore.setRuleEnabled(rule, enabled: enabled)
        alarmRules = dataStore.alarmRules
        rescheduleAll()
    }

    public func deleteAlarmRule(_ id: Int64) {
        repeatManager.cancelForRule(id)
        pendingRepeats = repeatManager.pendingRepeats
        let rule = alarmRules.first { $0.id == id }
        let wasPrimary = rule != nil && alarmRules.first(where: { $0.prayer == rule!.prayer })?.id == id
        dataStore.deleteRule(id: id)
        alarmRules = dataStore.alarmRules
        if let rule, rule.prayer.isObligatory, wasPrimary {
            profileHistory.removeAll()
            canUndoProfile = false
        }
        rescheduleAll()
    }

    public func setAlarmsMasterEnabled(_ enabled: Bool) {
        profileHistory = profileHistory.map { ProfileChange(alarms: $0.alarms, resumed: false) }
        updateSettings { $0.alarmsMasterEnabled = enabled }
    }

    public func acknowledgeRepeat(key: String) {
        repeatManager.acknowledge(key: key)
        pendingRepeats = repeatManager.pendingRepeats
        if activeAlarm?.occurrence.key == key {
            dismissActiveAlarm()
        }
        if activeAthanRepeatKey == key {
            stopPlayingAthan()
        }
        rescheduleAll()
    }

    // MARK: - Alarm Ringing & Athan Playback

    public func triggerAlarm(payload: ActiveAlarmPayload, expectedDueMillis: Int64? = nil) {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        // Guard against duplicate trigger for an already-ringing occurrence
        if activeAlarm?.occurrence.key == payload.occurrence.key { return }
        guard repeatManager.onDelivery(spec: payload.occurrence, expectedDueMillis: expectedDueMillis, nowMillis: nowMs) else {
            return
        }
        pendingRepeats = repeatManager.pendingRepeats

        if settings.alarmDeliveryMode == .popupNotification {
            let endStr = FormattingHelpers.formatTime(
                Date(timeIntervalSince1970: Double(payload.occurrence.endMillis) / 1000.0),
                timeZone: settings.location.timeZone,
                locale: locale
            )
            let statusText = payload.dynamicStatusText(at: nowMs, language: languageCode)
            let body = statusText.isEmpty
                ? tf("window_ends", endStr)
                : "\(statusText) · \(tf("window_ends", endStr))"
            postSystemNotification(
                id: "alarm-popup-\(payload.occurrence.key)-\(nowMs)",
                title: payload.prayerName,
                body: body,
                playSound: !settings.isSilentMode
            )
            rescheduleAll()
            return
        }

        activeAlarm = payload
        onShowAlarmWindow?(payload)

        let plan = alarmPlayer.playAlarm(
            sound: payload.sound,
            customPath: payload.customAudioFilePath,
            playback: payload.playbackDuration,
            crescendo: payload.crescendo
        ) { [weak self] in
            guard let self else { return }
            let endMs = Int64(Date().timeIntervalSince1970 * 1000)
            self.repeatManager.ensureQuietGapAfter(spec: payload.occurrence, ringEndMillis: endMs)
            self.pendingRepeats = self.repeatManager.pendingRepeats
            self.rescheduleAll()
        }

        // Proactively ensure quiet gap if planned duration overlaps the initial repeat interval
        repeatManager.ensureQuietGapAfter(spec: payload.occurrence, ringEndMillis: nowMs + plan.expectedTotalMs)
        pendingRepeats = repeatManager.pendingRepeats
        rescheduleAll()
    }

    public func dismissActiveAlarm() {
        if let active = activeAlarm {
            repeatManager.acknowledge(key: active.occurrence.key)
            pendingRepeats = repeatManager.pendingRepeats
        }
        alarmPlayer.stop()
        activeAlarm = nil
        onCloseAlarmWindow?()
        rescheduleAll()
    }

    public func snoozeActiveAlarm(kind: SnoozeKind = .standard) {
        guard let active = activeAlarm else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        guard let dueMs = active.deadline(kind: kind, nowMs: nowMs) else {
            showToast(t("snooze_exceeds"))
            return
        }
        if repeatManager.snooze(spec: active.occurrence, dueMillis: dueMs) {
            pendingRepeats = repeatManager.pendingRepeats
            let dueDate = Date(timeIntervalSince1970: Double(dueMs) / 1000.0)
            let dueText = FormattingHelpers.formatTime(dueDate, timeZone: settings.location.timeZone, locale: locale)
            showToast(tf("snoozed_until", dueText))
            postSystemNotification(
                id: "snooze-\(active.occurrence.key)",
                title: "\(active.prayerName) · \(t("snoozed"))",
                body: tf("snoozed_until", dueText)
            )
        }
        alarmPlayer.stop()
        activeAlarm = nil
        onCloseAlarmWindow?()
        rescheduleAll()
    }

    public func scheduleTestAlarm5s() {
        let now = Date()
        let fireDate = now.addingTimeInterval(5)
        let schedule = PrayerSchedule(settings: settings, now: now)
        let prayer = schedule.active.currentPrayer == .qiyam ? .isha : schedule.active.currentPrayer
        let windowStart = fireDate.addingTimeInterval(-30 * 60)
        let windowEnd = fireDate.addingTimeInterval(30 * 60)
        let spec = RepeatSpec.alarm(id: -1, start: fireDate, minutes: 0, end: windowEnd, windowStart: windowStart)
        let payload = ActiveAlarmPayload(
            ruleId: -1,
            prayer: prayer,
            prayerName: prayerName(prayer),
            ruleDescription: t("test_alarm"),
            customLabel: "",
            progressDisplay: settings.alertProgressDisplay,
            sound: settings.alarmSound,
            playbackDuration: settings.alarmPlaybackDuration.forSound(settings.alarmSound),
            crescendo: false,
            snoozeMinutes: 5,
            snoozeOptions: settings.snoozeOptions,
            background: settings.alarmBackground,
            alarmSky: settings.alarmSky,
            alarmPhotoPath: settings.alarmPhotoPath,
            todayTheme: settings.todayTheme,
            dynamicSkyTheme: settings.dynamicSkyTheme,
            customAudioFilePath: settings.customAudioFilePath,
            occurrence: spec,
            isTest: true
        )
        showToast(t("test_in_5"))
        let timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.triggerAlarm(payload: payload)
            }
        }
        scheduledTimers.append(timer)
    }

    public func scheduleTestAthan5s() {
        showToast(t("test_in_5"))
        let prayer = currentSchedule.active.nextPrayer
        let timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let sound = self.settings.notificationSound
                let playback = self.settings.playbackDuration.forSound(sound)
                self.playAthanNotification(prayer: prayer, sound: sound, playback: playback, repeatKey: nil)
            }
        }
        scheduledTimers.append(timer)
    }

    public func playAthanNotification(prayer: PrayerType, sound: MeeqatSound, playback: AudioPlaybackDuration, repeatKey: String?, customBody: String? = nil) {
        let name = prayerName(prayer)
        let timeStr = FormattingHelpers.formatTime(Date(), timeZone: settings.location.timeZone, locale: locale)
        let body = customBody ?? tf("notif_athan_body", name, locationLabel(settings.location), timeStr)
        postSystemNotification(
            id: repeatKey ?? "athan-\(prayer.storageKey)-\(Int(Date().timeIntervalSince1970))",
            title: tf("notif_athan_title", name),
            body: body
        )
        activeAthanRepeatKey = repeatKey
        isAthanPlaying = true
        athanPlayer.playNotification(sound: sound, customPath: settings.customAudioFilePath, duration: playback) { [weak self] in
            self?.isAthanPlaying = false
            self?.activeAthanRepeatKey = nil
        }
    }

    public func stopPlayingAthan() {
        athanPlayer.stop()
        previewPlayer.stop()
        isAthanPlaying = false
        activeAthanRepeatKey = nil
    }

    // MARK: - Background Scheduler (Alarms, Notifications, Reminders, Repeats)

    public func rescheduleAll() {
        for t in scheduledTimers { t.invalidate() }
        scheduledTimers.removeAll()

        let now = Date()
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        repeatManager.pruneExpired(nowMillis: nowMs)
        pendingRepeats = repeatManager.pendingRepeats

        let effective = effectiveAlarmRules
        let occurrences = PrayerAlarmCalculator.findNextOccurrences(rules: effective, settings: settings, now: now)

        // 1. Schedule primary prayer alarms within the next 24h
        for occ in occurrences {
            let delay = occ.triggerAt.timeIntervalSince(now)
            guard delay > 0 && delay <= 86_400 else { continue }
            let spec = RepeatSpec.alarm(id: occ.rule.id, start: occ.triggerAt, minutes: occ.rule.repeatMinutes, end: occ.windowEnd, windowStart: occ.windowStart)
            let payload = buildPayload(for: occ.rule, spec: spec, isSnoozed: false)
            let timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
                Task { @MainActor in
                    self?.triggerAlarm(payload: payload)
                }
            }
            scheduledTimers.append(timer)
        }

        // 2. Schedule pending repeats & snoozed alarms
        for pending in pendingRepeats {
            let delay = max(0.5, pending.at.timeIntervalSince(now))
            guard delay <= 86_400 else { continue }
            if pending.spec.isAlarm {
                let parts = pending.key.split(separator: "/")
                let ruleId = parts.count >= 2 ? Int64(parts[1]) ?? -1 : -1
                if let rule = effective.first(where: { $0.id == ruleId }) {
                    let payload = buildPayload(for: rule, spec: pending.spec, isSnoozed: pending.snoozed)
                    let dueMs = pending.dueMillis
                    let timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
                        Task { @MainActor in
                            self?.triggerAlarm(payload: payload, expectedDueMillis: dueMs)
                        }
                    }
                    scheduledTimers.append(timer)
                }
            } else {
                let parts = pending.key.split(separator: "/")
                if parts.count >= 2 {
                    let prayer = PrayerType.fromStorageKey(String(parts[1]))
                    let cfg = settings.notificationConfig(for: prayer)
                    let dueMs = pending.dueMillis
                    let spec = pending.spec
                    let timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
                        Task { @MainActor in
                            guard let self else { return }
                            let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
                            if self.repeatManager.onDelivery(spec: spec, expectedDueMillis: dueMs, nowMillis: nowMs) {
                                self.pendingRepeats = self.repeatManager.pendingRepeats
                                let liveProgress = AlertProgressFormatter.formatWindow(
                                    windowStartMillis: spec.windowStartMillis,
                                    windowEndMillis: spec.endMillis,
                                    nowMillis: nowMs,
                                    display: self.settings.alertProgressDisplay,
                                    language: self.languageCode
                                )
                                if cfg.athanSoundEnabled {
                                    self.playAthanNotification(
                                        prayer: prayer,
                                        sound: self.settings.notificationSoundFor(prayer),
                                        playback: self.settings.notificationPlaybackFor(prayer),
                                        repeatKey: spec.key,
                                        customBody: liveProgress
                                    )
                                } else {
                                    let name = self.prayerName(prayer)
                                    self.postSystemNotification(
                                        id: spec.key,
                                        title: self.tf("notif_athan_title", name),
                                        body: liveProgress ?? self.locationLabel(self.settings.location)
                                    )
                                }
                                self.rescheduleAll()
                            }
                        }
                    }
                    scheduledTimers.append(timer)
                }
            }
        }

        // 3. Schedule prayer Athan notifications & early reminders for today + tomorrow
        let tz = settings.location.timeZone
        let today = CalendarDate.today(in: tz, now: now)
        let todayTimes = PrayerCalculationEngine.calculateDay(date: today, settings: settings)
        let tomorrowTimes = PrayerCalculationEngine.calculateDay(date: today.addingDays(1), settings: settings)
        let dayAfterTimes = PrayerCalculationEngine.calculateDay(date: today.addingDays(2), settings: settings)

        for (dayTimes, nextTimes) in [(todayTimes, tomorrowTimes), (tomorrowTimes, dayAfterTimes)] {
            for prayer in PrayerType.dailyPrayers {
                let cfg = settings.notificationConfig(for: prayer)
                let start = dayTimes.time(for: prayer)
                let window = PrayerAlarmCalculator.resolveWindow(
                    prayer: prayer, dayTimes: dayTimes, nextDayTimes: nextTimes, ishaEndMode: settings.ishaWindowEndMode
                )

                // Athan alert
                if cfg.athanAlertEnabled {
                    let delay = start.timeIntervalSince(now)
                    if delay > 0 && delay <= 86_400 {
                        let spec = RepeatSpec.notification(prayer: prayer, start: start, minutes: cfg.repeatMinutes, end: window.end)
                        let timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
                            Task { @MainActor in
                                guard let self else { return }
                                if cfg.repeatMinutes > 0 {
                                    _ = self.repeatManager.onDelivery(spec: spec, expectedDueMillis: nil, nowMillis: Int64(Date().timeIntervalSince1970 * 1000))
                                    self.pendingRepeats = self.repeatManager.pendingRepeats
                                }
                                if cfg.athanSoundEnabled {
                                    self.playAthanNotification(
                                        prayer: prayer,
                                        sound: self.settings.notificationSoundFor(prayer),
                                        playback: self.settings.notificationPlaybackFor(prayer),
                                        repeatKey: cfg.repeatMinutes > 0 ? spec.key : nil
                                    )
                                } else {
                                    let name = self.prayerName(prayer)
                                    let tStr = FormattingHelpers.formatTime(start, timeZone: tz, locale: self.locale)
                                    self.postSystemNotification(
                                        id: "athan-\(prayer.storageKey)",
                                        title: self.tf("notif_athan_title", name),
                                        body: self.tf("notif_athan_body", name, self.locationLabel(self.settings.location), tStr)
                                    )
                                }
                                self.rescheduleAll()
                            }
                        }
                        scheduledTimers.append(timer)
                    }
                }

                // Early reminder
                if cfg.reminderEnabled {
                    let remDate = start.addingTimeInterval(-Double(cfg.reminderMinutesBefore * 60))
                    let delay = remDate.timeIntervalSince(now)
                    if delay > 0 && delay <= 86_400 {
                        let mins = cfg.reminderMinutesBefore
                        let timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
                            Task { @MainActor in
                                guard let self else { return }
                                let name = self.prayerName(prayer)
                                let tStr = FormattingHelpers.formatTime(start, timeZone: tz, locale: self.locale)
                                self.postSystemNotification(
                                    id: "rem-\(prayer.storageKey)-\(Int(remDate.timeIntervalSince1970))",
                                    title: self.tf("notif_reminder_title", name),
                                    body: self.tf("notif_reminder_body", mins, name, self.locationLabel(self.settings.location), tStr)
                                )
                            }
                        }
                        scheduledTimers.append(timer)
                    }
                }
            }
        }

        // 4. Schedule "Before Prayer Ends" configurable repeating pop-up reminders
        syncBeforePrayerEndsNotifications(now: now)

        // Midnight reschedule timer
        let midnight = today.addingDays(1).startOfDay(in: tz).addingTimeInterval(2)
        let midnightDelay = max(60, midnight.timeIntervalSince(now))
        let midnightTimer = Timer.scheduledTimer(withTimeInterval: midnightDelay, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.rescheduleAll()
            }
        }
        scheduledTimers.append(midnightTimer)
    }

    private func buildPayload(for rule: PrayerAlarmRule, spec: RepeatSpec, isSnoozed: Bool = false) -> ActiveAlarmPayload {
        let sound = settings.alarmSoundFor(rule)
        let playback = settings.alarmPlaybackFor(rule)
        let desc = rule.label.isEmpty ? ruleDescription(rule) : "\(ruleDescription(rule)) · \(rule.label)"
        return ActiveAlarmPayload(
            ruleId: rule.id,
            prayer: rule.prayer,
            prayerName: prayerName(rule.prayer),
            ruleDescription: desc,
            customLabel: rule.label,
            progressDisplay: settings.alertProgressDisplay,
            isSnoozed: isSnoozed,
            sound: sound,
            playbackDuration: playback,
            crescendo: rule.crescendo,
            snoozeMinutes: rule.snoozeMinutes,
            snoozeOptions: settings.snoozeOptions,
            background: settings.alarmBackground,
            alarmSky: settings.alarmSky,
            alarmPhotoPath: settings.alarmPhotoPath,
            todayTheme: settings.todayTheme,
            dynamicSkyTheme: settings.dynamicSkyTheme,
            customAudioFilePath: settings.customAudioFilePath,
            occurrence: spec,
            isTest: false
        )
    }

    // MARK: - Audio, Photo, Wallpaper, Export & Calendar Sync

    public func importCustomAudioInteractive() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        previewPlayer.stop()
        do {
            let (name, path) = try dataStore.importCustomAudio(from: url)
            alarmRules = dataStore.alarmRules
            updateSettings { curr in
                curr.customAudioDisplayName = name
                curr.customAudioFilePath = path
                if case .custom(let s, _) = curr.playbackDuration, s == .customImported {
                    curr.playbackDuration = .full
                }
                if case .custom(let s, _, _) = curr.alarmPlaybackDuration, s == .customImported {
                    curr.alarmPlaybackDuration = .defaultDuration
                }
                for (p, var cfg) in curr.prayerNotifications {
                    if case .custom(let s, _) = cfg.playbackOverride, s == .customImported {
                        cfg.playbackOverride = nil
                        curr.prayerNotifications[p] = cfg
                    }
                }
            }
            showToast(tf("imported_audio", name))
        } catch {
            showToast(t("audio_error"))
        }
    }

    public func importAlarmPhotoInteractive() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let path = try dataStore.importAlarmPhoto(from: url)
            updateSettings {
                $0.alarmBackground = .photo
                $0.alarmSky = nil
                $0.alarmPhotoPath = path
            }
        } catch {
            showToast(t("wall_image_error"))
        }
    }

    public func importWallpaperPhotoInteractive() -> String? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        let dest = dataStore.wallpaperDirectory.appendingPathComponent("custom_wallpaper_\(Int(Date().timeIntervalSince1970)).jpg")
        try? FileManager.default.copyItem(at: url, to: dest)
        return dest.path
    }

    public func saveAndApplyDesktopWallpaper(_ style: WallpaperStyle, enableAutoRefresh: Bool = true) {
        dataStore.saveWallpaperStyle(style)
        wallpaperStyle = style
        updateSettings { $0.liveDesktopWallpaperEnabled = enableAutoRefresh }
        refreshDesktopWallpaperNow(silent: false)
    }

    public func refreshDesktopWallpaperNow(silent: Bool = false) {
        let sched = currentSchedule
        if wallpaperStyle.background == .skies,
           let currentSky = wallpaperStyle.sky(at: sched.prayerSlot),
           !nightSkyStore.isInstalled(currentSky) {
            if !silent {
                showToast("\(t("downloading")) 4K…")
            }
            ensureSelectedSkiesDownloaded(refreshDesktopAfter: true, showDoneToast: !silent)
            return
        }

        do {
            _ = try WallpaperRenderer.applyToMacDesktop(
                style: wallpaperStyle,
                schedule: sched,
                language: languageCode,
                outputDirectory: dataStore.wallpaperDirectory,
                nightSkyStore: nightSkyStore
            )
            if !silent {
                showToast(t("wall_title"))
            }
            if settings.liveDesktopWallpaperEnabled {
                scheduleDesktopWallpaperRefresh()
            }
            if wallpaperStyle.background == .skies {
                ensureSelectedSkiesDownloaded(refreshDesktopAfter: false)
            }
        } catch {
            if !silent {
                showToast(t("wall_error"))
            }
        }
    }

    /// Ensures any selected Night Skies (prioritizing the current prayer slot) are downloaded in 4K for macOS.
    public func ensureSelectedSkiesDownloaded(refreshDesktopAfter: Bool, showDoneToast: Bool = false) {
        var ordered: [NightSky] = []
        let activeSky = wallpaperStyle.background == .skies ? wallpaperStyle.sky(at: currentSchedule.prayerSlot) : nil
        if let activeSky, !nightSkyStore.isInstalled(activeSky) {
            ordered.append(activeSky)
        }
        if wallpaperStyle.background == .skies {
            for s in wallpaperStyle.skies where !ordered.contains(s) && !nightSkyStore.isInstalled(s) {
                ordered.append(s)
            }
        }
        if settings.alarmBackground == .sky,
           let alarmSky = NightSky.fromAssetName(settings.alarmSky),
           !ordered.contains(alarmSky),
           !nightSkyStore.isInstalled(alarmSky) {
            ordered.append(alarmSky)
        }

        guard !ordered.isEmpty else {
            if refreshDesktopAfter {
                refreshDesktopWallpaperNow(silent: !showDoneToast)
            }
            return
        }

        if skyHydrationTask != nil { return }
        isDownloadingWallpapers = true
        let storeRef = nightSkyStore
        skyHydrationTask = Task { [weak self] in
            defer {
                Task { @MainActor [weak self] in
                    self?.isDownloadingWallpapers = false
                    self?.skyHydrationTask = nil
                }
            }
            var refreshedCurrent = false
            for sky in ordered {
                if Task.isCancelled { break }
                do {
                    _ = try await storeRef.download(sky: sky)
                    if sky == activeSky && refreshDesktopAfter && !refreshedCurrent {
                        refreshedCurrent = true
                        await MainActor.run { [weak self] in
                            self?.refreshDesktopWallpaperNow(silent: !showDoneToast)
                        }
                    }
                } catch {
                    continue
                }
            }
            if refreshDesktopAfter && !refreshedCurrent {
                await MainActor.run { [weak self] in
                    self?.refreshDesktopWallpaperNow(silent: !showDoneToast)
                }
            }
        }
    }

    /// Removes the obsolete portrait `night-skies-v1` cache directory so macOS only retains 4K Mac skies.
    private func cleanupLegacyPhoneNightSkiesIfNeeded() {
        let legacyDir = dataStore.baseDirectory.appendingPathComponent("night-skies-v1", isDirectory: true)
        if FileManager.default.fileExists(atPath: legacyDir.path) {
            try? FileManager.default.removeItem(at: legacyDir)
        }
    }

    public func scheduleDesktopWallpaperRefresh() {
        wallpaperTimer?.invalidate()
        guard settings.liveDesktopWallpaperEnabled else { return }
        let nextRefresh = WallpaperCountdown.nextRefreshDate(schedule: currentSchedule, showText: wallpaperStyle.showText)
        let delay = max(5.0, nextRefresh.timeIntervalSinceNow)
        wallpaperTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.refreshDesktopWallpaperNow(silent: true)
            }
        }
    }

    public func exportCsvInteractive() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "meeqat-timetable.csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try CalendarExporter.writeCsvFile(
                to: url,
                settings: settings,
                prayerNameResolver: { self.prayerName($0) },
                locale: locale,
                title: "\(t("timetable_title")) · \(locationLabel(settings.location))",
                dayLabel: t("day"),
                hijriLabel: t("hijri_calendar")
            )
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            showToast("CSV export failed")
        }
    }

    public func exportPdfInteractive() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "meeqat-timetable.pdf"
        panel.allowedContentTypes = [.pdf]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try CalendarExporter.writePdfFile(
                to: url,
                settings: settings,
                prayerNameResolver: { self.prayerName($0) },
                locale: locale,
                dayLabel: t("day"),
                hijriLabel: t("hijri_day")
            )
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            showToast("PDF export failed")
        }
    }

    // MARK: - Apple Calendar (EventKit) Sync

    public func syncToAppleCalendar(prayers: Set<PrayerType>, monthsAhead: Int, alertMinutes: Int?) {
        Task { [weak self] in
            guard let self else { return }
            let eventStore = EKEventStore()
            let granted: Bool
            if #available(macOS 14.0, *) {
                granted = (try? await eventStore.requestFullAccessToEvents()) ?? false
            } else {
                granted = await withCheckedContinuation { cont in
                    eventStore.requestAccess(to: .event) { ok, _ in cont.resume(returning: ok) }
                }
            }
            guard granted else {
                self.showToast(self.t("sync_error"))
                return
            }

            let cal: EKCalendar
            if let existing = eventStore.calendars(for: .event).first(where: { $0.title == CalendarExporter.dedicatedCalendarName }) {
                cal = existing
            } else {
                let created = EKCalendar(for: .event, eventStore: eventStore)
                created.title = CalendarExporter.dedicatedCalendarName
                created.cgColor = CGColor(red: 212/255, green: 175/255, blue: 106/255, alpha: 1)
                created.source = eventStore.defaultCalendarForNewEvents?.source
                    ?? eventStore.sources.first(where: { $0.sourceType == .local || $0.sourceType == .calDAV })
                    ?? eventStore.sources.first
                do {
                    try eventStore.saveCalendar(created, commit: true)
                    cal = created
                } catch {
                    self.showToast(self.t("sync_error"))
                    return
                }
            }

            let tz = self.settings.location.timeZone
            let startDate = CalendarDate.today(in: tz)
            let endDate = startDate.addingMonths(monthsAhead)
            let predicate = eventStore.predicateForEvents(
                withStart: startDate.startOfDay(in: tz).addingTimeInterval(-86_400),
                end: endDate.startOfDay(in: tz).addingTimeInterval(86_400 * 2),
                calendars: [cal]
            )
            for existingEvent in eventStore.events(matching: predicate) {
                try? eventStore.remove(existingEvent, span: .thisEvent, commit: false)
            }

            var cursor = startDate
            var createdCount = 0
            while cursor <= endDate {
                let times = PrayerCalculationEngine.calculateDay(date: cursor, settings: self.settings)
                for prayer in PrayerType.dailyPrayers where prayers.contains(prayer) {
                    let start = times.time(for: prayer)
                    let event = EKEvent(eventStore: eventStore)
                    event.calendar = cal
                    event.title = self.prayerName(prayer)
                    event.notes = self.t("prayer_notification")
                    event.location = self.locationLabel(self.settings.location)
                    event.startDate = start
                    event.endDate = start.addingTimeInterval(25 * 60)
                    event.timeZone = tz
                    if let alertMinutes {
                        event.addAlarm(EKAlarm(relativeOffset: -Double(alertMinutes * 60)))
                    }
                    try? eventStore.save(event, span: .thisEvent, commit: false)
                    createdCount += 1
                }
                cursor = cursor.addingDays(1)
            }
            do {
                try eventStore.commit()
                self.hasSyncedCalendar = true
                self.showToast(self.tf("sync_count", createdCount))
            } catch {
                self.showToast(self.t("sync_error"))
            }
        }
    }

    public func removeAppleCalendar() {
        Task { [weak self] in
            guard let self else { return }
            let eventStore = EKEventStore()
            let granted = (try? await eventStore.requestFullAccessToEvents()) ?? false
            guard granted else {
                self.showToast(self.t("remove_error"))
                return
            }
            if let existing = eventStore.calendars(for: .event).first(where: { $0.title == CalendarExporter.dedicatedCalendarName }) {
                do {
                    try eventStore.removeCalendar(existing, commit: true)
                    self.hasSyncedCalendar = false
                    self.showToast(self.t("calendar_removed"))
                } catch {
                    self.showToast(self.t("remove_error"))
                }
            }
        }
    }

    // MARK: - Settings Share & Import

    public var hasLocalCustomAudio: Bool {
        guard let path = settings.customAudioFilePath, !path.isEmpty else { return false }
        return FileManager.default.fileExists(atPath: path)
    }

    public var hasLocalAlarmPhoto: Bool {
        guard let path = settings.alarmPhotoPath, !path.isEmpty else { return false }
        return FileManager.default.fileExists(atPath: path)
    }

    public var hasLocalWallpaperPhoto: Bool {
        guard let path = wallpaperStyle.customPhotoPath, !path.isEmpty else { return false }
        return FileManager.default.fileExists(atPath: path)
    }

    public func generateShareCode(categories: Set<ShareCategory>) -> String? {
        try? SettingsShareCodec.encode(
            settings: settings,
            alarmRules: alarmRules,
            alarmDefaults: alarmDefaults,
            wallpaperStyle: wallpaperStyle,
            categories: categories,
            includeMacOSExtras: true
        )
    }

    public func decodeShareCode(_ raw: String) -> Result<ShareableSettingsBundle, ShareCodeError> {
        do {
            return .success(try SettingsShareCodec.decode(raw))
        } catch let err as ShareCodeError {
            return .failure(err)
        } catch {
            return .failure(.corrupted)
        }
    }

    @discardableResult
    public func importShareBundle(
        _ bundle: ShareableSettingsBundle,
        selectedCategories: Set<ShareCategory>
    ) -> ShareApplyResult {
        let result = SettingsShareCodec.apply(
            bundle,
            selectedCategories: selectedCategories,
            toSettings: settings,
            currentAlarmRules: alarmRules,
            currentAlarmDefaults: alarmDefaults,
            currentWallpaperStyle: wallpaperStyle,
            hasLocalCustomAudio: hasLocalCustomAudio,
            hasLocalAlarmPhoto: hasLocalAlarmPhoto,
            hasLocalWallpaperPhoto: hasLocalWallpaperPhoto
        )
        let replaceAlarms = result.appliedCategories.contains(.alarms)
        let replaceWallpaper = result.appliedCategories.contains(.wallpaper)
        dataStore.applyImportedShareState(
            settings: result.settings,
            alarmRules: result.alarmRules,
            alarmDefaults: result.alarmDefaults,
            wallpaperStyle: result.wallpaperStyle,
            replaceAlarms: replaceAlarms,
            replaceWallpaper: replaceWallpaper
        )
        if replaceAlarms {
            profileHistory.removeAll()
            canUndoProfile = false
            if result.settings.travelerMode {
                dataStore.ensureTravelerTargets()
            }
        }
        settings = dataStore.settings
        alarmRules = dataStore.alarmRules
        alarmDefaults = dataStore.alarmDefaults
        wallpaperStyle = dataStore.wallpaperStyle

        if let launch = result.importedLaunchAtLogin {
            setLaunchAtLogin(launch)
        }
        if let widgetChoice = result.importedFloatingWidgetStyle {
            setFloatingWidget(widgetChoice)
        }

        rescheduleAll()
        if replaceWallpaper && settings.liveDesktopWallpaperEnabled {
            refreshDesktopWallpaperNow()
        } else if !settings.liveDesktopWallpaperEnabled {
            wallpaperTimer?.invalidate()
        }

        let count = result.appliedCategories.count
        if count == 1 {
            showToast(t("import_applied_one"))
        } else if count > 1 {
            showToast(tf("import_applied_count", count))
        }
        return result
    }

    // MARK: - GitHub Updates

    public func saveGithubToken(_ raw: String) {
        if raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            tokenStore.clearToken()
            hasSavedToken = false
            showToast(t("token_deleted"))
        } else {
            tokenStore.saveToken(raw)
            hasSavedToken = tokenStore.hasToken()
            showToast(t("token_saved"))
        }
    }

    public func checkForUpdatesNow() {
        updaterState = .checking
        Task { [weak self] in
            guard let self else { return }
            let outcome = await GitHubReleaseClient.checkLatestRelease(
                repo: GitHubReleaseClient.defaultRepo,
                currentVersion: GitHubReleaseClient.appVersion,
                token: self.tokenStore.readToken()
            )
            switch outcome {
            case .updateAvailable(let rel):
                self.updaterState = .available(rel)
                self.updateSettings { $0.availableUpdateTag = rel.tagName }
            case .upToDate(_, let latest):
                self.updaterState = .upToDate(latestTag: latest)
                self.updateSettings { $0.availableUpdateTag = nil }
            case .error:
                self.updaterState = .error(self.t("update_error"))
            }
        }
    }

    public func downloadUpdate(_ release: GitHubReleaseInfo) {
        guard let asset = release.macAsset else {
            updaterState = .error(t("download_error"))
            return
        }
        updaterState = .downloading(release: release, downloaded: 0, total: asset.sizeBytes)
        Task { [weak self] in
            guard let self else { return }
            let updatesDir = self.dataStore.baseDirectory.appendingPathComponent("updates", isDirectory: true)
            let safeName = asset.name.replacingOccurrences(of: "/", with: "_")
            let outURL = updatesDir.appendingPathComponent(safeName)
            let token = self.tokenStore.readToken()
            let (url, accept) = GitHubReleaseClient.resolveAssetDownloadTarget(asset: asset, token: token)
            do {
                try await GitHubReleaseClient.downloadToFile(
                    initialUrl: url, accept: accept, token: token, outURL: outURL, expectedBytes: asset.sizeBytes
                ) { dl, total in
                    Task { @MainActor in
                        self.updaterState = .downloading(release: release, downloaded: dl, total: total)
                    }
                }
                var verified = false
                if let shaAsset = release.sha256Asset {
                    let (shaURL, shaAccept) = GitHubReleaseClient.resolveAssetDownloadTarget(asset: shaAsset, token: token)
                    let shaData = try await GitHubReleaseClient.fetchData(initialUrl: shaURL, accept: shaAccept, token: token)
                    if let shaStr = String(data: shaData, encoding: .utf8),
                       let expected = GitHubReleaseClient.parseSha256Text(shaStr) {
                        let actual = try GitHubReleaseClient.computeSha256(fileURL: outURL)
                        guard actual == expected else { throw GitHubSecurityError.checksumMismatch }
                        verified = true
                    }
                }
                self.updaterState = .readyToInstall(release: release, fileURL: outURL, sha256Verified: verified)
            } catch {
                try? FileManager.default.removeItem(at: outURL)
                self.updaterState = .error(self.t("download_error"))
            }
        }
    }

    // MARK: - Launch at Login & Notifications & Permissions

    public func setLaunchAtLogin(_ enabled: Bool) {
        updateSettings { $0.launchAtLogin = enabled }
        if #available(macOS 13.0, *) {
            do {
                if enabled { try SMAppService.mainApp.register() }
                else { try SMAppService.mainApp.unregister() }
            } catch {
                // Only active when running from a bundled .app
            }
        }
        refreshReliability()
    }

    public func setFloatingWidget(_ style: DesktopWidgetStyle?) {
        updateSettings { $0.floatingWidgetStyle = style }
        onUpdateFloatingWidget?(style)
    }

    public func requestNotificationPermission() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] _, _ in
            Task { @MainActor in
                self?.refreshReliability()
            }
        }
    }

    public func refreshReliability() {
        let locStatus = CLLocationManager().authorizationStatus
        let calStatus = EKEventStore.authorizationStatus(for: .event)
        var launchOK = settings.launchAtLogin
        if #available(macOS 13.0, *) {
            launchOK = SMAppService.mainApp.status == .enabled
        }
        reliability.locationAuthorized = (locStatus == .authorizedAlways || locStatus == .authorized)
        reliability.calendarAuthorized = (calStatus == .fullAccess)
        reliability.launchAtLoginEnabled = launchOK

        if Bundle.main.bundleIdentifier != nil {
            UNUserNotificationCenter.current().getNotificationSettings { [weak self] notifSettings in
                Task { @MainActor in
                    self?.reliability.notificationsGranted = (notifSettings.authorizationStatus == .authorized || notifSettings.authorizationStatus == .provisional)
                }
            }
        }
        if reliability.calendarAuthorized {
            let store = EKEventStore()
            hasSyncedCalendar = store.calendars(for: .event).contains { $0.title == CalendarExporter.dedicatedCalendarName }
        }
    }

    private func setupNotificationCenterIfBundled() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = self
    }

    private func postSystemNotification(id: String, title: String, body: String, playSound: Bool = true) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = playSound ? .default : nil
        let req = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }

    // MARK: - Before Prayer Ends Helpers & Native UNUserNotificationCenter Scheduling

    public func beforePrayerEndsTargetLabel(_ target: BeforePrayerEndsTarget) -> String {
        if let incoming = target.incomingPrayer {
            let incomingName = prayerName(incoming)
            if let ending = target.endingPrayer {
                return tf("bpe_prayer_ends_row", incomingName, prayerName(ending))
            }
            return incomingName
        }
        return tf("bpe_prayer_ends_row", t("bpe_midnight_label"), prayerName(.isha))
    }

    public func beforePrayerEndsSummary(_ config: BeforePrayerEndsConfig) -> String {
        guard config.enabled, config.enabledTargetsMask != 0 else {
            return t("bpe_footer_off")
        }
        let offsets = config.previewOffsets
        if offsets.count <= 1 {
            return tf("bpe_footer_single", offsets.first ?? config.leadMinutes)
        }
        let list = offsets.map(String.init).joined(separator: ", ")
        return tf("bpe_footer_repeating", offsets.count, list)
    }

    public func beforePrayerEndsNotificationContent(for event: BeforePrayerEndsEvent) -> (title: String, body: String) {
        let timeStr = FormattingHelpers.formatTime(event.targetTime, timeZone: settings.location.timeZone, locale: locale)
        let locName = locationLabel(settings.location)
        let title: String
        let targetName: String
        if let ending = event.target.endingPrayer {
            title = tf("bpe_notif_ends_title", prayerName(ending), event.minutesRemaining)
            targetName = event.target.incomingPrayer.map { prayerName($0) } ?? t("bpe_midnight_label")
        } else {
            let incoming = event.target.incomingPrayer ?? .fajr
            targetName = prayerName(incoming)
            title = tf("bpe_notif_incoming_title", targetName, event.minutesRemaining)
        }
        let body: String
        if let winStart = event.windowStart,
           let progress = AlertProgressFormatter.formatWindow(
               windowStartMillis: Int64((winStart.timeIntervalSince1970 * 1000.0).rounded()),
               windowEndMillis: Int64((event.targetTime.timeIntervalSince1970 * 1000.0).rounded()),
               nowMillis: Int64((event.fireAt.timeIntervalSince1970 * 1000.0).rounded()),
               display: settings.alertProgressDisplay,
               language: languageCode
           ) {
            body = "\(progress) · \(locName) [\(timeStr)]"
        } else {
            body = tf("bpe_notif_body", event.minutesRemaining, targetName, locName, timeStr)
        }
        return (title, body)
    }

    private func syncBeforePrayerEndsNotifications(now: Date) {
        let config = settings.beforePrayerEnds
        let events = BeforePrayerEndsScheduler.upcomingEvents(
            config: config,
            settings: settings,
            now: now,
            horizonDays: 3,
            maxEvents: 48
        )
        let playSound = config.playSound && !settings.isSilentMode

        if Bundle.main.bundleIdentifier != nil {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = settings.location.timeZone
            let prepared: [(id: String, title: String, body: String, comps: DateComponents)] = events.map { event in
                let (title, body) = beforePrayerEndsNotificationContent(for: event)
                let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second, .timeZone], from: event.fireAt)
                return (event.identifier, title, body, comps)
            }
            let center = UNUserNotificationCenter.current()
            center.getPendingNotificationRequests { requests in
                let oldIds = requests.map(\.identifier).filter { $0.hasPrefix("meeqat_bpe_") }
                if !oldIds.isEmpty {
                    center.removePendingNotificationRequests(withIdentifiers: oldIds)
                }
                for item in prepared {
                    let content = UNMutableNotificationContent()
                    content.title = item.title
                    content.body = item.body
                    content.sound = playSound ? .default : nil
                    let trigger = UNCalendarNotificationTrigger(dateMatching: item.comps, repeats: false)
                    let req = UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
                    center.add(req)
                }
            }
        } else {
            // Unbundled CLI/dev run fallback: schedule in-process timers for next 24h.
            for event in events {
                let delay = event.fireAt.timeIntervalSince(now)
                guard delay > 0 && delay <= 86_400 else { continue }
                let (title, body) = beforePrayerEndsNotificationContent(for: event)
                let timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
                    Task { @MainActor in
                        self?.postSystemNotification(id: event.identifier, title: title, body: body, playSound: playSound)
                    }
                }
                scheduledTimers.append(timer)
            }
        }
    }

    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    // MARK: - CoreLocation Single Fix

    private func requestSingleLocationFix() async -> CLLocation? {
        let manager = locationManager ?? CLLocationManager()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        self.locationManager = manager

        return await withCheckedContinuation { continuation in
            self.locationContinuation = continuation
            manager.requestWhenInUseAuthorization()
            manager.requestLocation()
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                if let pending = self?.locationContinuation {
                    self?.locationContinuation = nil
                    pending.resume(returning: manager.location)
                }
            }
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            if let cont = self.locationContinuation {
                self.locationContinuation = nil
                cont.resume(returning: locations.last)
            }
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            if let cont = self.locationContinuation {
                self.locationContinuation = nil
                cont.resume(returning: manager.location)
            }
        }
    }
}
