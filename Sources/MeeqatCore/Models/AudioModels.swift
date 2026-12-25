import Foundation

public enum ClipEdge: String, CaseIterable, Codable, Hashable, Sendable {
    case start = "START"
    case end = "END"
}

/// Half-open interval in the original recording, measured in milliseconds.
public struct ClipRange: Hashable, Codable, Sendable {
    public let startMs: Int64
    public let endMs: Int64

    public static let stepMs: Int64 = 100
    public static let minClipMs: Int64 = 100
    public static let auditionMs: Int64 = 3_000

    public init(startMs: Int64, endMs: Int64) {
        precondition(startMs >= 0 && endMs > startMs, "Invalid ClipRange(\(startMs), \(endMs))")
        self.startMs = startMs
        self.endMs = endMs
    }

    public var lengthMs: Int64 { endMs - startMs }

    public func audition(_ edge: ClipEdge) -> ClipRange {
        switch edge {
        case .start:
            return ClipRange(startMs: startMs, endMs: startMs + min(lengthMs, Self.auditionMs))
        case .end:
            return ClipRange(startMs: endMs - min(lengthMs, Self.auditionMs), endMs: endMs)
        }
    }

    public func zoomWindow(total: Int64) -> ClipRange {
        let context = max(Int64(300), lengthMs / 6)
        return ClipRange(
            startMs: max(0, startMs - context),
            endMs: min(total, endMs + context)
        )
    }

    public func adjust(_ edge: ClipEdge, requested: Int64, total: Int64) -> ClipRange {
        let gap = min(total, Self.minClipMs)
        let bounded = min(max(0, requested), total)
        let snapped: Int64
        if bounded == 0 || bounded == total {
            snapped = bounded
        } else {
            snapped = Int64((Double(bounded) / Double(Self.stepMs)).rounded()) * Self.stepMs
        }
        switch edge {
        case .start:
            let newStart = min(max(0, snapped), endMs - gap)
            return ClipRange(startMs: newStart, endMs: endMs)
        case .end:
            let newEnd = min(max(startMs + gap, snapped), total)
            return ClipRange(startMs: startMs, endMs: newEnd)
        }
    }
}

public enum AudioPlaybackDuration: Hashable, Codable, Sendable {
    case full
    case thirtySeconds
    case short10s
    case custom(sound: MeeqatSound, range: ClipRange)

    public static let presets: [AudioPlaybackDuration] = [.full, .short10s, .thirtySeconds]

    public var storageKey: String {
        switch self {
        case .full: return "full"
        case .thirtySeconds: return "30s"
        case .short10s: return "short"
        case .custom(let sound, let range):
            return "clip|\(sound.storageKey)|\(range.startMs)|\(range.endMs)"
        }
    }

    public var labelKey: String {
        switch self {
        case .full: return "duration_full"
        case .thirtySeconds: return "duration_30s"
        case .short10s: return "duration_short"
        case .custom: return "duration_custom"
        }
    }

    public var maxMillis: Int64? {
        switch self {
        case .full: return nil
        case .thirtySeconds: return 30_000
        case .short10s: return 10_000
        case .custom(_, let range): return range.lengthMs
        }
    }

    public func forSound(_ sound: MeeqatSound) -> AudioPlaybackDuration {
        if case .custom(let target, _) = self, target != sound {
            return .full
        }
        return self
    }

    public var previewRange: ClipRange? {
        switch self {
        case .custom(_, let range): return range
        case .full: return nil
        case .thirtySeconds: return ClipRange(startMs: 0, endMs: 30_000)
        case .short10s: return ClipRange(startMs: 0, endMs: 10_000)
        }
    }

    public static func fromStorageKey(_ key: String?) -> AudioPlaybackDuration {
        guard let key else { return .full }
        if key == "full" { return .full }
        if key == "30s" { return .thirtySeconds }
        if key == "short" { return .short10s }
        let fields = key.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard fields.count == 4, fields[0] == "clip",
              let sound = MeeqatSound.overrideFromKey(fields[1]),
              sound != .systemDefault,
              let start = Int64(fields[2]),
              let end = Int64(fields[3]),
              start >= 0, end > start, end <= Int64(Int32.max)
        else { return .full }
        return .custom(sound: sound, range: ClipRange(startMs: start, endMs: end))
    }
}

public enum AlarmPlaybackDuration: Hashable, Codable, Sendable {
    case timed(seconds: Int)
    case full
    case custom(sound: MeeqatSound, range: ClipRange, loopToSeconds: Int?)

    public static let defaultSeconds = 60
    public static let stepSeconds = 15
    public static let shortCustomAutoLoopMs: Int64 = 15_000
    public static let secondsRange = 15...600
    public static let presetSeconds = [30, 60, 120, 180, 300]
    public static let defaultDuration: AlarmPlaybackDuration = .timed(seconds: defaultSeconds)

    public var storageKey: String {
        switch self {
        case .timed(let seconds):
            return "timed|\(seconds)"
        case .full:
            return "full"
        case .custom(let sound, let range, let loopSec):
            if let loopSec {
                return "clip|\(sound.storageKey)|\(range.startMs)|\(range.endMs)|loop|\(loopSec)"
            }
            return "clip|\(sound.storageKey)|\(range.startMs)|\(range.endMs)"
        }
    }

    public func forSound(_ sound: MeeqatSound, fallback: AlarmPlaybackDuration = .defaultDuration) -> AlarmPlaybackDuration {
        switch self {
        case .custom(let target, _, _) where target != sound || sound == .systemDefault:
            return fallback
        case .full where sound == .systemDefault:
            return fallback
        default:
            return self
        }
    }

