//
//  SpeechOutput.swift
//  Pip
//
//  Coordinates speech output for CompanionManager and the Settings > Voice
//  preview button: picks the engine selected in VoiceSettings, and falls
//  back to the system engine if that engine is unavailable or throws, so
//  error lines from CompanionManager.presentError are always audible.
//

import Foundation
import PipCore

@MainActor
final class SpeechOutput {
    static let shared = SpeechOutput()

    private let systemEngine = SystemSpeechEngine()
    // TODO(part 2): add a KokoroSpeechEngine here and return it from
    // `engine(for:)` once FluidAudio is wired up and SpeechEngineKind.kokoro
    // reports itself available.

    var isPlaying: Bool { systemEngine.isPlaying }

    func speakText(_ text: String) {
        Task { await speak(text) }
    }

    func stopPlayback() {
        systemEngine.stop()
    }

    private func speak(_ text: String) async {
        let settings = VoiceSettings.shared
        let engine = engine(for: settings.selectedEngine)
        engine.selectedVoiceIdentifier = settings.voiceIdentifier(for: settings.selectedEngine)
        engine.speechRate = settings.speechRate

        do {
            try await engine.speak(text)
        } catch {
            guard engine !== systemEngine else { return }
            systemEngine.selectedVoiceIdentifier = settings.voiceIdentifier(for: .system)
            systemEngine.speechRate = settings.speechRate
            try? await systemEngine.speak(text)
        }
    }

    private func engine(for kind: SpeechEngineKind) -> SpeechEngine {
        switch kind {
        case .system: return systemEngine
        case .kokoro: return systemEngine // TODO(part 2): swap in Kokoro once installed.
        }
    }
}
