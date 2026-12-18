//
//  SpeechOutput.swift
//  Pip
//
//  Coordinates speech output for CompanionManager and the Settings > Voice
//  preview button: speaks with the engine selected in VoiceSettings (Kokoro
//  once it is downloaded) and falls back to the system voice when that
//  engine is unavailable or throws, so replies and error lines are always
//  audible.
//

import Foundation
import PipCore

@MainActor
final class SpeechOutput {
    static let shared = SpeechOutput()

    private let systemEngine = SystemSpeechEngine()
    private let kokoroEngine = KokoroSpeechEngine()
    private let kokoroInstaller = KokoroModelInstaller.shared
    /// The engine that spoke last, so isPlaying/stop follow what is audible.
    private var activeEngine: SpeechEngine?
    private var speakTask: Task<Void, Never>?
    /// True from speakText until the engine has started (Kokoro may first
    /// load its model), so callers waiting on isPlaying don't stop early.
    private var isStartingToSpeak = false

    var isPlaying: Bool { isStartingToSpeak || (activeEngine?.isPlaying ?? false) }

    func speakText(_ text: String) {
        speakTask?.cancel()
        isStartingToSpeak = true
        speakTask = Task {
            await speak(text)
            if !Task.isCancelled { isStartingToSpeak = false }
        }
    }

    func stopPlayback() {
        speakTask?.cancel()
        speakTask = nil
        isStartingToSpeak = false
        systemEngine.stop()
        kokoroEngine.stop()
        activeEngine = nil
    }

    private func speak(_ text: String) async {
        let settings = VoiceSettings.shared
        let engineKind = SpeechEngineDefaults.effectiveEngine(
            selected: settings.selectedEngine, kokoroInstalled: kokoroInstaller.isInstalled)
        let engine = engine(for: engineKind)
        // Only one engine may be audible at a time.
        if engine !== systemEngine { systemEngine.stop() }
        if engine !== kokoroEngine { kokoroEngine.stop() }

        engine.selectedVoiceIdentifier = settings.voiceIdentifier(for: engineKind)
        engine.speechRate = settings.speechRate
        activeEngine = engine

        do {
            try await engine.speak(text)
            LatencyRecorder.shared.markFirstAudio()
        } catch {
            guard engine !== systemEngine, !Task.isCancelled else { return }
            kokoroEngine.stop()
            systemEngine.selectedVoiceIdentifier = settings.voiceIdentifier(for: .system)
            systemEngine.speechRate = settings.speechRate
            activeEngine = systemEngine
            try? await systemEngine.speak(text)
            LatencyRecorder.shared.markFirstAudio()
        }
    }

    private func engine(for kind: SpeechEngineKind) -> SpeechEngine {
        switch kind {
        case .kokoro: return kokoroEngine
        case .system, .elevenLabs: return systemEngine
        }
    }
}
