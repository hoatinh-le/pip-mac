//
//  WhisperKitTranscriptionProvider.swift
//  Pip
//
//  Speech-to-text on this Mac with Whisper (WhisperKit, Core ML) (M2.4).
//  Push-to-talk audio is buffered as 16 kHz mono and transcribed in one go
//  when the key is released: ~0.1 s for a sentence with the base model on
//  Apple silicon. Nothing leaves the Mac, and no Speech permission is needed.
//

import AVFoundation
import Foundation
import PipCore
import WhisperKit

final class WhisperKitTranscriptionProvider: BuddyTranscriptionProvider {
    let displayName = "Whisper (on this Mac)"
    let requiresSpeechRecognitionPermission = false
    let isConfigured = true
    let unavailableExplanation: String? = nil

    /// 16-bit PCM (what the mic converter produces) to Whisper's [-1, 1] floats.
    nonisolated static func floatSamples(fromPCM16 data: Data) -> [Float] {
        data.withUnsafeBytes { rawBuffer in
            rawBuffer.bindMemory(to: Int16.self).map { Float($0) / 32768 }
        }
    }

    func startStreamingSession(
        keyterms: [String],
        onTranscriptUpdate: @escaping (String) -> Void,
        onFinalTranscriptReady: @escaping (String) -> Void,
        onError: @escaping (Error) -> Void
    ) async throws -> any BuddyStreamingTranscriptionSession {
        // Start loading the model now (usually already loaded at launch).
        let settings = SpeechRecognitionSettings.shared
        let loadTask = Task { @MainActor in try await settings.loadedKitLoadingIfNeeded() }
        return WhisperKitTranscriptionSession(
            loadKit: { try await loadTask.value },
            onTranscriptUpdate: onTranscriptUpdate,
            onFinalTranscriptReady: onFinalTranscriptReady,
            onError: onError
        )
    }
}

private final class WhisperKitTranscriptionSession: BuddyStreamingTranscriptionSession, @unchecked Sendable {
    /// Loading a cold model can take ~10 s; transcribing takes well under 1 s.
    let finalTranscriptFallbackDelaySeconds: TimeInterval = 15

    private static let whisperSampleRate = 16_000.0

    private let loadKit: @Sendable () async throws -> WhisperKit
    private let onTranscriptUpdate: (String) -> Void
    private let onFinalTranscriptReady: (String) -> Void
    private let onError: (Error) -> Void

    private let stateQueue = DispatchQueue(label: "io.github.hoatinh-le.pip.whisper")
    private let converter = BuddyPCM16AudioConverter(targetSampleRate: whisperSampleRate)
    private var pcm16Audio = Data()
    private var hasRequestedFinalTranscript = false
    private var isCancelled = false
    private var transcriptionTask: Task<Void, Never>?

    init(
        loadKit: @escaping @Sendable () async throws -> WhisperKit,
        onTranscriptUpdate: @escaping (String) -> Void,
        onFinalTranscriptReady: @escaping (String) -> Void,
        onError: @escaping (Error) -> Void
    ) {
        self.loadKit = loadKit
        self.onTranscriptUpdate = onTranscriptUpdate
        self.onFinalTranscriptReady = onFinalTranscriptReady
        self.onError = onError
    }

    func appendAudioBuffer(_ audioBuffer: AVAudioPCMBuffer) {
        guard let chunk = converter.convertToPCM16Data(from: audioBuffer), !chunk.isEmpty else { return }
        stateQueue.async {
            guard !self.hasRequestedFinalTranscript, !self.isCancelled else { return }
            self.pcm16Audio.append(chunk)
        }
    }

    func requestFinalTranscript() {
        stateQueue.async {
            guard !self.hasRequestedFinalTranscript, !self.isCancelled else { return }
            self.hasRequestedFinalTranscript = true
            let audio = self.pcm16Audio
            self.transcriptionTask = Task { [weak self] in await self?.transcribe(audio) }
        }
    }

    func cancel() {
        stateQueue.async {
            self.isCancelled = true
            self.pcm16Audio.removeAll(keepingCapacity: false)
        }
        transcriptionTask?.cancel()
    }

    private func transcribe(_ pcm16Audio: Data) async {
        let samples = WhisperKitTranscriptionProvider.floatSamples(fromPCM16: pcm16Audio)
        // Less than ~0.2 s of audio: nothing was said.
        guard samples.count > Int(Self.whisperSampleRate * 0.2) else {
            onFinalTranscriptReady("")
            return
        }
        do {
            let kit = try await loadKit()
            let results = try await kit.transcribe(audioArray: samples)
            guard !Task.isCancelled, !stateQueue.sync(execute: { isCancelled }) else { return }
            let transcript = TranscriptCleanup.spokenText(results.map(\.text).joined(separator: " "))
            if !transcript.isEmpty { onTranscriptUpdate(transcript) }
            onFinalTranscriptReady(transcript)
        } catch {
            guard !stateQueue.sync(execute: { isCancelled }) else { return }
            print("❌ Whisper transcription failed: \(error.localizedDescription)")
            onError(error)
        }
    }
}
