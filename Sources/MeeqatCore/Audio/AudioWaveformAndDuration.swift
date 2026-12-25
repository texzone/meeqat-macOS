import AppKit
import AVFoundation
import Foundation

public struct WaveformData: Sendable {
    public let durationMs: Int64
    public let peaks: [Float]

    public init(durationMs: Int64, peaks: [Float]) {
        self.durationMs = durationMs
        self.peaks = peaks
    }
}

public enum AudioDuration {
    public static func readMs(sound: MeeqatSound, customPath: String?) -> Int64? {
        if sound.isBuiltIn {
            if let url = MeeqatResources.waveformURL(for: sound),
               let data = try? Data(contentsOf: url),
               data.count >= 4 {
                let raw = data.prefix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
                let ms = Int64(Int32(bitPattern: raw))
                if ms > 0 { return ms }
            }
            if let audioURL = MeeqatResources.audioURL(for: sound) {
                return readFileDurationMs(url: audioURL)
            }
            return nil
        }
        switch sound {
        case .customImported:
            guard let customPath, !customPath.isEmpty else { return nil }
            let url = URL(fileURLWithPath: customPath)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            return readFileDurationMs(url: url)
        case .systemDefault:
            return nil
        default:
            return nil
        }
    }

    public static func readFileDurationMs(url: URL) -> Int64? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let sampleRate = file.fileFormat.sampleRate
        guard sampleRate > 0 else { return nil }
        let ms = Int64((Double(file.length) / sampleRate * 1000.0).rounded())
        return ms > 0 ? ms : nil
    }
}

public enum AudioWaveform {
    /// Reads precomputed `.wave` binary for built-in sounds, or computes RMS energy bins locally via AVAudioFile.
    public static func read(sound: MeeqatSound, customPath: String?) throws -> WaveformData {
        if sound.isBuiltIn, let waveURL = MeeqatResources.waveformURL(for: sound),
           let data = try? Data(contentsOf: waveURL), data.count > 4 {
            let raw = data.prefix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
            let durationMs = Int64(Int32(bitPattern: raw))
            if durationMs > 0 {
                let bytes = data.dropFirst(4)
                let peaks = bytes.map { Float($0) / 255.0 }
                if !peaks.isEmpty {
                    return WaveformData(durationMs: durationMs, peaks: peaks)
                }
            }
        }

        let audioURL: URL?
        if sound == .customImported, let customPath, !customPath.isEmpty {
            audioURL = URL(fileURLWithPath: customPath)
        } else if sound.isBuiltIn {
            audioURL = MeeqatResources.audioURL(for: sound)
        } else {
            audioURL = nil
        }

        guard let url = audioURL, FileManager.default.fileExists(atPath: url.path) else {
            throw NSError(domain: "MeeqatAudio", code: 1, userInfo: [NSLocalizedDescriptionKey: "Audio file not found"])
        }
        return try decodeWaveform(from: url)
    }

    public static func decodeWaveform(from url: URL) throws -> WaveformData {
        let file = try AVAudioFile(forReading: url)
        let format = file.processingFormat
        let totalFrames = AVAudioFrameCount(max(0, file.length))
        guard totalFrames > 0, format.sampleRate > 0 else {
            throw NSError(domain: "MeeqatAudio", code: 2, userInfo: [NSLocalizedDescriptionKey: "Empty audio file"])
        }
        let durationMs = max(1, Int64((Double(totalFrames) / format.sampleRate * 1000.0).rounded()))
        let binCount = Int(min(max(256, durationMs / 15), 32_768))
        var energy = [Float](repeating: 0, count: binCount)
        var counts = [Int](repeating: 0, count: binCount)

        let chunkSize: AVAudioFrameCount = 8192
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunkSize) else {
            throw NSError(domain: "MeeqatAudio", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate PCM buffer"])
        }

        var processedFrames: Int64 = 0
        let totalFrames64 = Int64(totalFrames)
        let channelCount = Int(format.channelCount)

        while processedFrames < totalFrames64 {
            try file.read(into: buffer)
            let n = Int(buffer.frameLength)
            if n == 0 { break }
            if let floatData = buffer.floatChannelData {
                for frame in stride(from: 0, to: n, by: 16) {
                    let globalFrame = processedFrames + Int64(frame)
                    let bucket = min(binCount - 1, max(0, Int((globalFrame * Int64(binCount)) / totalFrames64)))
                    for ch in 0..<channelCount {
                        let sample = floatData[ch][frame]
                        energy[bucket] += sample * sample
                        counts[bucket] += 1
                    }
                }
            }
            processedFrames += Int64(n)
        }

        for i in 0..<binCount {
            energy[i] = sqrt(energy[i] / Float(max(1, counts[i])))
        }
        let sorted = energy.sorted()
        let high = max(0.001, sorted[min(binCount - 1, binCount * 98 / 100)])
        for i in 0..<binCount {
            energy[i] = min(max(0, energy[i] / high), 1)
        }
        return WaveformData(durationMs: durationMs, peaks: energy)
    }
}