    public func previewRange(sourceDurationMs: Int64?) -> ClipRange? {
        switch self {
        case .custom(_, let range, _):
            return range
        case .timed(let seconds):
            let millis = Int64(seconds) * 1_000
            if let sourceDurationMs, sourceDurationMs > millis {
                return ClipRange(startMs: 0, endMs: millis)
            }
            return nil
        case .full:
            return nil
        }
    }

    public static func fromStorageKey(_ key: String?) -> AlarmPlaybackDuration {
        guard let key else { return .defaultDuration }
        if key == "full" { return .full }
        let fields = key.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        if fields.count == 2, fields[0] == "timed",
           let sec = Int(fields[1]), secondsRange.contains(sec) {
            return .timed(seconds: sec)
        }
        if (fields.count == 4 || fields.count == 6), fields[0] == "clip",
           let sound = MeeqatSound.overrideFromKey(fields[1]),
           sound != .systemDefault,
           let start = Int64(fields[2]),
           let end = Int64(fields[3]),
           start >= 0, end > start, end <= Int64(Int32.max) {
            if fields.count == 6 {
                guard fields[4] == "loop",
                      let loopSec = Int(fields[5]),
                      secondsRange.contains(loopSec)
                else { return .defaultDuration }
                return .custom(sound: sound, range: ClipRange(startMs: start, endMs: end), loopToSeconds: loopSec)
            }
            return .custom(sound: sound, range: ClipRange(startMs: start, endMs: end), loopToSeconds: nil)
        }
        return .defaultDuration
    }

    public static func overrideFromStorageKey(_ key: String?) -> AlarmPlaybackDuration? {
        guard let key, !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return fromStorageKey(key)
    }
}

public struct AlarmPlaybackPlan: Hashable, Sendable {
    public let clipRange: ClipRange?
    public let repeatCount: Int?
    public let expectedTotalMs: Int64

    public static let maxRepeatCycles = 6_000
    public static let unknownFullSafetyMs: Int64 = 10 * 60_000

    public init(clipRange: ClipRange?, repeatCount: Int?, expectedTotalMs: Int64) {
        self.clipRange = clipRange
        self.repeatCount = repeatCount
        self.expectedTotalMs = expectedTotalMs
    }

    public static func wholeCycles(targetMs: Int64, unitMs: Int64) -> Int {
        precondition(targetMs > 0 && unitMs > 0)
        let raw = ((targetMs - 1) / unitMs) + 1
        return Int(min(max(1, raw), Int64(maxRepeatCycles)))
    }

    public static func resolve(
        playback: AlarmPlaybackDuration,
        sourceDurationMs: Int64?,
        minRingSeconds: Int = AlarmPlaybackDuration.defaultSeconds
    ) -> AlarmPlaybackPlan {
        let validSource = sourceDurationMs.flatMap { $0 > 0 ? $0 : nil }
        let clampedMin = min(max(AlarmPlaybackDuration.secondsRange.lowerBound, minRingSeconds), AlarmPlaybackDuration.secondsRange.upperBound)
        let minRingMs = Int64(clampedMin) * 1_000

        switch playback {
        case .timed(let seconds):
            let clampedSec = min(max(AlarmPlaybackDuration.secondsRange.lowerBound, seconds), AlarmPlaybackDuration.secondsRange.upperBound)
            let targetMs = Int64(clampedSec) * 1_000
            guard let validSource else {
                return AlarmPlaybackPlan(clipRange: nil, repeatCount: nil, expectedTotalMs: targetMs)
            }
            if validSource < targetMs {
                let count = wholeCycles(targetMs: targetMs, unitMs: validSource)
                return AlarmPlaybackPlan(clipRange: nil, repeatCount: count, expectedTotalMs: Int64(count) * validSource)
            } else if validSource == targetMs {
                return AlarmPlaybackPlan(clipRange: nil, repeatCount: 1, expectedTotalMs: validSource)
            } else {
                return AlarmPlaybackPlan(clipRange: ClipRange(startMs: 0, endMs: targetMs), repeatCount: 1, expectedTotalMs: targetMs)
            }

        case .full:
            guard let validSource else {
                return AlarmPlaybackPlan(clipRange: nil, repeatCount: 1, expectedTotalMs: unknownFullSafetyMs)
            }
            if validSource < minRingMs {
                let count = wholeCycles(targetMs: minRingMs, unitMs: validSource)
                return AlarmPlaybackPlan(clipRange: nil, repeatCount: count, expectedTotalMs: Int64(count) * validSource)
            }
            return AlarmPlaybackPlan(clipRange: nil, repeatCount: 1, expectedTotalMs: validSource)

        case .custom(_, let range, let loopToSeconds):
            let boundedRange: ClipRange
            if let validSource {
                let maxStart = max(0, validSource - 1)
                let start = min(max(0, range.startMs), maxStart)
                let end = min(max(start + 1, range.endMs), validSource)
                boundedRange = ClipRange(startMs: start, endMs: end)
            } else {
                boundedRange = range
            }
            let clipMs = boundedRange.lengthMs
            if let loopToSeconds {
                let loopTargetMs = Int64(loopToSeconds) * 1_000
                if clipMs < loopTargetMs {
                    let count = wholeCycles(targetMs: loopTargetMs, unitMs: clipMs)
                    return AlarmPlaybackPlan(clipRange: boundedRange, repeatCount: count, expectedTotalMs: Int64(count) * clipMs)
                }
            }
            return AlarmPlaybackPlan(clipRange: boundedRange, repeatCount: 1, expectedTotalMs: clipMs)
        }
    }
}
