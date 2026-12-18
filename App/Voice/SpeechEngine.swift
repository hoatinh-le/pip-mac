//
//  SpeechEngine.swift
//  Pip
//
//  A pluggable speech-output backend. `.system` (AVSpeechSynthesizer) ships
//  now; `.kokoro` (on-device, via FluidAudio) is declared in
//  PipCore.SpeechEngineKind but not implemented until part 2.
//

@MainActor
protocol SpeechEngine: AnyObject {
    /// True while audio is currently playing.
    var isPlaying: Bool { get }

    /// The voice to speak with (an AVSpeechSynthesisVoice identifier for the
    /// system engine), or nil to use the engine's own default.
    var selectedVoiceIdentifier: String? { get set }

    /// Playback speed multiplier: 0.5x-2.0x, 1.0x is normal.
    var speechRate: Double { get set }

    /// Starts speaking `text`, interrupting anything already playing on this
    /// engine. Returns once playback has started, not once it has finished.
    func speak(_ text: String) async throws

    /// Queues `text` after whatever is playing or queued, without
    /// interrupting it (M2.5: an answer is spoken sentence by sentence while
    /// it streams in). Returns once its audio is ready to play.
    /// onStart runs on the main actor when this text actually starts playing
    /// (M3.3: the buddy points as the sentence is said).
    func enqueue(_ text: String, onStart: @escaping @MainActor () -> Void) async throws

    /// Stops any current playback immediately.
    func stop()
}
