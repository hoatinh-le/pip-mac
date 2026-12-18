import Testing
@testable import PipCore

struct SnapperTests {

    private func candidate(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ label: String, _ role: String = "AXButton", index: Int = 0) -> SnapCandidate {
        SnapCandidate(frame: ScreenRect(x: x, y: y, width: w, height: h), label: label, role: role, elementIndex: index)
    }

    @Test func snapsToTheLabelledButtonNearby() throws {
        // The model aimed 20 pt left of the Share button.
        let share = candidate(500, 900, 28, 24, "Share", index: 1)
        let tabs = candidate(540, 900, 28, 24, "Show tab overview", index: 2)
        let result = try #require(Snapper.snap(x: 480, y: 912, modelLabel: "share button", candidates: [tabs, share]))
        #expect(result.candidate.elementIndex == 1)
        #expect(result.x == 514 && result.y == 912)
    }

    @Test func wifiSwitch() throws {
        let wifiSwitch = candidate(900, 700, 38, 22, "Wi-Fi", "AXCheckBox", index: 7)
        let bluetooth = candidate(900, 650, 38, 22, "Bluetooth", "AXCheckBox", index: 8)
        let result = try #require(Snapper.snap(x: 905, y: 705, modelLabel: "wifi switch", candidates: [bluetooth, wifiSwitch]))
        #expect(result.candidate.elementIndex == 7)
    }

    @Test func noSnapWhenNothingMatches() {
        let other = candidate(100, 100, 30, 20, "Bookmarks")
        #expect(Snapper.snap(x: 105, y: 105, modelLabel: "export", candidates: [other]) == nil)
    }

    @Test func farAwayLabelMatchIsNotEnough() {
        // Right label but 200 pt away: 0.6 × 1 + 0.4 × 0 = 0.6 < 0.7.
        let export = candidate(800, 100, 40, 20, "Export")
        #expect(Snapper.snap(x: 500, y: 100, modelLabel: "export", candidates: [export]) == nil)
    }

    @Test func containersAreNeverTargets() {
        let window = candidate(0, 0, 1200, 800, "Export", "AXWindow")
        let group = candidate(0, 0, 300, 300, "Export", "AXGroup")
        #expect(Snapper.snap(x: 10, y: 10, modelLabel: "export", candidates: [window, group]) == nil)
        let huge = candidate(0, 0, 900, 700, "Export")
        #expect(Snapper.snap(x: 10, y: 10, modelLabel: "export", candidates: [huge]) == nil)
    }

    @Test func withoutALabelOnlyTheElementUnderThePoint() throws {
        let under = candidate(10, 10, 20, 20, "Something", index: 3)
        let near = candidate(40, 10, 20, 20, "Other", index: 4)
        let result = try #require(Snapper.snap(x: 15, y: 15, modelLabel: nil, candidates: [near, under]))
        #expect(result.candidate.elementIndex == 3)
        #expect(Snapper.snap(x: 35, y: 15, modelLabel: nil, candidates: [near, under]) == nil)
    }

    @Test func tiesGoToTheSmallerElement() throws {
        let row = candidate(0, 0, 300, 30, "Export", "AXRow", index: 1)
        let cell = candidate(10, 5, 60, 20, "Export", "AXCell", index: 2)
        let result = try #require(Snapper.snap(x: 20, y: 10, modelLabel: "export", candidates: [row, cell]))
        #expect(result.candidate.elementIndex == 2)
    }

    @Test func labelSimilarity() {
        #expect(Snapper.labelSimilarity("file", "File") == 1)
        #expect(Snapper.labelSimilarity("file menu", "File") == 1)
        #expect(Snapper.labelSimilarity("file", "Profile") == 0)
        #expect(Snapper.labelSimilarity("wi-fi", "Wi-Fi") == 1)
        #expect(Snapper.labelSimilarity("color inspector button", "Show the color inspector") == 1)
        #expect(Snapper.labelSimilarity("save as copy", "Save") == 1)
        #expect(Snapper.labelSimilarity("", "Save") == 0)
    }

    @Test func distance() {
        let rect = ScreenRect(x: 10, y: 10, width: 10, height: 10)
        #expect(Snapper.distanceFromPoint(x: 15, y: 15, to: rect) == 0)
        #expect(Snapper.distanceFromPoint(x: 25, y: 15, to: rect) == 5)
        #expect(Snapper.distanceFromPoint(x: 23, y: 24, to: rect) == 5)
    }
}
