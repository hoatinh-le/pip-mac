//
//  PointTagParser.swift
//  PipCore
//
//  Parses the [POINT:x,y:label:screenN] tag Claude appends to a reply so the
//  cursor buddy knows where to fly. Moved here from CompanionManager (M1.1).
//

import Foundation

/// A pixel coordinate in the screenshot's coordinate space (origin top-left).
public struct PointCoordinate: Equatable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

/// Result of parsing a [POINT:...] tag from the end of a reply.
public struct PointTagParseResult: Equatable, Sendable {
    /// The reply with the tag removed. This is what gets spoken.
    public let spokenText: String
    /// The pixel coordinate, or nil for [POINT:none] or when there is no tag.
    public let coordinate: PointCoordinate?
    /// Short label of the element (e.g. "save button"), "none" for [POINT:none], nil without a tag.
    public let elementLabel: String?
    /// 1-based screen number from ":screenN", or nil to use the cursor's screen.
    public let screenNumber: Int?

    public init(spokenText: String, coordinate: PointCoordinate?, elementLabel: String?, screenNumber: Int?) {
        self.spokenText = spokenText
        self.coordinate = coordinate
        self.elementLabel = elementLabel
        self.screenNumber = screenNumber
    }
}

public enum PointTagParser {
    /// Matches [POINT:none], [POINT:123,456], [POINT:123,456:label] and
    /// [POINT:123,456:label:screen2], only at the very end of the reply.
    private static let pointTagPattern = #"\[POINT:(?:none|(\d+)\s*,\s*(\d+)(?::([^\]:\s][^\]:]*?))?(?::screen(\d+))?)\]\s*$"#

    public static func parse(_ responseText: String) -> PointTagParseResult {
        guard let regularExpression = try? NSRegularExpression(pattern: pointTagPattern, options: []),
              let match = regularExpression.firstMatch(
                in: responseText,
                range: NSRange(responseText.startIndex..., in: responseText)
              ),
              let tagRange = Range(match.range, in: responseText) else {
            return PointTagParseResult(spokenText: responseText, coordinate: nil, elementLabel: nil, screenNumber: nil)
        }

        let spokenText = String(responseText[..<tagRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)

        // [POINT:none] has no coordinate groups.
        guard match.numberOfRanges >= 3,
              let xRange = Range(match.range(at: 1), in: responseText),
              let yRange = Range(match.range(at: 2), in: responseText),
              let x = Double(responseText[xRange]),
              let y = Double(responseText[yRange]) else {
            return PointTagParseResult(spokenText: spokenText, coordinate: nil, elementLabel: "none", screenNumber: nil)
        }

        var elementLabel: String?
        if match.numberOfRanges >= 4, let labelRange = Range(match.range(at: 3), in: responseText) {
            elementLabel = String(responseText[labelRange]).trimmingCharacters(in: .whitespaces)
        }

        var screenNumber: Int?
        if match.numberOfRanges >= 5, let screenRange = Range(match.range(at: 4), in: responseText) {
            screenNumber = Int(responseText[screenRange])
        }

        return PointTagParseResult(
            spokenText: spokenText,
            coordinate: PointCoordinate(x: x, y: y),
            elementLabel: elementLabel,
            screenNumber: screenNumber
        )
    }
}