public enum AuditionKind: Hashable, Sendable {
    case list
    case start
    case end
    case selection
}

/// Real AVAudioPlayer-based audio controller supporting exact clip boundaries, whole-cycle loops,
/// crescendo volume ramps, and waveform auditioning on macOS.
@MainActor
public final class MeeqatAudioPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published public private(set) var isPlaying: Bool = false
    @Published public private(set) var currentSound: MeeqatSound?
    @Published public private(set) var isAlarmMode: Bool = false
    @Published public private(set) var currentRange: ClipRange?
    @Published public private(set) var currentKind: AuditionKind = .list
    @Published public private(set) var positionMs: Int64 = 0
    @Published public private(set) var failed: Bool = false
    @Published public private(set) var activePlan: AlarmPlaybackPlan?

    private var player: AVAudioPlayer?
    private var monitorTimer: Timer?
    private var remainingCycles: Int = 1
    private var loopForever: Bool = false
    private var crescendoEnabled: Bool = false
    private var startedAt: Date?
    private var stopDeadline: Date?
    private var onPlaybackComplete: (() -> Void)?

    public static func resolvedAudioURL(sound: MeeqatSound, customPath: String?) -> URL? {
        switch sound {
        case .customImported:
            guard let customPath, !customPath.isEmpty else { return nil }
            let url = URL(fileURLWithPath: customPath)
            return FileManager.default.fileExists(atPath: url.path) ? url : nil
        case .systemDefault:
            // Prefer bundled soft system-like tone fallback if NSSound isn't file-backed
            let macAlert = URL(fileURLWithPath: "/System/Library/Sounds/Glass.aiff")
            if FileManager.default.fileExists(atPath: macAlert.path) { return macAlert }
            return MeeqatResources.audioURL(for: .softPulse)
        default:
            return MeeqatResources.audioURL(for: sound)
        }
    }

    public func playPreview(
        sound: MeeqatSound,
        customPath: String?,
        alarm: Bool = false,
        clip: ClipRange? = nil,
        kind: AuditionKind = .list,
        loop: Bool = false,
        offsetMs: Int64 = 0
    ) {
        stop()
        failed = false
        guard let url = Self.resolvedAudioURL(sound: sound, customPath: customPath) else {
            failed = true
            return
        }
        do {
            let avPlayer = try AVAudioPlayer(contentsOf: url)
            avPlayer.delegate = self
            avPlayer.prepareToPlay()
            let startSec = Double((clip?.startMs ?? 0) + max(0, offsetMs)) / 1000.0
            avPlayer.currentTime = min(max(0, startSec), max(0, avPlayer.duration - 0.05))
            avPlayer.volume = 1.0
            avPlayer.play()

            self.player = avPlayer
            self.currentSound = sound
            self.isAlarmMode = alarm
            self.currentRange = clip
            self.currentKind = kind
            self.loopForever = loop || (kind == .list)
            self.remainingCycles = self.loopForever ? Int.max : 1
            self.crescendoEnabled = false
            self.stopDeadline = nil
            self.startedAt = Date()
            self.positionMs = Int64((avPlayer.currentTime * 1000.0).rounded())
            self.isPlaying = true
            startMonitor()
        } catch {
            failed = true
        }
    }

    public func playNotification(
        sound: MeeqatSound,
        customPath: String?,
        duration: AudioPlaybackDuration,
        onComplete: (() -> Void)? = nil
    ) {
        stop()
        failed = false
        guard let url = Self.resolvedAudioURL(sound: sound, customPath: customPath) else {
            NSSound.beep()
            onComplete?()
            return
        }
        do {
            let avPlayer = try AVAudioPlayer(contentsOf: url)
            avPlayer.delegate = self
            avPlayer.prepareToPlay()
            let range = duration.previewRange
            let startSec = Double(range?.startMs ?? 0) / 1000.0
            avPlayer.currentTime = min(max(0, startSec), max(0, avPlayer.duration - 0.05))
            avPlayer.volume = 1.0
            avPlayer.play()

            self.player = avPlayer
            self.currentSound = sound
            self.isAlarmMode = false
            self.currentRange = range
            self.currentKind = .selection
            self.loopForever = false
            self.remainingCycles = 1
            self.crescendoEnabled = false
            self.stopDeadline = nil
            self.startedAt = Date()
            self.onPlaybackComplete = onComplete
            self.isPlaying = true
            startMonitor()
        } catch {
            NSSound.beep()
            onComplete?()
        }
    }

    /// Plays a deterministic AlarmPlaybackPlan with whole-cycle completion and optional 20-second crescendo.
    @discardableResult
    public func playAlarm(
        sound: MeeqatSound,
        customPath: String?,
        playback: AlarmPlaybackDuration,
        crescendo: Bool,
        onComplete: (() -> Void)? = nil
    ) -> AlarmPlaybackPlan {
        stop()
        failed = false
        let sourceMs = AudioDuration.readMs(sound: sound, customPath: customPath)
        let plan = AlarmPlaybackPlan.resolve(playback: playback, sourceDurationMs: sourceMs)
        self.activePlan = plan

        guard let url = Self.resolvedAudioURL(sound: sound, customPath: customPath) else {
            NSSound.beep()
            onComplete?()
            return plan
        }

        do {
            let avPlayer = try AVAudioPlayer(contentsOf: url)
            avPlayer.delegate = self
            avPlayer.prepareToPlay()
            let startSec = Double(plan.clipRange?.startMs ?? 0) / 1000.0
            avPlayer.currentTime = min(max(0, startSec), max(0, avPlayer.duration - 0.05))
            avPlayer.volume = crescendo ? 0.15 : 1.0
            avPlayer.play()

            self.player = avPlayer
            self.currentSound = sound
            self.isAlarmMode = true
            self.currentRange = plan.clipRange
            self.currentKind = .selection
            self.loopForever = (plan.repeatCount == nil)
            self.remainingCycles = plan.repeatCount ?? Int.max
            self.crescendoEnabled = crescendo
            self.startedAt = Date()
            self.stopDeadline = (plan.repeatCount == nil) ? Date().addingTimeInterval(Double(plan.expectedTotalMs) / 1000.0) : nil
            self.onPlaybackComplete = onComplete
            self.isPlaying = true
            startMonitor()
        } catch {
            failed = true
            NSSound.beep()
            onComplete?()
        }
        return plan
    }

    public func pause() {
        player?.pause()
        isPlaying = false
        monitorTimer?.invalidate()
        monitorTimer = nil
    }

    public func resume() {
        guard let player else { return }
        player.play()
        isPlaying = true
        startMonitor()
    }

    public func setLoop(_ loop: Bool) {
        self.loopForever = loop
        if loop { remainingCycles = Int.max }
    }

    public func stop() {
        monitorTimer?.invalidate()
        monitorTimer = nil
        player?.stop()
        player = nil
        isPlaying = false
        currentSound = nil
        currentRange = nil
        activePlan = nil
        stopDeadline = nil
        onPlaybackComplete = nil
    }

    private func startMonitor() {
        monitorTimer?.invalidate()
        monitorTimer = Timer.scheduledTimer(withTimeInterval: 0.033, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tickMonitor()
            }
        }
    }

    private func tickMonitor() {
        guard let player, isPlaying else { return }
        let now = Date()
        positionMs = Int64((player.currentTime * 1000.0).rounded())

        if crescendoEnabled, let startedAt {
            let elapsed = now.timeIntervalSince(startedAt)
            let progress = min(1.0, max(0.0, elapsed / 20.0))
            player.volume = Float(0.15 + 0.85 * progress)
        }

        if let deadline = stopDeadline, now >= deadline {
            finishPlayback()
            return
        }

        if let range = currentRange {
            let endSec = Double(range.endMs) / 1000.0
            if player.currentTime >= endSec - 0.02 {
                advanceCycle()
            }
        }
    }

    private func advanceCycle() {
        guard let player else { return }
        if !loopForever {
            remainingCycles -= 1
            if remainingCycles <= 0 {
                finishPlayback()
                return
            }
        }
        let startSec = Double(currentRange?.startMs ?? 0) / 1000.0
        player.currentTime = startSec
        player.play()
    }

    private func finishPlayback() {
        let cb = onPlaybackComplete
        stop()
        cb?()
    }

    nonisolated public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard self.player === player else { return }
            self.advanceCycle()
        }
    }
}
