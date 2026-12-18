import Foundation
import Testing
@testable import PipCore

struct PointingEvalTests {

    /// A 1512x982 pt MacBook screen, screenshot 1280x831, target = "Export" button.
    private func sampleCase() -> PointingEvalCase {
        PointingEvalCase(
            id: "pages-1", app: "Pages", question: "how do i export?", targetName: "export",
            image: "images/pages-1.jpg",
            display: EvalRect(x: 0, y: 0, width: 1512, height: 982),
            screenshotWidth: 1280, screenshotHeight: 831,
            // Top-left (300, 400) pt, 80x30 -> AppKit y = 982 - 400 - 30 = 552.
            target: EvalRect(x: 300, y: 552, width: 80, height: 30),
            elements: [
                EvalElement(label: "File", role: "AXMenuBarItem", frame: EvalRect(x: 115, y: 958, width: 42, height: 24)),
                EvalElement(label: "Export", role: "AXButton", frame: EvalRect(x: 300, y: 552, width: 80, height: 30)),
            ],
            capturedAt: "2026-12-18T22:00:00Z")
    }

    @Test func hitMaths() {
        let target = EvalRect(x: 100, y: 100, width: 20, height: 10)
        #expect(PointingEvalScorer.isHit(x: 110, y: 105, target: target))
        #expect(PointingEvalScorer.isHit(x: 100, y: 100, target: target))      // corner
        #expect(PointingEvalScorer.isHit(x: 124, y: 105, target: target))      // 4 pt grace
        #expect(!PointingEvalScorer.isHit(x: 124.5, y: 105, target: target))
        #expect(!PointingEvalScorer.isHit(x: 110, y: 90, target: target))
    }

    @Test func rawCoordinatesInScreenshotPixels() throws {
        // Centre of Export: (340, 415) pt top-left -> pixels (287.8, 351.2).
        let hit = try #require(PointingEvalScorer.landingPoint(
            answer: "click export [POINT:288,351:export] up there.", mode: .raw, evalCase: sampleCase(), convention: .screenshotPixels))
        #expect(PointingEvalScorer.isHit(x: hit.x, y: hit.y, target: sampleCase().target))
        // 40 px to the left is a miss in raw mode…
        let miss = try #require(PointingEvalScorer.landingPoint(
            answer: "[POINT:240,351:export]", mode: .raw, evalCase: sampleCase(), convention: .screenshotPixels))
        #expect(!PointingEvalScorer.isHit(x: miss.x, y: miss.y, target: sampleCase().target))
        // …and snapping rescues it.
        let snapped = try #require(PointingEvalScorer.landingPoint(
            answer: "[POINT:240,351:export]", mode: .snap, evalCase: sampleCase(), convention: .screenshotPixels))
        #expect(PointingEvalScorer.isHit(x: snapped.x, y: snapped.y, target: sampleCase().target))
    }

    @Test func normalizedCoordinates() throws {
        // (340/1512*1000, 415/982*1000) ≈ (225, 423).
        let point = try #require(PointingEvalScorer.landingPoint(
            answer: "[POINT:225,423:export]", mode: .raw, evalCase: sampleCase(), convention: .normalized1000))
        #expect(PointingEvalScorer.isHit(x: point.x, y: point.y, target: sampleCase().target))
    }

    @Test func marks() throws {
        let evalCase = sampleCase()
        #expect(evalCase.setOfMarks.marks.map(\.candidate.label) == ["File", "Export"])
        let point = try #require(PointingEvalScorer.landingPoint(
            answer: "right here [POINT:#2:export]", mode: .marks, evalCase: evalCase, convention: .screenshotPixels))
        #expect(point.x == 340 && point.y == 567)
        #expect(PointingEvalScorer.isHit(x: point.x, y: point.y, target: evalCase.target))
        // A mark number in a non-marks run, or a missing mark, is no point.
        #expect(PointingEvalScorer.landingPoint(answer: "[POINT:#2]", mode: .raw, evalCase: evalCase, convention: .screenshotPixels) == nil)
        #expect(PointingEvalScorer.landingPoint(answer: "[POINT:#9]", mode: .marks, evalCase: evalCase, convention: .screenshotPixels) == nil)
    }

    @Test func noPointIsAMiss() {
        #expect(PointingEvalScorer.landingPoint(answer: "it's in the menu. [POINT:none]", mode: .snap, evalCase: sampleCase(), convention: .screenshotPixels) == nil)
        #expect(PointingEvalScorer.landingPoint(answer: "no tag at all", mode: .snap, evalCase: sampleCase(), convention: .screenshotPixels) == nil)
    }

    @Test func caseRoundTripsAsJSONLine() throws {
        let data = try JSONEncoder().encode(sampleCase())
        #expect(!String(decoding: data, as: UTF8.self).contains("\n"))
        #expect(try JSONDecoder().decode(PointingEvalCase.self, from: data) == sampleCase())
    }

    @Test func table() {
        let table = PointingEvalSummary.markdownTable([
            PointingEvalSummary(setup: "Claude Sonnet", mode: .snap, hits: 50, total: 60, medianSeconds: 2.04),
            PointingEvalSummary(setup: "Claude Sonnet", mode: .raw, hits: 41, total: 60, medianSeconds: 2.0),
            PointingEvalSummary(setup: "qwen3-vl:8b", mode: .marks, hits: 39, total: 60, medianSeconds: 3.31),
        ])
        #expect(table == """
        | Setup | Raw | Snap | Marks |
        |---|---|---|---|
        | Claude Sonnet | 68% (41/60, 2.0 s) | 83% (50/60, 2.0 s) | — |
        | qwen3-vl:8b | — | — | 65% (39/60, 3.3 s) |
        """)
        #expect(PointingEvalSummary.median([3, 1, 2]) == 2)
        #expect(PointingEvalSummary.median([4, 1, 2, 3]) == 2.5)
    }
}
