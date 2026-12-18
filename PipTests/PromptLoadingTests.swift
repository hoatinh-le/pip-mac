//
//  PromptLoadingTests.swift
//  PipTests
//
//  The prompt file must be found from inside the app, not only in PipCore's tests.
//

import PipCore
import Testing

struct PromptLoadingTests {

    @Test func voicePromptLoadsInsideTheApp() throws {
        let prompt = try PromptBuilder.voiceSystemPrompt(screenCount: 1)
        #expect(prompt.hasPrefix("you're pip,"))
    }
}
