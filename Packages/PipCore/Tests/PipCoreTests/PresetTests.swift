import Testing
@testable import PipCore

struct PresetTests {

    @Test func presetsRoundTrip() {
        for preset in Preset.allCases {
            #expect(Preset.matching(preset.settings) == preset)
        }
    }

    @Test func changingOneSettingMakesItCustom() {
        var settings = Preset.oneKeyAnthropic.settings
        settings.speechRecognition = .apple
        #expect(Preset.matching(settings) == nil)

        var local = Preset.fullyLocal.settings
        local.speechRecognition = .apple
        #expect(Preset.matching(local) == nil)
        local.speechRecognition = .onThisMac
        #expect(Preset.matching(local) == .fullyLocal)
    }

    @Test func onlyOneKeyIsRecommended() {
        #expect(Preset.allCases.filter { $0.badge == "Recommended" } == [.oneKeyAnthropic])
    }

    @Test func costText() {
        let catalog = ModelCatalog.bundled
        #expect(Preset.costPerQuestionText(for: catalog.capabilities(provider: .anthropic, modelID: "claude-sonnet-4-6")) == "≈1¢ per question")
        #expect(Preset.costPerQuestionText(for: catalog.capabilities(provider: .anthropic, modelID: "claude-opus-4-7")) == "≈1¢ per question")
        #expect(Preset.costPerQuestionText(for: catalog.capabilities(provider: .openAICompatible, modelID: "qwen3-vl:8b-instruct")) == "free")
        #expect(Preset.costPerQuestionText(for: nil) == "free")
    }
}
