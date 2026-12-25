import Foundation

public enum CompassMath {
    /// Unwraps `targetAngleDeg` relative to `currentUnwrappedDeg` along the shortest angular arc in [-180, 180].
    public static func shortestUnwrappedTarget(currentUnwrappedDeg: Double, targetAngleDeg: Double) -> Double {
        var delta = ((targetAngleDeg - currentUnwrappedDeg).truncatingRemainder(dividingBy: 360.0) + 540.0)
            .truncatingRemainder(dividingBy: 360.0) - 180.0
        if delta < -180.0 { delta += 360.0 }
        return currentUnwrappedDeg + delta
    }

    public static func signedDelta(from heading: Double, to target: Double) -> Double {
        var d = ((target - heading).truncatingRemainder(dividingBy: 360.0) + 540.0)
            .truncatingRemainder(dividingBy: 360.0) - 180.0
        if d < -180.0 { d += 360.0 }
        return d
    }

    public static func cardinalLabel(for degrees: Double, language: String? = nil) -> String {
        let dirs = MeeqatLocalizer.shared.array("compass_points", language: language)
        let fallback = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        let list = dirs.count == 8 ? dirs : fallback
        let normalized = (degrees.truncatingRemainder(dividingBy: 360.0) + 360.0).truncatingRemainder(dividingBy: 360.0)
        let idx = Int((normalized + 22.5) / 45.0) % 8
        return list[idx]
    }
}

public struct PrayerRowHighlight: Hashable, Sendable {
    public let isActive: Bool
    public let isPast: Bool

    public init(isActive: Bool, isPast: Bool) {
        self.isActive = isActive
        self.isPast = isPast
    }
}

public enum TodayHighlightLogic {
    public static func computeRowState(
        prayer: PrayerType,
        selectedDayOffset: Int,
        activeCurrentPrayer: PrayerType,
        isPostMidnightBeforeFajr: Bool
    ) -> PrayerRowHighlight {
        if selectedDayOffset != 0 {
            return PrayerRowHighlight(isActive: false, isPast: false)
        }
        if isPostMidnightBeforeFajr {
            if prayer == .qiyam && activeCurrentPrayer == .qiyam {
                return PrayerRowHighlight(isActive: true, isPast: false)
            }
            return PrayerRowHighlight(isActive: false, isPast: false)
        }
        return PrayerRowHighlight(
            isActive: prayer == activeCurrentPrayer,
            isPast: prayer.index < activeCurrentPrayer.index
        )
    }
}

public enum FormattingHelpers {
    public static func clipTime(_ ms: Int64) -> String {
        let tenths = (ms + 50) / 100
        let mins = tenths / 600
        let secs = (tenths / 10) % 60
        let frac = tenths % 10
        return String(format: "%lld:%02lld.%lld", mins, secs, frac)
    }

    public static func formatApproxDuration(_ ms: Int64) -> String {
        let roundedSec = max(Int64(1), (ms + 500) / 1_000)
        return String(format: "%lld:%02lld", roundedSec / 60, roundedSec % 60)
    }

    public static func formatDurationSeconds(_ seconds: Int, language: String? = nil) -> String {
        if seconds < 60 {
            return MeeqatLocalizer.shared.format("clip_seconds", language: language, seconds)
        } else if seconds % 60 == 0 {
            return MeeqatLocalizer.shared.format("minute_count", language: language, seconds / 60)
        } else {
            return String(format: "%d:%02d", seconds / 60, seconds % 60)
        }
    }

    public static func formatCountdown(_ remainingSeconds: Int) -> String {
        let safe = max(0, remainingSeconds)
        let h = safe / 3600
        let m = (safe % 3600) / 60
        let s = safe % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }

    public static func formatTime(_ date: Date, timeZone: TimeZone, locale: Locale = .current, force24h: Bool = false) -> String {
        let fmt = DateFormatter()
        fmt.timeZone = timeZone
        fmt.locale = locale
        if force24h {
            fmt.dateFormat = "HH:mm"
        } else {
            fmt.dateStyle = .none
            fmt.timeStyle = .short
        }
        return fmt.string(from: date)
    }
}
