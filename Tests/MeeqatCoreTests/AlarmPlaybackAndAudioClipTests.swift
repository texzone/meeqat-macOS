import Foundation
@testable import MeeqatCore
import Testing

@Suite("Alarm Playback Duration & Audio Waveforms")
struct AlarmPlaybackAndAudioClipTests {
    @Test func shortClipsRepeatInCompleteCyclesWithoutMidwayCutoff() throws {
        #expect(AlarmPlaybackDuration.defaultDuration == .timed(seconds: 60))
        let sevenSec = AlarmPlaybackPlan.resolve(playback: .defaultDuration, sourceDurationMs: 7_000)
        #expect(sevenSec.clipRange == nil)
        #expect(sevenSec.repeatCount == 9)
        #expect(sevenSec.expectedTotalMs == 63_000)

        let shortLengths: [Int64] = [2_000, 3_500, 4_000, 4_500, 6_000, 7_000, 7_500, 8_000, 9_000, 10_000]
        for targetSec in [30, 60, 90, 120] {
            let targetMs = Int64(targetSec) * 1_000
            for len in shortLengths {
                let plan = AlarmPlaybackPlan.resolve(playback: .timed(seconds: targetSec), sourceDurationMs: len)
                #expect(plan.clipRange == nil)
                let count = try #require(plan.repeatCount)
                #expect(Int64(count) * len == plan.expectedTotalMs)
                #expect(plan.expectedTotalMs >= targetMs)
                #expect(Int64(count - 1) * len < targetMs)
            }
        }
    }

    @Test func longClipsSupportTimedCutoffFullPlaybackAndTrimmedClips() {
        let classicMs: Int64 = 154_100
        let aaqibMs: Int64 = 86_600

        let timedClassic = AlarmPlaybackPlan.resolve(playback: .timed(seconds: 60), sourceDurationMs: classicMs)
        #expect(timedClassic.clipRange == ClipRange(startMs: 0, endMs: 60_000))
        #expect(timedClassic.repeatCount == 1)
        #expect(timedClassic.expectedTotalMs == 60_000)

        let fullClassic = AlarmPlaybackPlan.resolve(playback: .full, sourceDurationMs: classicMs)
        #expect(fullClassic.clipRange == nil)
        #expect(fullClassic.repeatCount == 1)
        #expect(fullClassic.expectedTotalMs == classicMs)

        let fullAaqib = AlarmPlaybackPlan.resolve(playback: .full, sourceDurationMs: aaqibMs)
        #expect(fullAaqib.expectedTotalMs == aaqibMs)

        let fullShort = AlarmPlaybackPlan.resolve(playback: .full, sourceDurationMs: 7_000)
        #expect(fullShort.repeatCount == 9)
        #expect(fullShort.expectedTotalMs == 63_000)

        let trimmed = AlarmPlaybackDuration.custom(sound: .athanClassic, range: ClipRange(startMs: 5_000, endMs: 48_500), loopToSeconds: nil)
        let trimmedPlan = AlarmPlaybackPlan.resolve(playback: trimmed, sourceDurationMs: classicMs)
        #expect(trimmedPlan.clipRange == ClipRange(startMs: 5_000, endMs: 48_500))
        #expect(trimmedPlan.repeatCount == 1)
        #expect(trimmedPlan.expectedTotalMs == 43_500)

        let looped = AlarmPlaybackDuration.custom(sound: .customImported, range: ClipRange(startMs: 10_000, endMs: 17_000), loopToSeconds: 60)
        let loopedPlan = AlarmPlaybackPlan.resolve(playback: looped, sourceDurationMs: 120_000)
        #expect(loopedPlan.repeatCount == 9)
        #expect(loopedPlan.expectedTotalMs == 63_000)

        let clamped = AlarmPlaybackPlan.resolve(playback: trimmed, sourceDurationMs: 20_000)
        #expect(clamped.clipRange == ClipRange(startMs: 5_000, endMs: 20_000))
        #expect(clamped.expectedTotalMs == 15_000)

        let unknown = AlarmPlaybackPlan.resolve(playback: .timed(seconds: 90), sourceDurationMs: nil)
        #expect(unknown.clipRange == nil)
        #expect(unknown.repeatCount == nil)
        #expect(unknown.expectedTotalMs == 90_000)
    }

