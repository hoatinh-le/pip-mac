//
//  ProviderSettingsTests.swift
//  PipTests
//
//  The key state that drives the "Add your Anthropic key" card (M1.4).
//

import Testing
import PipCore
@testable import Pip

@MainActor
struct ProviderSettingsTests {

    /// Separate service name, so the real key is never touched.
    private let testKeychain = KeychainStore(service: "io.github.hoatinh-le.pip.tests.settings")

    @Test func cardStateFollowsTheKey() throws {
        try testKeychain.delete(.anthropic)
        let settings = ProviderSettings(keychain: testKeychain)
        #expect(settings.anthropicKeyState == .missing)
        #expect(!settings.anthropicKeyState.canAskQuestions)
        #expect(settings.maskedAnthropicKey == nil)

        try settings.saveAnthropicKey("  sk-ant-api03-DUMMYDUMMYDUMMY-c3D4 ", testAfterSaving: false)
        #expect(settings.anthropicKeyState == .untested)
        #expect(settings.anthropicKeyState.canAskQuestions)
        #expect(settings.maskedAnthropicKey == "sk-ant-…c3D4")

        // A new instance (like relaunching Pip) still finds the key.
        #expect(ProviderSettings(keychain: testKeychain).anthropicKeyState == .untested)

        settings.noteAnthropicKeyRejected()
        #expect(settings.anthropicKeyState == .rejected)

        settings.removeAnthropicKey()
        #expect(settings.anthropicKeyState == .missing)
        #expect(testKeychain.read(.anthropic) == nil)
    }
}
