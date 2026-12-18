//
//  ProviderRegistry.swift
//  Pip
//
//  Picks the VisionChatProvider for the next question from the user's
//  settings (M2.1). CompanionManager asks this instead of building a vendor
//  client itself, so adding a vendor never touches the voice pipeline.
//

import Foundation
import PipCore

@MainActor
final class ProviderRegistry {
    static let shared = ProviderRegistry()

    struct ActiveChat {
        let provider: VisionChatProvider
        let modelID: String
        /// From models.json: price, vision, how it writes coordinates.
        let capabilities: ModelCapabilities?

        var coordinateConvention: CoordinateConvention {
            capabilities?.coordinateConvention ?? .screenshotPixels
        }
    }

    private let providerSettings: ProviderSettings
    private let localProviderSettings: LocalProviderSettings
    private let catalog: ModelCatalog

    init(
        providerSettings: ProviderSettings = .shared,
        localProviderSettings: LocalProviderSettings = .shared,
        catalog: ModelCatalog = .bundled
    ) {
        self.providerSettings = providerSettings
        self.localProviderSettings = localProviderSettings
        self.catalog = catalog
    }

    /// True when the next question can be answered: the local model is on and
    /// configured, or an Anthropic key is saved.
    var canAnswer: Bool {
        if localProviderSettings.useLocalProvider { return localProviderSettings.isConfigured }
        return providerSettings.anthropicKeyForRequest != nil
    }

    /// What the panel shows for the active provider, e.g. "Local · qwen3-vl:8b".
    var activeDescription: String {
        if localProviderSettings.useLocalProvider {
            return "Local · " + (localProviderSettings.selectedModelID.isEmpty ? "no model" : localProviderSettings.selectedModelID)
        }
        return "Anthropic · " + providerSettings.selectedModelDisplayName
    }

    /// The provider and model for the next question. Throws PipError.missingKey
    /// when the chosen provider cannot be used yet.
    func activeChat() throws -> ActiveChat {
        if localProviderSettings.useLocalProvider {
            guard localProviderSettings.isConfigured else { throw PipError.localModelMissing }
            let modelID = localProviderSettings.selectedModelID
            return ActiveChat(
                provider: localProviderSettings.makeClient(),
                modelID: modelID,
                capabilities: catalog.capabilities(provider: .openAICompatible, modelID: modelID)
            )
        }
        // Anthropic with the user's key (BYOK).
        guard let anthropicAPIKey = providerSettings.anthropicKeyForRequest else {
            throw PipError.missingKey
        }
        let modelID = providerSettings.selectedModelID
        return ActiveChat(
            provider: AnthropicClient(apiKey: anthropicAPIKey),
            modelID: modelID,
            capabilities: catalog.capabilities(provider: .anthropic, modelID: modelID)
        )
    }
}
