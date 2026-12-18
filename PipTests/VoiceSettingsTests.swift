//
//  VoiceSettingsTests.swift
//  PipTests
//
//  VoiceSettings persistence (M1.x), and the AVFoundation-backed bits of
//  SystemSpeechEngine that PipCore can't test (no AVFoundation on Linux).
//

import Foundation
import Testing
import PipCore
@testable import Pip

@MainActor
struct VoiceSettingsTests {

    private func makeSettings() -> VoiceSettings {
        let suiteName = "io.github.hoatinh-le.pip.tests.voice"
        let userDefaults = UserDefaults(suiteName: suiteName)!
        userDefaults.removePersistentDomain(forName: suiteName)
        return VoiceSettings(userDefaults: userDefaults)
    }

    @Test func defaultsToSystemEngineAndNormalSpeed() {
        let settings = makeSettings()
        #expect(settings.selectedEngine == .system)
        #expect(settings.speechRate == VoiceSettings.defaultSpeechRate)
        #expect(settings.voiceIdentifier(for: .system) == nil)
    }

    @Test func choicesPersistAcrossInstances() {
        let suiteName = "io.github.hoatinh-le.pip.tests.voice.persist"
        let userDefaults = UserDefaults(suiteName: suiteName)!
        userDefaults.removePersistentDomain(forName: suiteName)

        let settings = VoiceSettings(userDefaults: userDefaults)
        settings.selectedEngine = .kokoro
        settings.speechRate = 1.5
        settings.setVoiceIdentifier("com.apple.voice.premium.en-US.Ava", for: .system)

        let reloaded = VoiceSettings(userDefaults: userDefaults)
        #expect(reloaded.selectedEngine == .kokoro)
        #expect(reloaded.speechRate == 1.5)
        #expect(reloaded.voiceIdentifier(for: .system) == "com.apple.voice.premium.en-US.Ava")
    }

    @Test func speechRateIsClampedOnLoad() {
        let suiteName = "io.github.hoatinh-le.pip.tests.voice.clamp"
        let userDefaults = UserDefaults(suiteName: suiteName)!
        userDefaults.removePersistentDomain(forName: suiteName)
        userDefaults.set(10.0, forKey: "voiceSettings.speechRate")

        let settings = VoiceSettings(userDefaults: userDefaults)
        #expect(settings.speechRate == VoiceSettings.speechRateRange.upperBound)
    }
}

extension VoiceSettingsTests {
    @Test func kokoroBecomesTheDefaultOnlyWithoutAnExplicitChoice() {
        let settings = makeSettings()
        settings.applyKokoroInstalledDefault()
        #expect(settings.selectedEngine == .kokoro)

        let choosy = makeSettings()
        choosy.chooseEngine(.system)
        choosy.applyKokoroInstalledDefault()
        #expect(choosy.selectedEngine == .system)
    }

    @Test func comingSoonEnginesCannotBeChosen() {
        let settings = makeSettings()
        settings.chooseEngine(.elevenLabs)
        #expect(settings.selectedEngine == .system)
        #expect(!settings.userChoseEngine)
    }

    @Test func removingKokoroFallsBackToTheSystemVoice() {
        let settings = makeSettings()
        settings.chooseEngine(.kokoro)
        settings.kokoroWasRemoved()
        #expect(settings.selectedEngine == .system)
    }
}

@MainActor
struct SystemSpeechEngineTests {

    @Test func installedEnglishVoicesAreSortedByQuality() {
        let voices = SystemSpeechEngine.installedEnglishVoices()
        let qualities = voices.map(\.quality)
        #expect(qualities == qualities.sorted(by: >))
    }
}
