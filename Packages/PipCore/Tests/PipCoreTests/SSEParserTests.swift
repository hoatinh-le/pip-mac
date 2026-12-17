import Foundation
import Testing
@testable import PipCore

struct SSEParserTests {

    private func fixture(_ name: String) throws -> String {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "txt", subdirectory: "Fixtures"))
        return try String(contentsOf: url, encoding: .utf8)
    }

    @Test func recordedStreamGivesTextAndStop() throws {
        let events = SSEParser.parse(try fixture("anthropic-stream"))
        #expect(events == [
            .textDelta("that's xcode"),
            .textDelta(", apple's app for building mac apps."),
            .textDelta(" [POINT:none]"),
            .messageStop(stopReason: "end_turn"),
        ])
        let fullText = events.compactMap { event -> String? in
            if case .textDelta(let text) = event { return text }
            return nil
        }.joined()
        #expect(PointTagParser.parse(fullText).spokenText == "that's xcode, apple's app for building mac apps.")
    }

    @Test func errorInTheMiddleOfTheStream() throws {
        let events = SSEParser.parse(try fixture("anthropic-stream-overloaded"))
        #expect(events == [.textDelta("let me"), .error(.providerBusy)])
    }

    @Test func toleratesCarriageReturnsAndNoSpaceAfterColon() {
        var parser = SSEParser()
        let event = parser.consume(line: "data:{\"type\":\"content_block_delta\",\"index\":0,\"delta\":{\"type\":\"text_delta\",\"text\":\"hi\"}}\r")
        #expect(event == .textDelta("hi"))
    }

    @Test func ignoresNoiseLines() {
        var parser = SSEParser()
        #expect(parser.consume(line: "") == nil)
        #expect(parser.consume(line: "event: ping") == nil)
        #expect(parser.consume(line: "data: not json") == nil)
        #expect(parser.consume(line: ": comment") == nil)
    }
}
