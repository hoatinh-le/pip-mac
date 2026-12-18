//
//  SpeechRecognitionChoices.swift
//  PipCore
//
//  Speech-to-text choices (M2.4): Whisper on this Mac (default, free,
//  offline, via WhisperKit) or Apple's Speech framework.
//

public enum SpeechRecognitionEngine: String, CaseIterable, Identifiable, Sendable {
    case onThisMac
    case apple

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .onThisMac: return "On this Mac (Whisper)"
        case .apple: return "Apple"
        }
    }
}

public enum WhisperModelChoice: String, CaseIterable, Identifiable, Sendable {
    case base
    case small

    public var id: String { rawValue }

    /// The WhisperKit variant name (multilingual models, so non-English works too).
    public var whisperKitVariant: String { rawValue }

    public var displayName: String {
        switch self {
        case .base: return "base · fast"
        case .small: return "small · more accurate"
        }
    }

    /// Measured download size on disk.
    public var approximateSizeText: String {
        switch self {
        case .base: return "≈145 MB"
        case .small: return "≈490 MB"
        }
    }
}

public enum TranscriptCleanup {
    /// Whisper marks silence and noise as "[BLANK_AUDIO]", "(music)", "[ Silence ]"…
    /// None of that is something the user said.
    public static func spokenText(_ rawTranscript: String) -> String {
        var text = rawTranscript
        for (open, close) in [("[", "]"), ("(", ")"), ("<|", "|>")] {
            while let start = text.range(of: open), let end = text.range(of: close, range: start.upperBound..<text.endIndex) {
                text.removeSubrange(start.lowerBound..<end.upperBound)
            }
        }
        return text
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }
}