    @Test func storageKeysValidateSafelyAndSoundCompatibilityIsEnforced() {
        let cases: [AlarmPlaybackDuration] = [
            .timed(seconds: 15),
            .timed(seconds: 60),
            .timed(seconds: 600),
            .full,
            .custom(sound: .athanClassic, range: ClipRange(startMs: 0, endMs: 45_000), loopToSeconds: nil),
            .custom(sound: .customImported, range: ClipRange(startMs: 1_200, endMs: 8_200), loopToSeconds: 90),
        ]
        for item in cases {
            #expect(AlarmPlaybackDuration.fromStorageKey(item.storageKey) == item)
        }

        let invalid: [String?] = [
            nil, "", "bad", "timed|0", "timed|14", "timed|601", "timed|abc",
            "clip|athan_classic|-1|10", "clip|athan_classic|50|50", "clip|system_default|0|1000",
            "clip|athan_classic|0|5000|bad|60", "clip|athan_classic|0|5000|loop|5",
        ]
        for bad in invalid {
            #expect(AlarmPlaybackDuration.fromStorageKey(bad) == .defaultDuration)
        }
        #expect(AlarmPlaybackDuration.overrideFromStorageKey("") == nil)
        #expect(AlarmPlaybackDuration.overrideFromStorageKey(nil) == nil)

        let sysSettings = AppSettings(alarmSound: .systemDefault, alarmPlaybackDuration: .timed(seconds: 180))
        let ruleWithFull = PrayerAlarmRule(prayer: .fajr, sound: nil, playbackDuration: .full)
        #expect(sysSettings.alarmPlaybackFor(ruleWithFull) == .timed(seconds: 180))
    }

    @Test func clipRangeAuditionZoomAndAdjustBoundaries() {
        let range = ClipRange(startMs: 12_300, endMs: 21_400)
        #expect(range.audition(.start) == ClipRange(startMs: 12_300, endMs: 15_300))
        #expect(range.audition(.end) == ClipRange(startMs: 18_400, endMs: 21_400))

        let shortRange = ClipRange(startMs: 7_500, endMs: 9_600)
        for edge in ClipEdge.allCases {
            #expect(shortRange.audition(edge) == shortRange)
        }
        let adjusted = range.adjust(.end, requested: 20_938, total: 154_100)
        #expect(adjusted.endMs == 20_900)
        #expect(range.adjust(.start, requested: Int64.max / 2, total: 154_100).lengthMs == 100)
        #expect(range.adjust(.end, requested: -1, total: 154_100).lengthMs == 100)
        #expect(ClipRange(startMs: 0, endMs: 48).adjust(.start, requested: 800, total: 48) == ClipRange(startMs: 0, endMs: 48))
        #expect(shortRange.zoomWindow(total: 86_600) == ClipRange(startMs: 7_150, endMs: 9_950))
    }

    @Test func all8BundledAudioFilesAndWaveformsDecodeCleanly() throws {
        let expectedMs: [Int64] = [154_100, 86_600, 9_000, 8_000, 10_000, 7_000, 7_500, 3_500]
        let builtIns = MeeqatSound.builtInSounds
        #expect(builtIns.count == 8)

        let durations = try builtIns.map { sound -> Int64 in
            let wf = try AudioWaveform.read(sound: sound, customPath: nil)
            #expect(wf.peaks.count >= 256)
            #expect(Set(wf.peaks).count > 10)
            let audioURL = try #require(MeeqatResources.audioURL(for: sound))
            let fileDuration = try #require(AudioDuration.readFileDurationMs(url: audioURL))
            #expect(fileDuration > 1_000)
            return wf.durationMs
        }
        #expect(durations == expectedMs)

        let softPulseURL = try #require(MeeqatResources.audioURL(for: .softPulse))
        let decoded = try AudioWaveform.decodeWaveform(from: softPulseURL)
        #expect(abs(Double(decoded.durationMs) - 3500.0) < 150.0)
        #expect(decoded.peaks.count >= 256)
    }
}
