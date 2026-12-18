import Testing
@testable import PipCore

struct TagStreamParserTests {

    private func point(_ x: Double, _ y: Double, _ label: String? = nil, screen: Int? = nil) -> TagStreamEvent {
        .point(PointTag(target: .coordinate(x: x, y: y), label: label, screenNumber: screen))
    }

    /// Whitespace-normalised view: speech texts trimmed, empty speech dropped.
    private func normalised(_ events: [TagStreamEvent]) -> [TagStreamEvent] {
        TagStreamParser.coalesced(events).compactMap { event in
            if case .speech(let text) = event {
                let trimmed = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
                return trimmed.isEmpty ? nil : .speech(trimmed)
            }
            return event
        }
    }

    // MARK: - Tag bodies

    @Test func bodyNone() { #expect(PointTag.parse(body: "none") == PointTag(target: .none)) }
    @Test func bodyNoneUppercase() { #expect(PointTag.parse(body: "NONE") == PointTag(target: .none)) }
    @Test func bodyCoordinate() { #expect(PointTag.parse(body: "1100,42") == PointTag(target: .coordinate(x: 1100, y: 42))) }
    @Test func bodyCoordinateLabel() { #expect(PointTag.parse(body: "1100,42:color inspector")?.label == "color inspector") }
    @Test func bodyCoordinateLabelScreen() {
        #expect(PointTag.parse(body: "400,300:terminal:screen2") == PointTag(target: .coordinate(x: 400, y: 300), label: "terminal", screenNumber: 2))
    }
    @Test func bodyCoordinateScreenNoLabel() { #expect(PointTag.parse(body: "5,6:screen3") == PointTag(target: .coordinate(x: 5, y: 6), screenNumber: 3)) }
    @Test func bodySpaces() { #expect(PointTag.parse(body: " 12 , 34 : save button ") == PointTag(target: .coordinate(x: 12, y: 34), label: "save button")) }
    @Test func bodyDecimals() { #expect(PointTag.parse(body: "12.5,34.25") == PointTag(target: .coordinate(x: 12.5, y: 34.25))) }
    @Test func bodyMark() { #expect(PointTag.parse(body: "#17") == PointTag(target: .mark(17))) }
    @Test func bodyMarkLabel() { #expect(PointTag.parse(body: "#3:export")?.label == "export") }
    @Test func bodyMalformed() {
        #expect(PointTag.parse(body: "") == nil)
        #expect(PointTag.parse(body: "abc") == nil)
        #expect(PointTag.parse(body: "12") == nil)
        #expect(PointTag.parse(body: "1,2,3") == nil)
        #expect(PointTag.parse(body: "#x") == nil)
    }

    // MARK: - Whole replies

    @Test func tagAtTheEnd() {
        let events = normalised(TagStreamParser.parse("see that menu up top? click it. [POINT:285,11:source control]"))
        #expect(events == [.speech("see that menu up top?"), .sentenceEnd, .speech("click it."), .sentenceEnd, point(285, 11, "source control")])
    }

    @Test func inlineTags() {
        let events = normalised(TagStreamParser.parse("open File [POINT:20,10:file] then choose Export. [POINT:40,200:export] done."))
        #expect(events == [.speech("open File"), point(20, 10, "file"), .speech("then choose Export."), .sentenceEnd, point(40, 200, "export"), .speech("done."), .sentenceEnd])
    }

    @Test func pointNone() {
        let events = normalised(TagStreamParser.parse("html is the skeleton of a page. [POINT:none]"))
        #expect(events == [.speech("html is the skeleton of a page."), .sentenceEnd, .point(PointTag(target: .none))])
    }

    @Test func markTag() {
        let events = normalised(TagStreamParser.parse("click this one [POINT:#17:export] ok"))
        #expect(events == [.speech("click this one"), .point(PointTag(target: .mark(17), label: "export")), .speech("ok"), .sentenceEnd])
    }

    @Test func strayBracketIsSpeech() {
        let events = normalised(TagStreamParser.parse("see footnote [1] below."))
        #expect(events == [.speech("see footnote [1] below."), .sentenceEnd])
    }

    @Test func strayBracketAtTheEndIsSpeech() {
        #expect(normalised(TagStreamParser.parse("array [")) == [.speech("array ["), .sentenceEnd])
    }

    @Test func bracketInsideStrayBracketStartsATag() {
        let events = normalised(TagStreamParser.parse("x [a[POINT:1,2] y"))
        #expect(events == [.speech("x [a"), point(1, 2), .speech("y"), .sentenceEnd])
    }

    @Test func unclosedTagIsDropped() {
        #expect(normalised(TagStreamParser.parse("click it [POINT:12,3")) == [.speech("click it"), .sentenceEnd])
    }

    @Test func partialPrefixAtEndIsDropped() {
        #expect(normalised(TagStreamParser.parse("click it [POI")) == [.speech("click it"), .sentenceEnd])
    }

    @Test func malformedTagIsNotSpoken() {
        #expect(normalised(TagStreamParser.parse("there [POINT:somewhere] it is")) == [.speech("there it is"), .sentenceEnd])
    }

    @Test func overlongTagIsDropped() {
        let junk = "[POINT:" + String(repeating: "9", count: 300)
        let events = normalised(TagStreamParser.parse("hi " + junk + " there"))
        #expect(!events.contains { if case .speech(let text) = $0 { return text.contains("POINT") || text.contains("999") } else { return false } })
    }

    @Test func lowercaseTag() {
        #expect(normalised(TagStreamParser.parse("here [point:3,4:x]")) == [.speech("here"), point(3, 4, "x"), .sentenceEnd])
    }

    @Test func decimalsAndInitialsDontEndSentences() {
        let events = normalised(TagStreamParser.parse("Version 3.5 of the U.S. app is open. Next one!"))
        #expect(events == [.speech("Version 3.5 of the U.S. app is open."), .sentenceEnd, .speech("Next one!"), .sentenceEnd])
    }

    @Test func lineBreakEndsSentence() {
        let events = normalised(TagStreamParser.parse("Steps:\nopen it"))
        #expect(events == [.speech("Steps:"), .sentenceEnd, .speech("open it"), .sentenceEnd])
    }

    @Test func tagRightAfterPeriodKeepsTheSentenceEnd() {
        let events = normalised(TagStreamParser.parse("Click File.[POINT:20,10:file] Then Export."))
        #expect(events == [.speech("Click File."), point(20, 10, "file"), .sentenceEnd, .speech("Then Export."), .sentenceEnd])
    }

    @Test func emptyReply() {
        #expect(TagStreamParser.parse("").isEmpty)
        #expect(normalised(TagStreamParser.parse("[POINT:none]")) == [.point(PointTag(target: .none))])
    }

    @Test func noDoubleSentenceEnds() {
        let events = normalised(TagStreamParser.parse("Wow!!  Really?\n\nYes."))
        #expect(events.filter { $0 == .sentenceEnd }.count == 3)
    }

    // MARK: - Streaming

    @Test func tagSplitAcrossChunks() {
        var parser = TagStreamParser()
        var events = parser.consume("click [PO")
        #expect(normalised(events) == [.speech("click")])
        events += parser.consume("INT:10,")
        events += parser.consume("20:save]")
        events += parser.consume(" now.")
        events += parser.finish()
        #expect(normalised(events) == [.speech("click"), point(10, 20, "save"), .speech("now."), .sentenceEnd])
    }

    @Test func sentenceEndWaitsForTheNextCharacter() {
        var parser = TagStreamParser()
        #expect(!parser.consume("That's 3.").contains(.sentenceEnd))
        #expect(!parser.consume("5 now").contains(.sentenceEnd))
        #expect(!parser.consume(". ").isEmpty)
    }

    @Test func speechIsEmittedEagerly() {
        var parser = TagStreamParser()
        #expect(parser.consume("hello th") == [.speech("hello th")])
    }

    static let replies: [String] = [
        "see that source control menu up top? click that and hit commit. [POINT:285,11:source control]",
        "open File [POINT:20,10:file] then choose Export. [POINT:40,200:export] done.",
        "html stands for hypertext markup language. [POINT:none]",
        "that's over on your other monitor, see the terminal? [POINT:400,300:terminal:screen2]",
        "Version 3.5 of the U.S. app is open. Next one! [POINT:#4:next]",
        "see footnote [1] and [2]. then [POINT:1,2:x] go.",
        "Steps:\n1) open it\n2) save it [POINT:9,9]",
        "unclosed at the end [POINT:12,3",
        "a [b [POINT:5,6:c] d [e",
        "no tags at all here. just two sentences.",
    ]

    /// Any chunking of the same reply gives the same events.
    @Test(arguments: replies.indices)
    func randomChunkSplitsGiveTheSameEvents(replyIndex: Int) {
        let reply = Self.replies[replyIndex]
        let expected = normalised(TagStreamParser.parse(reply))
        var generator = SeededGenerator(seed: UInt64(replyIndex + 1))
        for _ in 0..<50 {
            var parser = TagStreamParser()
            var events: [TagStreamEvent] = []
            var remaining = Substring(reply)
            while !remaining.isEmpty {
                let size = Int.random(in: 1...8, using: &generator)
                events += parser.consume(String(remaining.prefix(size)))
                remaining = remaining.dropFirst(size)
            }
            events += parser.finish()
            #expect(normalised(events) == expected, "reply \(replyIndex)")
        }
    }

    @Test(arguments: replies.indices)
    func tagTextIsNeverSpoken(replyIndex: Int) {
        for event in TagStreamParser.parse(Self.replies[replyIndex]) {
            if case .speech(let text) = event {
                #expect(!text.uppercased().contains("POINT"))
            }
        }
    }
}

/// Deterministic random numbers for the chunk-split tests (SplitMix64).
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
