//
//  Preset.swift
//  PipCore
//
//  Setup presets (M2.7, plan §2.5): beginners pick one card instead of
//  three drop-downs. A preset is a bundle of settings; when the user changes
//  any single one so it no longer matches, the setup shows as "Custom".
//

public enum Preset: String, CaseIterable, Identifiable, Sendable {
    /// Claude with the user's Anthropic key, speech recognition on this Mac.
    case oneKeyAnthropic
    /// A model in Ollama / LM Studio, speech recognition on this Mac. Free, offline.
    case fullyLocal

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .oneKeyAnthropic: return "One key – Anthropic"
        case .fullyLocal: return "Fully local"
        }
    }

    public var badge: String? {
        switch self {
        case .oneKeyAnthropic: return "Recommended"
        case .fullyLocal: return nil
        }
    }

    public var summary: String {
        switch self {
        case .oneKeyAnthropic:
            return "Claude answers with your key. Speech recognition and voice run on this Mac."
        case .fullyLocal:
            return "Everything on this Mac: Ollama or LM Studio, Whisper, Kokoro. Free and offline, but slower."
        }
    }

    /// The settings this preset stands for (the voice is the same for both).
    public var settings: PresetSettings {
        switch self {
        case .oneKeyAnthropic: return PresetSettings(answersWithLocalModel: false, speechRecognition: .onThisMac)
        case .fullyLocal: return PresetSettings(answersWithLocalModel: true, speechRecognition: .onThisMac)
        }
    }

    /// The preset these settings match, or nil for "Custom".
    public static func matching(_ settings: PresetSettings) -> Preset? {
        allCases.first { $0.settings == settings }
    }

    /// "≈1¢ per question" for a paid model, "free" for a local one.
    public static func costPerQuestionText(for capabilities: ModelCapabilities?) -> String {
        guard let capabilities, !capabilities.isFree else { return "free" }
        // A typical screenshot question: ~2,000 tokens in, ~100 out.
        let cents = capabilities.estimatedCents(inputTokens: 2_000, outputTokens: 100)
        return cents < 1.5 ? "≈1¢ per question" : "≈\(Int(cents.rounded()))¢ per question"
    }
}

public struct PresetSettings: Equatable, Sendable {
    public var answersWithLocalModel: Bool
    public var speechRecognition: SpeechRecognitionEngine

    public init(answersWithLocalModel: Bool, speechRecognition: SpeechRecognitionEngine) {
        self.answersWithLocalModel = answersWithLocalModel
        self.speechRecognition = speechRecognition
    }
}
