//
//  SpeechEngineKind.swift
//  PipCore
//
//  The speech engines Pip can speak with. `.kokoro` is declared now so the
//  Settings > Voice picker can show it, but it isn't wired up until part 2
//  (on-device TTS via FluidAudio) — it reports itself unavailable until then.
//

public enum SpeechEngineKind: String, CaseIterable, Identifiable, Hashable, Sendable {
    case system
    case kokoro

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return "System voice (macOS)"
        case .kokoro: return "Kokoro (on-device, natural)"
        }
    }

    public var isAvailable: Bool {
        self == .system
    }

    /// Shown next to the engine in the picker when `isAvailable` is false.
    public var unavailableReason: String? {
        isAvailable ? nil : "Not installed — coming next"
    }
}
