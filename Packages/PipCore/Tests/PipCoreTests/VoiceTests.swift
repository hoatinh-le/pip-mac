import Testing
@testable import PipCore

struct VoiceTests {

    @Test func systemIsAlwaysAvailable() {
        #expect(SpeechEngineKind.system.availability(kokoroInstalled: false) == .available)
        #expect(SpeechEngineKind.system.availability(kokoroInstalled: true).caption == nil)
    }

    @Test func kokoroNeedsItsDownload() {
        #expect(SpeechEngineKind.kokoro.availability(kokoroInstalled: false) == .needsDownload)
        #expect(SpeechEngineKind.kokoro.availability(kokoroInstalled: true) == .available)
    }

    @Test func elevenLabsIsComingSoon() {
        #expect(SpeechEngineKind.elevenLabs.isComingSoon)
        #expect(SpeechEngineKind.elevenLabs.availability(kokoroInstalled: true) == .comingSoon)
        #expect(SpeechEngineKind.elevenLabs.availability(kokoroInstalled: true).caption == "Coming soon")
    }

    @Test func kokoroBecomesDefaultUnlessTheUserChose() {
        #expect(SpeechEngineDefaults.engineAfterKokoroInstall(current: .system, userChoseExplicitly: false) == .kokoro)
        #expect(SpeechEngineDefaults.engineAfterKokoroInstall(current: .system, userChoseExplicitly: true) == .system)
    }

    @Test func fallsBackToTheSystemVoice() {
        #expect(SpeechEngineDefaults.effectiveEngine(selected: .kokoro, kokoroInstalled: false) == .system)
        #expect(SpeechEngineDefaults.effectiveEngine(selected: .kokoro, kokoroInstalled: true) == .kokoro)
        #expect(SpeechEngineDefaults.effectiveEngine(selected: .elevenLabs, kokoroInstalled: true) == .system)
    }

    @Test func kokoroVoiceLabels() {
        #expect(KokoroVoiceCatalog.descriptor(for: "af_heart") == "US female")
        #expect(KokoroVoiceCatalog.descriptor(for: "bm_george") == "UK male")
        #expect(KokoroVoiceCatalog.descriptor(for: "zf_xiaobei") == nil)
        #expect(KokoroVoiceCatalog.displayName(for: "af_heart") == "Heart · US female")
        #expect(KokoroVoiceCatalog.englishVoices.first == KokoroVoiceCatalog.defaultVoice)
        #expect(KokoroVoiceCatalog.englishVoices.allSatisfy { KokoroVoiceCatalog.descriptor(for: $0) != nil })
        #expect(KokoroVoiceCatalog.resolvedVoice("bf_emma") == "bf_emma")
        #expect(KokoroVoiceCatalog.resolvedVoice("gone_voice") == "af_heart")
        #expect(KokoroVoiceCatalog.resolvedVoice(nil) == "af_heart")
    }

    @Test func progressNeverGoesBackwards() {
        var progress = MonotonicProgress()
        progress.update(0.4)
        progress.update(0.2)
        #expect(progress.fraction == 0.4)
        #expect(progress.percentText == "40 %")
        progress.update(7)
        #expect(progress.fraction == 1)
        progress.update(.nan)
        #expect(progress.fraction == 1)
    }

    @Test func speedMapsToUtteranceRate() {
        #expect(SpeechRateMapping.utteranceRate(forSpeed: 1.0) == 0.5)
        #expect(SpeechRateMapping.utteranceRate(forSpeed: 2.0) == 1.0)
        #expect(SpeechRateMapping.utteranceRate(forSpeed: 0.5) == 0.25)
        #expect(SpeechRateMapping.utteranceRate(forSpeed: 9) == 1.0)
    }
}

struct SpeechRateMappingTests {

    @Test func normalSpeedMapsToTheDefaultUtteranceRate() {
        #expect(SpeechRateMapping.utteranceRate(forSpeed: 1.0) == 0.5)
    }

    @Test func halfSpeedMapsToHalfTheDefaultRate() {
        #expect(SpeechRateMapping.utteranceRate(forSpeed: 0.5) == 0.25)
    }

    @Test func doubleSpeedClampsToTheMaximumRate() {
        #expect(SpeechRateMapping.utteranceRate(forSpeed: 2.0) == 1.0)
    }

    @Test func outOfRangeSpeedsStillClampToValidRates() {
        #expect(SpeechRateMapping.utteranceRate(forSpeed: 10.0) == 1.0)
        #expect(SpeechRateMapping.utteranceRate(forSpeed: 0.0) == 0.0)
    }
}

struct VoiceRankingTests {

    private func voice(_ name: String, _ quality: VoiceQuality, language: String = "en-US") -> InstalledVoiceInfo {
        InstalledVoiceInfo(identifier: name, name: name, language: language, quality: quality)
    }

    @Test func sortsPremiumThenEnhancedThenStandard() {
        let voices = [voice("Samantha", .standard), voice("Ava", .premium), voice("Tom", .enhanced)]
        let sorted = VoiceRanking.sortedForPicker(voices).map(\.name)
        #expect(sorted == ["Ava", "Tom", "Samantha"])
    }

    @Test func sortsAlphabeticallyWithinTheSameQuality() {
        let voices = [voice("Zoe", .premium), voice("Ava", .premium)]
        let sorted = VoiceRanking.sortedForPicker(voices).map(\.name)
        #expect(sorted == ["Ava", "Zoe"])
    }

    @Test func displayNameIncludesQualityAndLanguage() {
        #expect(VoiceRanking.displayName(for: voice("Ava", .premium)) == "Ava (Premium) · en-US")
        #expect(VoiceRanking.displayName(for: voice("Tom", .enhanced)) == "Tom (Enhanced) · en-US")
        #expect(VoiceRanking.displayName(for: voice("Samantha", .standard)) == "Samantha · en-US")
    }
}
