//
//  ScreenSource.swift
//  PipCore
//
//  One seam for screen frames (M2.2, plan §8.6). Today the only source is
//  OnDemandScreenSource (ScreenCaptureKit, one shot per question); a live
//  mode can plug in here later. KeyDownCapture moves the capture off the
//  critical path: it starts when push-to-talk goes down, not after the
//  transcript is ready.
//

import Foundation

/// One captured display.
public struct ScreenFrame: Sendable {
    public let imageData: Data
    public let label: String
    public let isCursorScreen: Bool
    public let displayWidthInPoints: Int
    public let displayHeightInPoints: Int
    /// AppKit global coordinates (bottom-left origin).
    public let displayFrame: CGRect
    public let screenshotWidthInPixels: Int
    public let screenshotHeightInPixels: Int
    public let capturedAt: Date

    public init(
        imageData: Data, label: String, isCursorScreen: Bool,
        displayWidthInPoints: Int, displayHeightInPoints: Int, displayFrame: CGRect,
        screenshotWidthInPixels: Int, screenshotHeightInPixels: Int, capturedAt: Date = Date()
    ) {
        self.imageData = imageData
        self.label = label
        self.isCursorScreen = isCursorScreen
        self.displayWidthInPoints = displayWidthInPoints
        self.displayHeightInPoints = displayHeightInPoints
        self.displayFrame = displayFrame
        self.screenshotWidthInPixels = screenshotWidthInPixels
        self.screenshotHeightInPixels = screenshotHeightInPixels
        self.capturedAt = capturedAt
    }
}

public struct FrameRequest: Sendable, Equatable {
    /// Longest side of each screenshot in pixels.
    public var maxDimension: Int
    public var jpegQuality: Double

    public init(maxDimension: Int = 1280, jpegQuality: Double = 0.8) {
        self.maxDimension = maxDimension
        self.jpegQuality = jpegQuality
    }

    /// Screenshot size for a display, keeping its aspect ratio.
    public func pixelSize(displayWidth: Int, displayHeight: Int) -> (width: Int, height: Int) {
        guard displayWidth > 0, displayHeight > 0 else { return (maxDimension, maxDimension) }
        let aspectRatio = Double(displayWidth) / Double(displayHeight)
        if displayWidth >= displayHeight {
            return (maxDimension, Int(Double(maxDimension) / aspectRatio))
        }
        return (Int(Double(maxDimension) * aspectRatio), maxDimension)
    }
}

public protocol ScreenSource: Sendable {
    /// All displays, the cursor's screen first.
    func captureFrames(_ request: FrameRequest) async throws -> [ScreenFrame]
}

/// Starts the capture on key-down so it is ready by the time the transcript
/// is. If the key was held longer than recaptureAfterHold, the screen has
/// probably changed, so it captures again on release.
public actor KeyDownCapture {
    public static let recaptureAfterHold: TimeInterval = 10

    private let source: any ScreenSource
    private let request: FrameRequest
    private var pending: Task<[ScreenFrame], Error>?
    private var keyDownAt: Date?

    public init(source: any ScreenSource, request: FrameRequest = FrameRequest()) {
        self.source = source
        self.request = request
    }

    /// Push-to-talk went down: capture now, in the background.
    public func keyDown(at date: Date = Date()) {
        pending?.cancel()
        keyDownAt = date
        let source = source, request = request
        pending = Task { try await source.captureFrames(request) }
    }

    /// The frames for this question. Re-captures if the key was held long,
    /// or if there was no key-down capture (e.g. a typed question).
    public func framesForQuestion(keyUpAt: Date = Date()) async throws -> [ScreenFrame] {
        defer { pending = nil; keyDownAt = nil }
        if let pending, let keyDownAt,
           keyUpAt.timeIntervalSince(keyDownAt) <= Self.recaptureAfterHold,
           let frames = try? await pending.value, !frames.isEmpty {
            return frames
        }
        pending?.cancel()
        return try await source.captureFrames(request)
    }

    public func cancel() {
        pending?.cancel()
        pending = nil
        keyDownAt = nil
    }
}

extension ScreenFrame {
    /// The geometry CoordinateMapper needs, as recorded at capture time.
    public var capturedDisplay: CapturedDisplay {
        CapturedDisplay(
            frame: ScreenRect(
                x: Double(displayFrame.origin.x), y: Double(displayFrame.origin.y),
                width: Double(displayFrame.size.width), height: Double(displayFrame.size.height)),
            screenshotWidth: screenshotWidthInPixels,
            screenshotHeight: screenshotHeightInPixels,
            isCursorScreen: isCursorScreen)
    }
}
