import Testing
@testable import PipCore

struct PromptBuilderTests {

    @Test func voicePromptLoadsAndFillsPlaceholders() throws {
        let prompt = try PromptBuilder.voiceSystemPrompt(screenCount: 1)
        #expect(prompt.hasPrefix("you're pip,"))
        #expect(prompt.contains("you can see their screen."))
        #expect(!prompt.contains("{{"))
        #expect(!prompt.lowercased().contains("clicky"))
        // The pointing instructions and examples are still there.
        #expect(prompt.contains("[POINT:x,y:label]"))
        #expect(prompt.contains("[POINT:none]"))
    }

    @Test func multipleScreensAreSpelledOut() throws {
        #expect(PromptBuilder.screensDescription(screenCount: 0) == "their screen")
        #expect(PromptBuilder.screensDescription(screenCount: 1) == "their screen")
        #expect(PromptBuilder.screensDescription(screenCount: 2) == "their two screens")
        #expect(PromptBuilder.screensDescription(screenCount: 12) == "their 12 screens")
        let prompt = try PromptBuilder.voiceSystemPrompt(screenCount: 2)
        #expect(prompt.contains("you can see their two screens."))
    }

    @Test func leftoverPlaceholderIsAnError() {
        #expect(throws: PromptBuilder.PromptError.unfilledPlaceholder("{{screens}}")) {
            try PromptBuilder.fill("hi {{app_name}}, {{screens}}", values: ["app_name": "pip"])
        }
    }

    @Test func missingTemplateIsAnError() {
        #expect(throws: PromptBuilder.PromptError.templateNotFound("nope")) {
            try PromptBuilder.loadTemplate(named: "nope")
        }
    }
}
