import Foundation
import Testing
@testable import PipCore

struct PointSchedulerTests {
    private let t0 = Date(timeIntervalSinceReferenceDate: 1_000)

    @Test func pointWaitsForItsSentence() {
        var scheduler = PointScheduler<String>()
        scheduler.add("file", sentenceIndex: 0)
        scheduler.add("export", sentenceIndex: 1)
        #expect(scheduler.nextPoint(now: t0) == nil)
        scheduler.sentenceStarted(0)
        #expect(scheduler.nextPoint(now: t0) == "file")
        #expect(scheduler.nextPoint(now: t0.addingTimeInterval(5)) == nil)   // sentence 1 not started
        scheduler.sentenceStarted(1)
        #expect(scheduler.nextPoint(now: t0.addingTimeInterval(5)) == "export")
        #expect(!scheduler.hasPendingPoints)
    }

    @Test func hopsHoldEachTargetAtLeast1_5s() {
        var scheduler = PointScheduler<String>()
        scheduler.add("a", sentenceIndex: 0)
        scheduler.add("b", sentenceIndex: 0)
        scheduler.add("c", sentenceIndex: 1)
        scheduler.sentenceStarted(0)
        #expect(scheduler.nextPoint(now: t0) == "a")
        #expect(scheduler.nextPoint(now: t0.addingTimeInterval(1.0)) == nil)
        #expect(scheduler.nextCheckTime() == t0.addingTimeInterval(1.5))
        #expect(scheduler.nextPoint(now: t0.addingTimeInterval(1.5)) == "b")
        // Sentence 1 starts quickly, but "b" is still held.
        scheduler.sentenceStarted(1)
        #expect(scheduler.nextPoint(now: t0.addingTimeInterval(2.0)) == nil)
        #expect(scheduler.nextPoint(now: t0.addingTimeInterval(3.0)) == "c")
    }

    @Test func lateTagForAPlayingSentenceIsReadyAtOnce() {
        var scheduler = PointScheduler<String>()
        scheduler.sentenceStarted(0)
        scheduler.add("x", sentenceIndex: 0)
        #expect(scheduler.nextPoint(now: t0) == "x")
    }

    @Test func releaseAllWhenSpeechEnds() {
        var scheduler = PointScheduler<String>()
        scheduler.add("only", sentenceIndex: 3)
        scheduler.releaseAll()
        #expect(scheduler.nextPoint(now: t0) == "only")
    }

    @Test func collectorTiesTagsToSentences() {
        var collector = SpokenSentenceCollector()
        let output = collector.collect(TagStreamParser.parse("Open File [POINT:20,10:file] menu. Then pick Export. [POINT:40,200:export] Done."))
        #expect(output.sentences == ["Open File menu.", "Then pick Export.", "Done."])
        #expect(output.points.map(\.sentenceIndex) == [0, 1])
        #expect(output.points.map(\.tag.label) == ["file", "export"])
        #expect(collector.spokenText == "Open File menu. Then pick Export. Done.")
    }

    @Test func tagOnlyReplyBelongsToSentenceZero() {
        var collector = SpokenSentenceCollector()
        let output = collector.collect(TagStreamParser.parse("[POINT:1,2:x]"))
        #expect(output.sentences.isEmpty)
        #expect(output.points.map(\.sentenceIndex) == [0])
    }

    @Test func collectorWorksChunkByChunk() {
        var parser = TagStreamParser()
        var collector = SpokenSentenceCollector()
        var sentences: [String] = []
        var points: [Int] = []
        for chunk in ["Click Fi", "le [POI", "NT:2,3:file]. Th", "en Save."] {
            let output = collector.collect(parser.consume(chunk))
            sentences += output.sentences
            points += output.points.map(\.sentenceIndex)
        }
        let output = collector.collect(parser.finish())
        sentences += output.sentences
        #expect(sentences == ["Click File.", "Then Save."])
        #expect(points == [0])
    }
}
