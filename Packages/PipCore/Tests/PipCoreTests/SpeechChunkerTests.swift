import Testing
@testable import PipCore

struct SpeechChunkerTests {

    @Test func firstSentenceComesAlone() {
        let chunks = SpeechChunker.chunks(of: "That's Xcode. The run button is top left. Click it to build.")
        #expect(chunks == ["That's Xcode.", "The run button is top left. Click it to build."])
    }

    @Test func decimalsAndInitialsDoNotSplit() {
        #expect(SpeechChunker.splitIntoSentences("It costs 3.5 dollars in the U.S. today. Nice!")
            == ["It costs 3.5 dollars in the U.S. today.", "Nice!"])
    }

    @Test func questionsExclamationsAndLineBreaks() {
        #expect(SpeechChunker.splitIntoSentences("Hi! Ready?\nlet's go") == ["Hi!", "Ready?", "let's go"])
    }

    @Test func longRepliesArePackedUnderTheLimit() {
        let sentence = String(repeating: "word ", count: 20).trimmingCharacters(in: .whitespaces) + "."
        let text = Array(repeating: sentence, count: 8).joined(separator: " ")
        let chunks = SpeechChunker.chunks(of: text)
        #expect(chunks.first == sentence)
        #expect(chunks.dropFirst().allSatisfy { $0.count <= SpeechChunker.maximumPackedLength })
        #expect(chunks.joined(separator: " ") == text)
    }

    @Test func emptyTextHasNoChunks() {
        #expect(SpeechChunker.chunks(of: "  ").isEmpty)
    }
}
