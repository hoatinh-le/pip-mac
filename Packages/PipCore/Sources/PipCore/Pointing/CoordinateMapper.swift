//
//  CoordinateMapper.swift
//  PipCore
//
//  From the numbers a model writes in [POINT:x,y] to a point on the Mac's
//  screen (M3.2, plan §4.4). Uses only what was recorded when the screenshot
//  was taken, so a window moving afterwards cannot skew the maths.
//
//  Spaces involved:
//  - model space: screenshot pixels (Claude) or 0...1000 (Qwen3-VL);
//  - screenshot pixels: top-left origin, e.g. 1280x831;
//  - display points: the display's size in points, e.g. 1512x982;
//  - AppKit global: bottom-left origin of the main display, y up. Displays
//    left of or below the main one have negative origins.
//

/// A rectangle in AppKit global coordinates (Doubles, so it is the same on Linux).
public struct ScreenRect: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var maxX: Double { x + width }
    public var maxY: Double { y + height }

    public func contains(x pointX: Double, y pointY: Double) -> Bool {
        pointX >= x && pointX < maxX && pointY >= y && pointY < maxY
    }
}

/// What the mapper needs from one captured display.
public struct CapturedDisplay: Equatable, Sendable {
    /// The display's frame in AppKit global coordinates (points).
    public let frame: ScreenRect
    public let screenshotWidth: Int
    public let screenshotHeight: Int
    public let isCursorScreen: Bool

    public init(frame: ScreenRect, screenshotWidth: Int, screenshotHeight: Int, isCursorScreen: Bool) {
        self.frame = frame
        self.screenshotWidth = screenshotWidth
        self.screenshotHeight = screenshotHeight
        self.isCursorScreen = isCursorScreen
    }
}

public struct MappedPoint: Equatable, Sendable {
    /// AppKit global coordinates.
    public let x: Double
    public let y: Double
    /// Index into the captured displays.
    public let displayIndex: Int
    /// True when the model's numbers were outside the image and got clamped.
    public let wasClamped: Bool
}

public enum CoordinateMapper {

    /// Maps a model coordinate to AppKit global coordinates.
    /// - screenNumber: 1-based from ":screenN"; nil means the cursor's screen
    ///   (or the first one). Returns nil if that display was not captured.
    public static func map(
        x modelX: Double,
        y modelY: Double,
        convention: CoordinateConvention,
        screenNumber: Int?,
        displays: [CapturedDisplay]
    ) -> MappedPoint? {
        guard let displayIndex = targetDisplayIndex(screenNumber: screenNumber, displays: displays) else { return nil }
        let display = displays[displayIndex]
        let imageWidth = Double(display.screenshotWidth)
        let imageHeight = Double(display.screenshotHeight)
        guard imageWidth > 0, imageHeight > 0, display.frame.width > 0, display.frame.height > 0,
              modelX.isFinite, modelY.isFinite else { return nil }

        // 1. Model space -> screenshot pixels.
        let pixel = convention.screenshotPixelPoint(x: modelX, y: modelY, imageWidth: imageWidth, imageHeight: imageHeight)
        // 2. Keep it on the image.
        let clampedX = min(max(pixel.x, 0), imageWidth)
        let clampedY = min(max(pixel.y, 0), imageHeight)
        let wasClamped = clampedX != pixel.x || clampedY != pixel.y
        // 3. Screenshot pixels -> display points (top-left origin).
        let localX = clampedX * display.frame.width / imageWidth
        let localYFromTop = clampedY * display.frame.height / imageHeight
        // 4. Flip y and add the display's origin -> AppKit global.
        return MappedPoint(
            x: display.frame.x + localX,
            y: display.frame.y + display.frame.height - localYFromTop,
            displayIndex: displayIndex,
            wasClamped: wasClamped
        )
    }

    /// ":screenN" if it names a captured display, else the cursor's screen, else the first.
    public static func targetDisplayIndex(screenNumber: Int?, displays: [CapturedDisplay]) -> Int? {
        guard !displays.isEmpty else { return nil }
        if let screenNumber {
            guard screenNumber >= 1, screenNumber <= displays.count else { return nil }
            return screenNumber - 1
        }
        return displays.firstIndex(where: \.isCursorScreen) ?? 0
    }
}
