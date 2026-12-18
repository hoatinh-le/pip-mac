import Testing
@testable import PipCore

struct CoordinateMapperTests {

    /// MacBook Pro 14": 1512x982 points, screenshot 1280x831.
    private let macBook = CapturedDisplay(
        frame: ScreenRect(x: 0, y: 0, width: 1512, height: 982),
        screenshotWidth: 1280, screenshotHeight: 831, isCursorScreen: true)

    private func close(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.6 }

    @Test func macBookExample() throws {
        // The middle of the screenshot is the middle of the screen.
        let middle = try #require(CoordinateMapper.map(x: 640, y: 415.5, convention: .screenshotPixels, screenNumber: nil, displays: [macBook]))
        #expect(close(middle.x, 756) && close(middle.y, 491))
        // Top-left pixel -> top-left corner in AppKit (y = height).
        let topLeft = try #require(CoordinateMapper.map(x: 0, y: 0, convention: .screenshotPixels, screenNumber: nil, displays: [macBook]))
        #expect(topLeft.x == 0 && topLeft.y == 982)
        // A menu bar item at (285, 11) px.
        let menu = try #require(CoordinateMapper.map(x: 285, y: 11, convention: .screenshotPixels, screenNumber: nil, displays: [macBook]))
        #expect(close(menu.x, 336.7) && close(menu.y, 969))
        #expect(!menu.wasClamped)
    }

    @Test func normalized1000() throws {
        let point = try #require(CoordinateMapper.map(x: 500, y: 500, convention: .normalized1000, screenNumber: nil, displays: [macBook]))
        #expect(close(point.x, 756) && close(point.y, 491))
        let bottomRight = try #require(CoordinateMapper.map(x: 1000, y: 1000, convention: .normalized1000, screenNumber: nil, displays: [macBook]))
        #expect(close(bottomRight.x, 1512) && close(bottomRight.y, 0))
    }

    @Test func clamping() throws {
        let point = try #require(CoordinateMapper.map(x: 5000, y: -40, convention: .screenshotPixels, screenNumber: nil, displays: [macBook]))
        #expect(point.wasClamped)
        #expect(point.x == 1512 && point.y == 982)
    }

    /// Three monitors: a 1920x1080 one LEFT of the MacBook (negative x),
    /// the MacBook (main), and a 2560x1440 one BELOW-left (negative y).
    private var threeMonitors: [CapturedDisplay] {
        [
            CapturedDisplay(frame: ScreenRect(x: -1920, y: 0, width: 1920, height: 1080), screenshotWidth: 1280, screenshotHeight: 720, isCursorScreen: true),
            macBook,
            CapturedDisplay(frame: ScreenRect(x: -1000, y: -1440, width: 2560, height: 1440), screenshotWidth: 1280, screenshotHeight: 720, isCursorScreen: false),
        ].map { display in
            // Only the first is the cursor screen.
            display.frame == macBook.frame
                ? CapturedDisplay(frame: display.frame, screenshotWidth: display.screenshotWidth, screenshotHeight: display.screenshotHeight, isCursorScreen: false)
                : display
        }
    }

    @Test func noScreenNumberUsesTheCursorScreen() throws {
        let point = try #require(CoordinateMapper.map(x: 0, y: 0, convention: .screenshotPixels, screenNumber: nil, displays: threeMonitors))
        #expect(point.displayIndex == 0)
        #expect(point.x == -1920 && point.y == 1080)
    }

    @Test func leftMonitorWithNegativeX() throws {
        let point = try #require(CoordinateMapper.map(x: 640, y: 360, convention: .screenshotPixels, screenNumber: 1, displays: threeMonitors))
        #expect(point.x == -960 && point.y == 540)
        let display = threeMonitors[0].frame
        #expect(display.contains(x: point.x, y: point.y))
    }

    @Test func secondScreenIsTheMacBook() throws {
        let point = try #require(CoordinateMapper.map(x: 1280, y: 831, convention: .screenshotPixels, screenNumber: 2, displays: threeMonitors))
        #expect(point.displayIndex == 1)
        #expect(close(point.x, 1512) && close(point.y, 0))
    }

    @Test func monitorBelowWithNegativeY() throws {
        let point = try #require(CoordinateMapper.map(x: 640, y: 360, convention: .screenshotPixels, screenNumber: 3, displays: threeMonitors))
        #expect(point.x == -1000 + 1280 && point.y == -1440 + 720)
        let bottomLeft = try #require(CoordinateMapper.map(x: 0, y: 720, convention: .screenshotPixels, screenNumber: 3, displays: threeMonitors))
        #expect(bottomLeft.x == -1000 && bottomLeft.y == -1440)
    }

    @Test func everyMappedPointLandsOnItsDisplay() throws {
        for (index, display) in threeMonitors.enumerated() {
            for (x, y) in [(1.0, 1.0), (500.0, 300.0), (1279.0, 719.0)] {
                let point = try #require(CoordinateMapper.map(x: x, y: y, convention: .screenshotPixels, screenNumber: index + 1, displays: threeMonitors))
                #expect(display.frame.contains(x: point.x, y: point.y), "screen \(index + 1) (\(x), \(y))")
            }
        }
    }

    @Test func missingDisplay() {
        #expect(CoordinateMapper.map(x: 1, y: 1, convention: .screenshotPixels, screenNumber: 4, displays: threeMonitors) == nil)
        #expect(CoordinateMapper.map(x: 1, y: 1, convention: .screenshotPixels, screenNumber: 0, displays: threeMonitors) == nil)
        #expect(CoordinateMapper.map(x: 1, y: 1, convention: .screenshotPixels, screenNumber: nil, displays: []) == nil)
    }

    @Test func noCursorScreenFallsBackToTheFirst() {
        let displays = [CapturedDisplay(frame: ScreenRect(x: 0, y: 0, width: 100, height: 100), screenshotWidth: 100, screenshotHeight: 100, isCursorScreen: false)]
        #expect(CoordinateMapper.targetDisplayIndex(screenNumber: nil, displays: displays) == 0)
    }

    @Test func badNumbers() {
        #expect(CoordinateMapper.map(x: .nan, y: 1, convention: .screenshotPixels, screenNumber: nil, displays: [macBook]) == nil)
        let zeroImage = CapturedDisplay(frame: macBook.frame, screenshotWidth: 0, screenshotHeight: 0, isCursorScreen: true)
        #expect(CoordinateMapper.map(x: 1, y: 1, convention: .screenshotPixels, screenNumber: nil, displays: [zeroImage]) == nil)
    }
}
