import Foundation
import Testing
@testable import PipCore

/// Counts captures and stamps each frame with the capture number.
private actor FakeScreenSource: ScreenSource {
    private(set) var captureCount = 0
    var shouldFail = false

    func setShouldFail(_ value: Bool) { shouldFail = value }

    func captureFrames(_ request: FrameRequest) async throws -> [ScreenFrame] {
        captureCount += 1
        if shouldFail { throw CancellationError() }
        return [ScreenFrame(
            imageData: Data([UInt8(captureCount)]), label: "screen \(captureCount)", isCursorScreen: true,
            displayWidthInPoints: 1512, displayHeightInPoints: 982,
            displayFrame: CGRect(origin: CGPoint(x: 0.0, y: 0.0), size: CGSize(width: 1512.0, height: 982.0)),
            screenshotWidthInPixels: 1280, screenshotHeightInPixels: 831)]
    }
}

struct ScreenSourceTests {

    @Test func keyDownFrameIsReused() async throws {
        let source = FakeScreenSource()
        let capture = KeyDownCapture(source: source)
        let start = Date()
        await capture.keyDown(at: start)
        let frames = try await capture.framesForQuestion(keyUpAt: start.addingTimeInterval(3))
        #expect(frames.first?.label == "screen 1")
        #expect(await source.captureCount == 1)
    }

    @Test func longHoldRecapturesOnRelease() async throws {
        let source = FakeScreenSource()
        let capture = KeyDownCapture(source: source)
        let start = Date()
        await capture.keyDown(at: start)
        // The user talks for a while: the key-down capture has finished.
        try await Task.sleep(nanoseconds: 50_000_000)
        let frames = try await capture.framesForQuestion(keyUpAt: start.addingTimeInterval(12))
        #expect(frames.first?.label == "screen 2")
        #expect(await source.captureCount == 2)
    }

    @Test func noKeyDownCapturesFresh() async throws {
        let source = FakeScreenSource()
        let capture = KeyDownCapture(source: source)
        let frames = try await capture.framesForQuestion()
        #expect(frames.count == 1)
        #expect(await source.captureCount == 1)
        // The pending frame is used once only.
        _ = try await capture.framesForQuestion()
        #expect(await source.captureCount == 2)
    }

    @Test func failedKeyDownCaptureIsRetried() async throws {
        let source = FakeScreenSource()
        await source.setShouldFail(true)
        let capture = KeyDownCapture(source: source)
        await capture.keyDown()
        try? await Task.sleep(nanoseconds: 50_000_000)
        await source.setShouldFail(false)
        let frames = try await capture.framesForQuestion()
        #expect(frames.first?.label == "screen 2")
    }

    @Test func pixelSizeKeepsAspect() {
        let request = FrameRequest()
        let landscape = request.pixelSize(displayWidth: 1512, displayHeight: 982)
        #expect(landscape.width == 1280 && landscape.height == 831)
        let portrait = request.pixelSize(displayWidth: 1080, displayHeight: 1920)
        #expect(portrait.width == 720 && portrait.height == 1280)
    }
}
