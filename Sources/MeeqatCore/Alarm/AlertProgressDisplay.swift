import Foundation

/// Controls how live prayer-window progress is shown in alarms and repeating notifications.
public enum AlertProgressDisplay: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case percentElapsed = "percent_elapsed"
    case timeRemaining = "time_remaining"
    case both = "both"

    public var id: String { rawValue }
    public var storageKey: String { rawValue }

    public var labelKey: String {
        switch self {
        case .percentElapsed: return "alert_progress_percent"
        case .timeRemaining: return "alert_progress_remaining_option"
        case .both: return "alert_progress_both_option"
        }
    }

    public var exampleKey: String {
        switch self {
        case .percentElapsed: return "alert_progress_percent_example"
        case .timeRemaining: return "alert_progress_remaining_example"
        case .both: return "alert_progress_both_example"
        }
    }

    public static func fromStorageKey(_ key: String?) -> AlertProgressDisplay {
        guard let key, let match = AlertProgressDisplay(rawValue: key) else { return .both }
        return match
    }
}

/// Live progress snapshot computed dynamically from the prayer window at a specific instant.
public struct PrayerWindowProgress: Hashable, Sendable {
    public let percentElapsed: Int
    public let remainingMinutes: Int

    public init(percentElapsed: Int, remainingMinutes: Int) {
        self.percentElapsed = min(max(0, percentElapsed), 100)
        self.remainingMinutes = max(0, remainingMinutes)
    }

    public static func compute(
        windowStartMillis: Int64,
        windowEndMillis: Int64,
        nowMillis: Int64
    ) -> PrayerWindowProgress? {
        guard windowStartMillis > 0,
              windowEndMillis > windowStartMillis,
              windowEndMillis < Int64.max,
              nowMillis >= windowStartMillis
        else {
            return nil
        }
        let total = windowEndMillis - windowStartMillis
        let elapsed = min(max(Int64(0), nowMillis - windowStartMillis), total)
        let remainingMs = max(Int64(0), windowEndMillis - nowMillis)
        let pct = min(max(0, Int(((Double(elapsed) / Double(total)) * 100.0).rounded())), 100)
        let remMins = remainingMs == 0 ? 0 : Int((remainingMs + 59_999) / 60_000)
        return PrayerWindowProgress(percentElapsed: pct, remainingMinutes: remMins)
    }
}

/// Formats `PrayerWindowProgress` cleanly in the user's selected language and `AlertProgressDisplay` style.
public enum AlertProgressFormatter {
    public static func formatDuration(minutes: Int, language: String? = nil) -> String {
        let clamped = max(0, minutes)
        let locale = MeeqatLocalizer.shared.locale(for: language)
        let formatter = DateComponentsFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.calendar?.locale = locale
        formatter.unitsStyle = .full
        formatter.allowedUnits = [.hour, .minute]
        var comps = DateComponents()
        if clamped >= 60 { comps.hour = clamped / 60 }
        if clamped % 60 != 0 || clamped == 0 { comps.minute = clamped % 60 }
        return formatter.string(from: comps) ?? "\(clamped) min"
    }

    public static func format(
        _ progress: PrayerWindowProgress,
        display: AlertProgressDisplay,
        language: String? = nil
    ) -> String {
        let percentText = MeeqatLocalizer.shared.format("elapsed", language: language, progress.percentElapsed)
        let duration = formatDuration(minutes: progress.remainingMinutes, language: language)
        let remainingText = MeeqatLocalizer.shared.format("alert_progress_remaining", language: language, duration)
        switch display {
        case .percentElapsed:
            return percentText
        case .timeRemaining:
            return remainingText
        case .both:
            return MeeqatLocalizer.shared.format("alert_progress_both", language: language, percentText, remainingText)
        }
    }

    public static func formatWindow(
        windowStartMillis: Int64,
        windowEndMillis: Int64,
        nowMillis: Int64,
        display: AlertProgressDisplay,
        language: String? = nil
    ) -> String? {
        guard let progress = PrayerWindowProgress.compute(
            windowStartMillis: windowStartMillis,
            windowEndMillis: windowEndMillis,
            nowMillis: nowMillis
        ) else {
            return nil
        }
        return format(progress, display: display, language: language)
    }
}
