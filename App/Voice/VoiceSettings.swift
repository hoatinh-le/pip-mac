//
//  VoiceSettings.swift
//  Pip
//
//  The user's voice output choices: which SpeechEngine, which voice per
//  engine, and the playback speed. Persisted in UserDefaults (not secret).
//

import Combine
import Foundation
import PipCore

@MainActor
final class VoiceSettings: ObservableObject {
    static let shared = VoiceSettings()

    static let speechRateRange: ClosedRange<Double> = 0.5...2.0
    static let defaultSpeechRate: Double = 1.0

    private static let selectedEngineDefaultsKey = "voiceSettings.selectedEngine"
    private static let explicitEngineChoiceDefaultsKey = "voiceSettings.userChoseEngine"
    private static let speechRateDefaultsKey = "voiceSettings.speechRate"
    private static let voiceIdentifiersDefaultsKey = "voiceSettings.voiceIdentifiersByEngine"

    @Published var selectedEngine: SpeechEngineKind {
        didSet { userDefaults.set(selectedEngine.rawValue, forKey: Self.selectedEngineDefaultsKey) }
    }
    @Published var speechRate: Double {
        didSet { userDefaults.set(speechRate, forKey: Self.speechRateDefaultsKey) }
    }
    @Published private var voiceIdentifiersByEngine: [String: String] {
        didSet { userDefaults.set(voiceIdentifiersByEngine, forKey: Self.voiceIdentifiersDefaultsKey) }
    }
    /// True once the user picked an engine in Settings › Voice. Until then
    /// Pip may switch the default itself (to Kokoro, once it is installed).
    private(set) var userChoseEngine: Bool {
        didSet { userDefaults.set(userChoseEngine, forKey: Self.explicitEngineChoiceDefaultsKey) }
    }

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.selectedEngine = userDefaults.string(forKey: Self.selectedEngineDefaultsKey)
            .flatMap(SpeechEngineKind.init(rawValue:)) ?? .system
        if let storedRate = userDefaults.object(forKey: Self.speechRateDefaultsKey) as? Double {
            self.speechRate = min(max(storedRate, Self.speechRateRange.lowerBound), Self.speechRateRange.upperBound)
        } else {
            self.speechRate = Self.defaultSpeechRate
        }
        self.voiceIdentifiersByEngine = userDefaults.dictionary(forKey: Self.voiceIdentifiersDefaultsKey) as? [String: String] ?? [:]
        self.userChoseEngine = userDefaults.bool(forKey: Self.explicitEngineChoiceDefaultsKey)
    }

    /// The user picked an engine in Settings (coming-soon engines are ignored).
    func chooseEngine(_ engine: SpeechEngineKind) {
        guard !engine.isComingSoon else { return }
        selectedEngine = engine
        userChoseEngine = true
    }

    /// Called after the Kokoro download finishes: Kokoro becomes the default
    /// unless the user already picked an engine.
    func applyKokoroInstalledDefault() {
        selectedEngine = SpeechEngineDefaults.engineAfterKokoroInstall(current: selectedEngine, userChoseExplicitly: userChoseEngine)
    }

    /// Called after Kokoro is removed, so Pip never stays on a missing engine.
    func kokoroWasRemoved() {
        if selectedEngine == .kokoro { selectedEngine = .system }
    }

    func voiceIdentifier(for engine: SpeechEngineKind) -> String? {
        voiceIdentifiersByEngine[engine.rawValue]
    }

    func setVoiceIdentifier(_ identifier: String?, for engine: SpeechEngineKind) {
        voiceIdentifiersByEngine[engine.rawValue] = identifier
    }
}
