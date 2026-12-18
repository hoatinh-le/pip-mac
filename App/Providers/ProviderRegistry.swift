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
    private let catalog: ModelCatalog

    init(providerSettings: ProviderSettings = .shared, catalog: ModelCatalog = .bundled) {
        self.providerSettings = providerSettings
        self.catalog = catalog
    }

    /// The provider and model for the next question. Throws PipError.missingKey
    /// when the chosen provider cannot be used yet.
    func activeChat() throws -> ActiveChat {
        // Anthropic with the user's key (BYOK). The local provider joins in M2.3.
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
