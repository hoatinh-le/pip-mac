import Testing
@testable import PipCore

struct SpeechEngineKindTests {

    @Test func systemEngineIsAvailableWithNoReason() {
        #expect(SpeechEngineKind.system.isAvailable)
        #expect(SpeechEngineKind.system.unavailableReason == nil)
    }

    @Test func kokoroIsNotYetAvailable() {
        #expect(!SpeechEngineKind.kokoro.isAvailable)
        #expect(SpeechEngineKind.kokoro.unavailableReason == "Not installed — coming next")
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
