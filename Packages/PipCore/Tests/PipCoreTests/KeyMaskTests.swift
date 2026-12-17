import Testing
@testable import PipCore

struct KeyMaskTests {

    @Test func masksAnAnthropicKeyKeepingPrefixAndLastFour() {
        // A dummy key, not a real one.
        let dummyKey = "sk-ant-api03-DUMMYDUMMYDUMMYDUMMYDUMMY-a1B2"
        #expect(KeyMask.mask(dummyKey) == "sk-ant-…a1B2")
    }

    @Test func trimsWhitespaceBeforeMasking() {
        #expect(KeyMask.mask("  sk-ant-api03-DUMMYDUMMYDUMMY-zz99\n") == "sk-ant-…zz99")
    }

    @Test func otherKeysShowOnlyTheLastFour() {
        #expect(KeyMask.mask("abcdefghijklmnop1234") == "…1234")
    }

    @Test func shortStringsAreNeverRevealed() {
        #expect(KeyMask.mask("sk-ant-x") == "••••")
        #expect(KeyMask.mask("") == "••••")
    }

    @Test func formatCheck() {
        #expect(KeyMask.looksLikeAnthropicKey("sk-ant-api03-DUMMYDUMMYDUMMYDUMMY"))
        #expect(KeyMask.looksLikeAnthropicKey("  sk-ant-api03-DUMMYDUMMYDUMMYDUMMY  "))
        #expect(!KeyMask.looksLikeAnthropicKey("hello world"))
        #expect(!KeyMask.looksLikeAnthropicKey("sk-ant-short"))
        #expect(!KeyMask.looksLikeAnthropicKey("sk-ant-api03 DUMMY DUMMY DUMMY"))
        #expect(!KeyMask.looksLikeAnthropicKey("sk-proj-DUMMYDUMMYDUMMYDUMMY"))
    }
}

struct KeyStateTests {

    @Test func questionsAreBlockedWithoutAUsableKey() {
        #expect(!KeyState.missing.canAskQuestions)
        #expect(!KeyState.rejected.canAskQuestions)
        #expect(KeyState.untested.canAskQuestions)
        #expect(KeyState.works.canAskQuestions)
        #expect(KeyState.couldNotTest.canAskQuestions)
    }

    @Test func testResultMapsToState() {
        #expect(KeyState.afterTest(error: nil) == .works)
        #expect(KeyState.afterTest(error: .keyRejected) == .rejected)
        #expect(KeyState.afterTest(error: .offline) == .couldNotTest)
        #expect(KeyState.afterTest(error: .providerBusy) == .couldNotTest)
    }
}
