//
//  PresetStoreTests.swift
//  PipTests
//
//  Applying presets and detecting "Custom" (M2.7), with test-only
//  UserDefaults. Nothing is downloaded.
//

import Foundation
import PipCore
import Testing
@testable import Pip

@MainActor
struct PresetStoreTests {

    private func makeDefaults(_ name: String) -> UserDefaults {
        let suiteName = "io.github.hoatinh-le.pip.tests.preset." + name
        let userDefaults = UserDefaults(suiteName: suiteName)!
        userDefaults.removePersistentDomain(forName: suiteName)
        return userDefaults
    }

    @Test func freshInstallIsOneKey() {
        let defaults = makeDefaults("fresh")
        let store = PresetStore(
            localProviderSettings: LocalProviderSettings(userDefaults: defaults),
            speechRecognitionSettings: SpeechRecognitionSettings(userDefaults: defaults),
            fetchesWhatPresetsNeed: false)
        #expect(store.currentPreset == .oneKeyAnthropic)
    }

    @Test func switchingPresetsAndCustom() {
        let defaults = makeDefaults("switch")
        let local = LocalProviderSettings(userDefaults: defaults)
        let speech = SpeechRecognitionSettings(userDefaults: defaults)
        let store = PresetStore(localProviderSettings: local, speechRecognitionSettings: speech, fetchesWhatPresetsNeed: false)

        store.apply(.fullyLocal)
        #expect(local.useLocalProvider)
        #expect(speech.engine == .onThisMac)
        #expect(store.currentPreset == .fullyLocal)

        speech.engine = .apple
        store.refresh()
        #expect(store.currentPreset == nil)

        store.apply(.oneKeyAnthropic)
        #expect(!local.useLocalProvider)
        #expect(speech.engine == .onThisMac)
        #expect(store.currentPreset == .oneKeyAnthropic)
    }
}
