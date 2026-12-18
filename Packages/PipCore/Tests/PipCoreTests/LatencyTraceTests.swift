import Foundation
import Testing
@testable import PipCore

struct LatencyTraceTests {

    @Test func hudLineFormat() {
        let turn = LatencyTurn(stt: 0.21, ttft: 0.84, firstAudio: 1.314)
        #expect(turn.hudLine == "stt 210ms · ttft 840ms · first audio 1.31s")
        #expect(LatencyTurn(stt: 0.1).hudLine == "stt 100ms · ttft – · first audio –")
    }

    @Test func percentiles() {
        var trace = LatencyTrace()
        for i in 1...20 { trace.record(LatencyTurn(firstAudio: Double(i) / 10)) }
        #expect(trace.percentile(50, of: \.firstAudio) == 1.0)
        #expect(trace.percentile(95, of: \.firstAudio) == 1.9)
        #expect(trace.percentile(100, of: \.firstAudio) == 2.0)
        #expect(trace.percentile(0, of: \.firstAudio) == 0.1)
        #expect(trace.percentile(50, of: \.stt) == nil)
    }

    @Test func keepsOnlyTheLast50Turns() {
        var trace = LatencyTrace()
        for i in 1...60 { trace.record(LatencyTurn(stt: Double(i))) }
        #expect(trace.turns.count == 50)
        #expect(trace.turns.first?.stt == 11)
        #expect(trace.summary.hasSuffix("(50 turns)"))
    }
}
