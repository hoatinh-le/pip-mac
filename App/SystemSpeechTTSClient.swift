//
//  SystemSpeechTTSClient.swift
//  Pip
//
//  Speaks replies with the macOS system voice (AVSpeechSynthesizer). This is
//  Pip's voice in M1; cloud and local voices come in M2. Works offline, needs
//  no key, and is also used for error lines.
//

import AVFoundation

@MainActor
final class SystemSpeechTTSClient {
    private let synthesizer = AVSpeechSynthesizer()
    private lazy var preferredVoice: AVSpeechSynthesisVoice? = Self.bestInstalledEnglishVoice()

    var isPlaying: Bool { synthesizer.isSpeaking }

    /// Starts speaking immediately, interrupting anything still playing.
    func speakText(_ text: String) {
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = preferredVoice
        synthesizer.speak(utterance)
    }

    func stopPlayback() {
        synthesizer.stopSpeaking(at: .immediate)
    }

    /// Replies are in English, so pick the best installed English voice:
    /// Premium, then Enhanced, then the default one, preferring the Mac's own
    /// English variant (e.g. en-GB). Novelty voices are skipped. Better voices
    /// can be downloaded in System Settings › Accessibility › Spoken Content.
    private static func bestInstalledEnglishVoice() -> AVSpeechSynthesisVoice? {
        let currentLanguageCode = AVSpeechSynthesisVoice.currentLanguageCode()
        let preferredEnglishVariant = currentLanguageCode.hasPrefix("en") ? currentLanguageCode : "en-US"

        func qualityRank(_ voice: AVSpeechSynthesisVoice) -> Int {
            switch voice.quality {
            case .premium: return 3
            case .enhanced: return 2
            default: return 1
            }
        }

        func score(_ voice: AVSpeechSynthesisVoice) -> Int {
            qualityRank(voice) * 2 + (voice.language == preferredEnglishVariant ? 1 : 0)
        }

        let englishVoices = AVSpeechSynthesisVoice.speechVoices().filter { voice in
            voice.language.hasPrefix("en")
                && !voice.voiceTraits.contains(.isNoveltyVoice)
                && !voice.voiceTraits.contains(.isPersonalVoice)
        }
        let bestVoice = englishVoices.max { leftVoice, rightVoice in score(leftVoice) < score(rightVoice) }
        return bestVoice ?? AVSpeechSynthesisVoice(language: preferredEnglishVariant)
    }
}
