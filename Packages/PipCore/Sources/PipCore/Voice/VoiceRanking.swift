//
//  VoiceRanking.swift
//  PipCore
//
//  Sorting and display names for installed system voices, independent of
//  AVFoundation so it can be tested on Linux too. App/ maps
//  AVSpeechSynthesisVoice to InstalledVoiceInfo and calls into here.
//

public enum VoiceQuality: Int, Comparable, Sendable {
    case standard = 0
    case enhanced = 1
    case premium = 2

    public static func < (lhs: VoiceQuality, rhs: VoiceQuality) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public struct InstalledVoiceInfo: Equatable, Sendable {
    public let identifier: String
    public let name: String
    public let language: String
    public let quality: VoiceQuality

    public init(identifier: String, name: String, language: String, quality: VoiceQuality) {
        self.identifier = identifier
        self.name = name
        self.language = language
        self.quality = quality
    }
}

public enum VoiceRanking {
    /// Premium first, then Enhanced, then standard quality; alphabetical by
    /// name within each tier.
    public static func sortedForPicker(_ voices: [InstalledVoiceInfo]) -> [InstalledVoiceInfo] {
        voices.sorted { lhs, rhs in
            if lhs.quality != rhs.quality { return lhs.quality > rhs.quality }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    /// e.g. "Ava (Premium) · en-US", "Samantha · en-US" for standard quality.
    public static func displayName(for voice: InstalledVoiceInfo) -> String {
        switch voice.quality {
        case .premium: return "\(voice.name) (Premium) · \(voice.language)"
        case .enhanced: return "\(voice.name) (Enhanced) · \(voice.language)"
        case .standard: return "\(voice.name) · \(voice.language)"
        }
    }
}
