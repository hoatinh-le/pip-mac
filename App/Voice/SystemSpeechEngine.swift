//
//  SystemSpeechEngine.swift
//  Pip
//
//  The `.system` SpeechEngine: speaks with AVSpeechSynthesizer, using the
//  voice and speed chosen in Settings > Voice, or (when no voice is chosen)
//  the best installed English voice. Works offline, needs no key, and is
//  also used for error lines and as SpeechOutput's fallback when another
//  engine is unavailable or fails.
//

import AVFoundation
import PipCore

@MainActor
final class SystemSpeechEngine: NSObject, SpeechEngine {
    private let synthesizer = AVSpeechSynthesizer()
    private var startContinuation: CheckedContinuation<Void, Error>?
    /// Start callbacks for queued utterances, fired by didStart.
    private var utteranceStartCallbacks: [ObjectIdentifier: @MainActor () -> Void] = [:]

    var selectedVoiceIdentifier: String?
    var speechRate: Double = 1.0

    var isPlaying: Bool { synthesizer.isSpeaking }

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Starts speaking immediately, interrupting anything still playing.
    /// Returns once AVSpeechSynthesizer reports the utterance has started.
    func speak(_ text: String) async throws {
        // A previous call's continuation may still be waiting on `didStart`
        // if this call interrupts it before it began; resolve it so it
        // doesn't hang forever.
        startContinuation?.resume(throwing: CancellationError())
        startContinuation = nil

        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = resolvedVoice()
        utterance.rate = Float(SpeechRateMapping.utteranceRate(forSpeed: speechRate))

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            startContinuation = continuation
            synthesizer.speak(utterance)
        }
    }

    /// AVSpeechSynthesizer queues utterances itself, back to back.
    func enqueue(_ text: String, onStart: @escaping @MainActor () -> Void) async throws {
        let utterance = AVSpeechUtterance(string: text)
        utteranceStartCallbacks[ObjectIdentifier(utterance)] = onStart
        utterance.voice = resolvedVoice()
        utterance.rate = Float(SpeechRateMapping.utteranceRate(forSpeed: speechRate))
        synthesizer.speak(utterance)
    }

    func stop() {
        utteranceStartCallbacks.removeAll()
        synthesizer.stopSpeaking(at: .immediate)
    }

    private func resolvedVoice() -> AVSpeechSynthesisVoice? {
        if let selectedVoiceIdentifier, let voice = AVSpeechSynthesisVoice(identifier: selectedVoiceIdentifier) {
            return voice
        }
        return Self.bestInstalledEnglishVoice()
    }

    /// Installed English voices, for the Settings > Voice picker.
    static func installedEnglishVoices() -> [InstalledVoiceInfo] {
        installedEnglishSpeechVoices().map { voice in
            InstalledVoiceInfo(
                identifier: voice.identifier,
                name: voice.name,
                language: voice.language,
                quality: VoiceQuality(voice.quality)
            )
        }
    }

    private static func installedEnglishSpeechVoices() -> [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices().filter { voice in
            voice.language.hasPrefix("en")
                && !voice.voiceTraits.contains(.isNoveltyVoice)
                && !voice.voiceTraits.contains(.isPersonalVoice)
        }
    }

    /// Replies are in English, so pick the best installed English voice:
    /// Premium, then Enhanced, then the default one, preferring the Mac's own
    /// English variant (e.g. en-GB). Novelty voices are skipped. Better voices
    /// can be downloaded in System Settings › Accessibility › Spoken Content.
    private static func bestInstalledEnglishVoice() -> AVSpeechSynthesisVoice? {
        let currentLanguageCode = AVSpeechSynthesisVoice.currentLanguageCode()
        let preferredEnglishVariant = currentLanguageCode.hasPrefix("en") ? currentLanguageCode : "en-US"

        func score(_ voice: AVSpeechSynthesisVoice) -> Int {
            VoiceQuality(voice.quality).rawValue * 2 + (voice.language == preferredEnglishVariant ? 1 : 0)
        }

        let englishVoices = installedEnglishSpeechVoices()
        let bestVoice = englishVoices.max { score($0) < score($1) }
        return bestVoice ?? AVSpeechSynthesisVoice(language: preferredEnglishVariant)
    }
}

extension SystemSpeechEngine: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        let utteranceID = ObjectIdentifier(utterance)
        Task { @MainActor in
            utteranceStartCallbacks.removeValue(forKey: utteranceID)?()
            startContinuation?.resume()
            startContinuation = nil
        }
    }
}

private extension VoiceQuality {
    init(_ quality: AVSpeechSynthesisVoiceQuality) {
        switch quality {
        case .premium: self = .premium
        case .enhanced: self = .enhanced
        default: self = .standard
        }
    }
}
