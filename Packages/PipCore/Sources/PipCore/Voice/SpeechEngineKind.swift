//
//  SpeechEngineKind.swift
//  PipCore
//
//  The speech engines Pip can speak with. Whether an engine can be used is
//  decided at runtime (Kokoro needs its model download), so availability is
//  a function of that state instead of a fixed property.
//

public enum SpeechEngineKind: String, CaseIterable, Identifiable, Hashable, Sendable {
    case kokoro
    case system
    case elevenLabs

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .kokoro: return "Kokoro (on this Mac, natural)"
        case .system: return "System voice (macOS)"
        case .elevenLabs: return "ElevenLabs (cloud, your key)"
        }
    }

    /// Engines that are shown but cannot be picked yet.
    public var isComingSoon: Bool { self == .elevenLabs }

    public func availability(kokoroInstalled: Bool) -> SpeechEngineAvailability {
        switch self {
        case .system: return .available
        case .kokoro: return kokoroInstalled ? .available : .needsDownload
        case .elevenLabs: return .comingSoon
        }
    }
}

public enum SpeechEngineAvailability: Equatable, Sendable {
    case available
    case needsDownload
    case comingSoon

    public var canSpeak: Bool { self == .available }

    /// Shown under the engine name in Settings › Voice.
    public var caption: String? {
        switch self {
        case .available: return nil
        case .needsDownload: return "Download it below first"
        case .comingSoon: return "Coming soon"
        }
    }
}

public enum SpeechEngineDefaults {
    /// Kokoro becomes the default once installed, unless the user picked an
    /// engine themselves (then their choice stays).
    public static func engineAfterKokoroInstall(current: SpeechEngineKind, userChoseExplicitly: Bool) -> SpeechEngineKind {
        userChoseExplicitly ? current : .kokoro
    }

    /// What actually speaks: the selected engine when it can, else the system voice.
    public static func effectiveEngine(selected: SpeechEngineKind, kokoroInstalled: Bool) -> SpeechEngineKind {
        selected.availability(kokoroInstalled: kokoroInstalled).canSpeak ? selected : .system
    }
}
