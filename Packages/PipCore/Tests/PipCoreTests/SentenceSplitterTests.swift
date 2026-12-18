import Testing
@testable import PipCore

struct SentenceSplitterTests {

    /// Feeds the answer a few characters at a time, like a stream.
    private func stream(_ answer: String, step: Int) -> (sentences: [String], splitter: SentenceSplitter) {
        var splitter = SentenceSplitter()
        var sentences: [String] = []
        var index = answer.startIndex
        while index < answer.endIndex {
            index = answer.index(index, offsetBy: step, limitedBy: answer.endIndex) ?? answer.endIndex
            sentences += splitter.newSentences(in: String(answer[..<index]))
        }
        return (sentences, splitter)
    }

    @Test func sentencesComeOutAsSoonAsTheyAreComplete() {
        var splitter = SentenceSplitter()
        #expect(splitter.newSentences(in: "That's Xcode") == [])
        #expect(splitter.newSentences(in: "That's Xcode.") == [])
        #expect(splitter.newSentences(in: "That's Xcode. The") == ["That's Xcode."])
        #expect(splitter.newSentences(in: "That's Xcode. The build button") == [])
        #expect(splitter.newSentences(in: "That's Xcode. The build button is top left! Click") == ["The build button is top left!"])
    }

    @Test func decimalsInitialsAndTheTag() {
        let answer = "Version 3.5 of the U.S. app is open. Click the blue button. [POINT:100,200:button]"
        for step in [1, 3, 7, 50] {
            var (sentences, splitter) = stream(answer, step: step)
            #expect(sentences == ["Version 3.5 of the U.S. app is open.", "Click the blue button."], "step \(step)")
            #expect(splitter.remainder(of: "Version 3.5 of the U.S. app is open. Click the blue button.") == "")
        }
    }

    @Test func remainderIsTheUnfinishedLastSentence() {
        var (sentences, splitter) = stream("First one. Second without a period", step: 4)
        #expect(sentences == ["First one."])
        #expect(splitter.remainder(of: "First one. Second without a period") == "Second without a period")
    }

    @Test func nothingStreamedMeansSayEverything() {
        var splitter = SentenceSplitter()
        #expect(splitter.remainder(of: " Short answer ") == "Short answer")
    }

    @Test func lineBreaksEndSentences() {
        var splitter = SentenceSplitter()
        #expect(splitter.newSentences(in: "Steps:\n1) open it\n2") == ["Steps:", "1) open it"])
    }
}
