//
//  KokoroSpeechEngine.swift
//  Pip
//
//  The `.kokoro` SpeechEngine: Kokoro-82M running on this Mac (Core ML, via
//  FluidAudio). The reply is split by SpeechChunker (first sentence alone),
//  and each rendered piece is scheduled on an AVAudioPlayerNode as soon as it
//  is ready, so the first words play while the rest is still being rendered.
//

import AVFoundation
import FluidAudio
import PipCore

@MainActor
final class KokoroSpeechEngine: SpeechEngine {
    enum KokoroSpeechError: Error {
        case nothingToSay
        case audioFormatUnavailable
    }

    /// Kokoro renders 24 kHz mono float samples.
    private static let sampleRate: Double = 24_000

    var selectedVoiceIdentifier: String?
    var speechRate: Double = 1.0

    private let installer: KokoroModelInstaller
    private let audioEngine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let audioFormat: AVAudioFormat?
    private var isAudioGraphConnected = false

    private var synthesisTask: Task<Void, Never>?
    private var isSynthesizing = false
    private var scheduledBufferCount = 0
    private var finishedBufferCount = 0
    /// Bumped by every speak/stop, so completion callbacks from an older
    /// reply never count against the current one.
    private var playbackGeneration = 0

    /// Sentences being rendered by enqueue (M2.5).
    private var enqueuedSynthesisCount = 0
    /// (buffers that must finish first, callback) for queued sentences (M3.3).
    private var pendingStartCallbacks: [(afterBuffers: Int, onStart: @MainActor () -> Void)] = []

    var isPlaying: Bool { isSynthesizing || enqueuedSynthesisCount > 0 || finishedBufferCount < scheduledBufferCount }

    /// `isMuted` is for tests: everything runs, nothing is audible.
    init(installer: KokoroModelInstaller = .shared, isMuted: Bool = false) {
        self.installer = installer
        self.audioFormat = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 1)
        if isMuted { audioEngine.mainMixerNode.outputVolume = 0 }
    }

    /// Starts speaking and returns once the first chunk is playing.
    func speak(_ text: String) async throws {
        stop()
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { throw KokoroSpeechError.nothingToSay }
        guard let audioFormat else { throw KokoroSpeechError.audioFormatUnavailable }

        let manager = try await installer.loadedManagerLoadingIfNeeded()
        try startAudioEngineIfNeeded(format: audioFormat)

        playbackGeneration += 1
        let generation = playbackGeneration
        let voice = KokoroVoiceCatalog.resolvedVoice(selectedVoiceIdentifier)
        let speed = Float(speechRate)

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let startSignal = StartSignal(continuation: continuation)
            isSynthesizing = true
            synthesisTask = Task { [weak self] in
                do {
                    // First sentence alone, so the first words play fast; each
                    // later piece renders (~0.2 s) while the previous one plays.
                    pieces: for piece in SpeechChunker.chunks(of: trimmedText) {
                        for try await chunk in manager.synthesizeStreaming(text: piece, voice: voice, speed: speed) {
                            guard let self, generation == self.playbackGeneration, !Task.isCancelled else { break pieces }
                            self.schedule(samples: chunk.samples, format: audioFormat, generation: generation)
                            startSignal.started()
                        }
                    }
                    startSignal.failed(Task.isCancelled ? CancellationError() : KokoroSpeechError.nothingToSay)
                } catch {
                    startSignal.failed(error)
                }
                if let self, generation == self.playbackGeneration { self.isSynthesizing = false }
            }
        }
    }

    /// Renders `text` and schedules it after the audio already queued; the
    /// player node plays scheduled buffers back to back. Callers enqueue one
    /// sentence at a time, so the next one renders while this one plays.
    func enqueue(_ text: String, onStart: @escaping @MainActor () -> Void) async throws {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }
        guard let audioFormat else { throw KokoroSpeechError.audioFormatUnavailable }

        let generation = playbackGeneration
        enqueuedSynthesisCount += 1
        defer { if generation == playbackGeneration { enqueuedSynthesisCount -= 1 } }

        let manager = try await installer.loadedManagerLoadingIfNeeded()
        try startAudioEngineIfNeeded(format: audioFormat)
        let voice = KokoroVoiceCatalog.resolvedVoice(selectedVoiceIdentifier)
        let speed = Float(speechRate)
        var scheduledAnything = false
        for piece in SpeechChunker.chunks(of: trimmedText) {
            for try await chunk in manager.synthesizeStreaming(text: piece, voice: voice, speed: speed) {
                guard generation == playbackGeneration, !Task.isCancelled else { throw CancellationError() }
                if !scheduledAnything {
                    // This sentence starts when every buffer before it has played.
                    let buffersBefore = scheduledBufferCount
                    if finishedBufferCount >= buffersBefore {
                        onStart()
                    } else {
                        pendingStartCallbacks.append((buffersBefore, onStart))
                    }
                }
                schedule(samples: chunk.samples, format: audioFormat, generation: generation)
                scheduledAnything = true
            }
        }
        if !scheduledAnything { throw KokoroSpeechError.nothingToSay }
    }

    func stop() {
        playbackGeneration += 1
        enqueuedSynthesisCount = 0
        pendingStartCallbacks.removeAll()
        synthesisTask?.cancel()
        synthesisTask = nil
        isSynthesizing = false
        if isAudioGraphConnected { playerNode.stop() }
        scheduledBufferCount = 0
        finishedBufferCount = 0
    }

    // MARK: - Audio

    private func startAudioEngineIfNeeded(format: AVAudioFormat) throws {
        if !isAudioGraphConnected {
            audioEngine.attach(playerNode)
            audioEngine.connect(playerNode, to: audioEngine.mainMixerNode, format: format)
            isAudioGraphConnected = true
        }
        if !audioEngine.isRunning {
            audioEngine.prepare()
            try audioEngine.start()
        }
    }

    private func schedule(samples: [Float], format: AVAudioFormat, generation: Int) {
        guard !samples.isEmpty,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { source in
            channel.update(from: source.baseAddress!, count: samples.count)
        }
        scheduledBufferCount += 1
        playerNode.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor in
                guard let self, generation == self.playbackGeneration else { return }
                self.finishedBufferCount += 1
                let finished = self.finishedBufferCount
                let due = self.pendingStartCallbacks.filter { $0.afterBuffers <= finished }
                self.pendingStartCallbacks.removeAll { $0.afterBuffers <= finished }
                due.forEach { $0.onStart() }
            }
        }
        if !playerNode.isPlaying { playerNode.play() }
    }
}

/// Resolves `speak`'s wait exactly once: when the first chunk is scheduled,
/// or with the error if synthesis ends before any audio.
@MainActor
private final class StartSignal {
    private var continuation: CheckedContinuation<Void, Error>?

    init(continuation: CheckedContinuation<Void, Error>) {
        self.continuation = continuation
    }

    func started() {
        continuation?.resume()
        continuation = nil
    }

    func failed(_ error: Error) {
        continuation?.resume(throwing: error)
        continuation = nil
    }
}
