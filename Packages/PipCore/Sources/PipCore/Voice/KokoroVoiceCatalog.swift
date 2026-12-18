//
//  KokoroVoiceCatalog.swift
//  PipCore
//
//  The English Kokoro-82M voices Pip offers, and their picker labels.
//  Voice ids follow Kokoro's convention: first letter = accent
//  (a = American, b = British), second = f(emale) / m(ale).
//

public enum KokoroVoiceCatalog {
    public static let defaultVoice = "af_heart"

    /// American and British English voices published with Kokoro-82M.
    public static let englishVoices: [String] = [
        "af_heart", "af_alloy", "af_aoede", "af_bella", "af_jessica", "af_kore",
        "af_nicole", "af_nova", "af_river", "af_sarah", "af_sky",
        "am_adam", "am_echo", "am_eric", "am_fenrir", "am_liam", "am_michael", "am_onyx", "am_puck",
        "bf_alice", "bf_emma", "bf_isabella", "bf_lily",
        "bm_daniel", "bm_fable", "bm_george", "bm_lewis",
    ]

    /// "US female", "UK male"; nil for an id that does not follow the convention.
    public static func descriptor(for voiceID: String) -> String? {
        let letters = Array(voiceID.prefix(3))
        guard letters.count == 3, letters[2] == "_" else { return nil }
        let accent: String
        switch letters[0] {
        case "a": accent = "US"
        case "b": accent = "UK"
        default: return nil
        }
        switch letters[1] {
        case "f": return accent + " female"
        case "m": return accent + " male"
        default: return nil
        }
    }

    /// "Heart · US female".
    public static func displayName(for voiceID: String) -> String {
        let name = voiceID.split(separator: "_").dropFirst().joined(separator: " ")
        let title = name.isEmpty ? voiceID : name.prefix(1).uppercased() + name.dropFirst()
        guard let descriptor = descriptor(for: voiceID) else { return title }
        return title + " · " + descriptor
    }

    /// A stored voice id if it is still offered, else the default.
    public static func resolvedVoice(_ storedVoiceID: String?) -> String {
        guard let storedVoiceID, englishVoices.contains(storedVoiceID) else { return defaultVoice }
        return storedVoiceID
    }
}

/// Download progress that never moves backwards (FluidAudio restarts a file's
/// progress when it retries), shown as "41 %".
public struct MonotonicProgress: Equatable, Sendable {
    public private(set) var fraction: Double = 0

    public init() {}

    public mutating func update(_ newFraction: Double) {
        guard newFraction.isFinite else { return }
        fraction = max(fraction, min(max(newFraction, 0), 1))
    }

    public var percentText: String { "\(Int((fraction * 100).rounded(.down))) %" }
}
