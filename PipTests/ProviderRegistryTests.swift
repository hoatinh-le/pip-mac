//
//  ProviderRegistryTests.swift
//  PipTests
//
//  Which provider answers (M2.1, M2.3). Uses test-only UserDefaults and a
//  test Keychain service, so the user's settings and key are never touched.
//

import Foundation
import PipCore
import Testing
@testable import Pip

@MainActor
struct ProviderRegistryTests {

    private func makeLocalSettings(_ name: String) -> LocalProviderSettings {
        let suiteName = "io.github.hoatinh-le.pip.tests.local." + name
        let userDefaults = UserDefaults(suiteName: suiteName)!
        userDefaults.removePersistentDomain(forName: suiteName)
        return LocalProviderSettings(userDefaults: userDefaults)
    }

    private func makeProviderSettingsWithoutKey() throws -> ProviderSettings {
        let keychain = KeychainStore(service: "io.github.hoatinh-le.pip.tests.registry")
        try keychain.delete(.anthropic)
        return ProviderSettings(keychain: keychain)
    }

    @Test func noKeyAndNoLocalCannotAnswer() throws {
        let registry = ProviderRegistry(providerSettings: try makeProviderSettingsWithoutKey(), localProviderSettings: makeLocalSettings("none"))
        #expect(!registry.canAnswer)
        #expect(throws: PipError.missingKey) { try registry.activeChat() }
    }

    @Test func localProviderAnswersWithoutAKey() throws {
        let local = makeLocalSettings("on")
        local.useLocalProvider = true
        #expect(local.baseURL == OpenAICompatibleAPI.ollama.baseURL)
        let registry = ProviderRegistry(providerSettings: try makeProviderSettingsWithoutKey(), localProviderSettings: local)
        #expect(!registry.canAnswer)
        #expect(throws: PipError.localModelMissing) { try registry.activeChat() }

        local.selectedModelID = "qwen3-vl:8b"
        #expect(registry.canAnswer)
        let activeChat = try registry.activeChat()
        #expect(activeChat.provider.kind == .openAICompatible)
        #expect(activeChat.modelID == "qwen3-vl:8b")
        #expect(activeChat.coordinateConvention == .normalized1000)
        #expect(registry.activeDescription == "Local · qwen3-vl:8b")
    }

    @Test func localSettingsPersist() {
        let local = makeLocalSettings("persist")
        local.baseURL = OpenAICompatibleAPI.lmStudio.baseURL
        local.selectedModelID = "gemma3"
        local.useLocalProvider = true
        let suiteName = "io.github.hoatinh-le.pip.tests.local.persist"
        let reloaded = LocalProviderSettings(userDefaults: UserDefaults(suiteName: suiteName)!)
        #expect(reloaded.baseURL == OpenAICompatibleAPI.lmStudio.baseURL)
        #expect(reloaded.selectedModelID == "gemma3")
        #expect(reloaded.useLocalProvider)
    }
}
