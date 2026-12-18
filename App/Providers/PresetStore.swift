//
//  PresetStore.swift
//  Pip
//
//  Applies a setup preset to the real settings, and tells which preset the
//  current settings match (nil = "Custom"). M2.7.
//

import Combine
import Foundation
import PipCore

@MainActor
final class PresetStore: ObservableObject {
    static let shared = PresetStore()

    @Published private(set) var currentPreset: Preset?

    private let localProviderSettings: LocalProviderSettings
    private let speechRecognitionSettings: SpeechRecognitionSettings
    /// Tests turn this off so applying a preset never downloads anything.
    private let fetchesWhatPresetsNeed: Bool
    private var cancellables: Set<AnyCancellable> = []

    init(
        localProviderSettings: LocalProviderSettings = .shared,
        speechRecognitionSettings: SpeechRecognitionSettings = .shared,
        fetchesWhatPresetsNeed: Bool = true
    ) {
        self.localProviderSettings = localProviderSettings
        self.speechRecognitionSettings = speechRecognitionSettings
        self.fetchesWhatPresetsNeed = fetchesWhatPresetsNeed
        refresh()
        // Re-check whenever one of the underlying settings changes.
        localProviderSettings.objectWillChange
            .merge(with: speechRecognitionSettings.objectWillChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)
    }

    var currentSettings: PresetSettings {
        PresetSettings(
            answersWithLocalModel: localProviderSettings.useLocalProvider,
            speechRecognition: speechRecognitionSettings.engine
        )
    }

    func refresh() {
        let matched = Preset.matching(currentSettings)
        if matched != currentPreset { currentPreset = matched }
    }

    func apply(_ preset: Preset) {
        let target = preset.settings
        localProviderSettings.useLocalProvider = target.answersWithLocalModel
        speechRecognitionSettings.engine = target.speechRecognition

        refresh()
        guard fetchesWhatPresetsNeed else { return }

        // Fetch what the preset needs so the next question just works.
        if target.speechRecognition == .onThisMac, !speechRecognitionSettings.isModelInstalled,
           case .notInstalled = speechRecognitionSettings.modelState {
            speechRecognitionSettings.installSelectedModel()
        }
        if target.answersWithLocalModel, !localProviderSettings.isConfigured || localProviderSettings.availableModels.isEmpty {
            Task { await localProviderSettings.testConnection() }
        }
    }

    /// "≈1¢ per question" / "free" for the One key card, from models.json.
    var anthropicCostText: String {
        Preset.costPerQuestionText(
            for: ModelCatalog.bundled.capabilities(provider: .anthropic, modelID: ProviderSettings.shared.selectedModelID)
        )
    }
}
