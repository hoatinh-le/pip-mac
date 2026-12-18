//
//  ProviderSettings.swift
//  Pip
//
//  The user's provider choices: the Anthropic key (in the Keychain, never in
//  memory longer than a request needs it), its test state, and the model.
//

import Combine
import Foundation
import PipCore

@MainActor
final class ProviderSettings: ObservableObject {
    static let shared = ProviderSettings(keychain: .appKeys)

    /// Same UserDefaults key upstream used, so an existing choice carries over.
    private static let selectedModelDefaultsKey = "selectedClaudeModel"

    @Published private(set) var anthropicKeyState: KeyState
    @Published private(set) var maskedAnthropicKey: String?
    @Published private(set) var availableModels: [AnthropicModel] = []
    @Published var selectedModelID: String {
        didSet { UserDefaults.standard.set(selectedModelID, forKey: Self.selectedModelDefaultsKey) }
    }

    private let keychain: KeychainStore

    init(keychain: KeychainStore) {
        self.keychain = keychain
        let storedKey = keychain.read(.anthropic)
        self.anthropicKeyState = storedKey == nil ? .missing : .untested
        self.maskedAnthropicKey = storedKey.map(KeyMask.mask)
        self.selectedModelID = UserDefaults.standard.string(forKey: Self.selectedModelDefaultsKey)
            ?? AnthropicAPI.fallbackModelID
    }

    /// Read fresh from the Keychain for each request. Never log this value.
    var anthropicKeyForRequest: String? {
        keychain.read(.anthropic)
    }

    var selectedModelDisplayName: String {
        availableModels.first(where: { $0.id == selectedModelID })?.displayName ?? selectedModelID
    }

    func saveAnthropicKey(_ newKey: String, testAfterSaving: Bool = true) throws {
        let trimmedKey = newKey.trimmingCharacters(in: .whitespacesAndNewlines)
        try keychain.save(trimmedKey, for: .anthropic)
        maskedAnthropicKey = KeyMask.mask(trimmedKey)
        anthropicKeyState = .untested
        if testAfterSaving {
            Task { await testAnthropicKey() }
        }
    }

    func removeAnthropicKey() {
        try? keychain.delete(.anthropic)
        maskedAnthropicKey = nil
        availableModels = []
        anthropicKeyState = .missing
    }

    /// Tests the key with GET /v1/models and fills the model picker.
    func testAnthropicKey() async {
        guard let apiKey = keychain.read(.anthropic) else {
            anthropicKeyState = .missing
            return
        }
        anthropicKeyState = .testing
        do {
            let models = try await AnthropicClient(apiKey: apiKey).listAnthropicModels()
            availableModels = models
            anthropicKeyState = .works
            if !models.contains(where: { $0.id == selectedModelID }),
               let defaultModelID = AnthropicAPI.preferredDefaultModelID(from: models) {
                selectedModelID = defaultModelID
            }
        } catch {
            anthropicKeyState = KeyState.afterTest(error: PipError.from(error))
        }
    }

    /// Called when a real question gets "key rejected", so Settings shows it too.
    func noteAnthropicKeyRejected() {
        if anthropicKeyState != .missing {
            anthropicKeyState = .rejected
        }
    }
}
