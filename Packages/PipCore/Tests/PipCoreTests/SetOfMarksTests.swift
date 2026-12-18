import Testing
@testable import PipCore

struct SetOfMarksTests {

    /// MacBook: 1512x982 points, screenshot 1280x831.
    private let display = CapturedDisplay(
        frame: ScreenRect(x: 0, y: 0, width: 1512, height: 982),
        screenshotWidth: 1280, screenshotHeight: 831, isCursorScreen: true)

    /// A candidate given in top-left points, like the screen reads.
    private func element(_ x: Double, _ yTop: Double, _ w: Double, _ h: Double, _ label: String, _ role: String = "AXButton", _ index: Int = 0) -> MarkCandidate {
        MarkCandidate(frame: ScreenRect(x: x, y: 982 - yTop - h, width: w, height: h), label: label, role: role, elementIndex: index)
    }

    @Test func numbersInReadingOrderAndConvertsToPixels() throws {
        let marks = SetOfMarksBuilder.build(candidates: [
            element(300, 400, 80, 30, "Export", "AXButton", 2),
            element(115, 0, 42, 24, "File", "AXMenuBarItem", 0),
            element(157, 0, 44, 24, "Edit", "AXMenuBarItem", 1),
        ], display: display, screenNumber: 1)
        #expect(marks.marks.map(\.candidate.label) == ["File", "Edit", "Export"])
        #expect(marks.marks.map(\.number) == [1, 2, 3])
        let export = try #require(marks.mark(number: 3))
        // 300 pt * 1280/1512 ≈ 254 px; 400 pt * 831/982 ≈ 338 px.
        #expect(abs(export.pixelX - 253.97) < 0.1 && abs(export.pixelY - 338.49) < 0.1)
        #expect(export.candidate.elementIndex == 2)
    }

    @Test func textList() {
        let marks = SetOfMarksBuilder.build(candidates: [
            element(115, 0, 42, 24, "File", "AXMenuBarItem"),
            element(300, 400, 80, 30, "Export"),
        ], display: display, screenNumber: 1)
        #expect(marks.textList == "#1 menubaritem \"File\"\n#2 button \"Export\"")
    }

    @Test func skipsContainersTinyOffscreenAndDuplicates() {
        let marks = SetOfMarksBuilder.build(candidates: [
            element(0, 0, 1512, 982, "Window", "AXWindow"),
            element(0, 30, 900, 700, "Huge", "AXButton"),
            element(10, 10, 3, 3, "Tiny", "AXButton"),
            element(2000, 10, 40, 20, "Other screen", "AXButton"),
            element(50, 100, 60, 20, "Save", "AXButton"),
            element(50, 100, 60, 20, "Save", "AXStaticText"),
        ], display: display, screenNumber: 1)
        #expect(marks.marks.map(\.candidate.label) == ["Save"])
    }

    @Test func capsAt150KeepingButtonsFirst() {
        var candidates: [MarkCandidate] = []
        for i in 0..<120 { candidates.append(element(Double(i % 12) * 100, Double(i / 12) * 40 + 100, 50, 20, "text \(i)", "AXStaticText", i)) }
        for i in 0..<60 { candidates.append(element(Double(i % 12) * 100 + 60, Double(i / 12) * 40 + 600, 30, 20, "button \(i)", "AXButton", 200 + i)) }
        let marks = SetOfMarksBuilder.build(candidates: candidates, display: display, screenNumber: 1)
        #expect(marks.marks.count == 150)
        #expect(marks.marks.filter { $0.candidate.role == "AXButton" }.count == 60)
    }

    @Test func autoPrecision() {
        #expect(PointingPrecision.auto.resolved(for: .openAICompatible) == .marks)
        #expect(PointingPrecision.auto.resolved(for: .anthropic) == .snap)
        #expect(PointingPrecision.raw.resolved(for: .openAICompatible) == .raw)
    }

    @Test func marksPrompt() throws {
        let prompt = try PromptBuilder.voiceSystemPrompt(screenCount: 2, markedScreen: 1)
        #expect(prompt.contains("[POINT:#17:export]"))
        #expect(prompt.contains("screen 1"))
        let plain = try PromptBuilder.voiceSystemPrompt(screenCount: 1)
        #expect(!plain.contains("numbered marks"))
    }
}
