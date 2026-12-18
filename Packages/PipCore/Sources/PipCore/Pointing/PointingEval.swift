//
//  PointingEval.swift
//  PipCore
//
//  The pointing eval (M3.6): how often the buddy lands on the right control.
//  A case is one captured screen, a question, and the ground-truth box (the
//  accessibility frame of the element the user named). An answer is a hit
//  when its point, after the same mapping/snapping/marks the app uses, lies
//  inside that box (plus a few points of grace).
//

import Foundation

/// A rectangle in AppKit global points, as stored in cases.jsonl.
public struct EvalRect: Codable, Equatable, Sendable {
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

    public init(_ rect: ScreenRect) {
        self.init(x: rect.x, y: rect.y, width: rect.width, height: rect.height)
    }

    public var screenRect: ScreenRect { ScreenRect(x: x, y: y, width: width, height: height) }
}

/// One element of the accessibility snapshot taken with the screenshot.
public struct EvalElement: Codable, Equatable, Sendable {
    public var label: String
    public var role: String
    public var frame: EvalRect

    public init(label: String, role: String, frame: EvalRect) {
        self.label = label
        self.role = role
        self.frame = frame
    }
}

/// One line of cases.jsonl.
public struct PointingEvalCase: Codable, Equatable, Sendable {
    public var id: String
    public var app: String
    public var question: String
    /// The element's name as the user typed it.
    public var targetName: String
    /// Screenshot file, relative to the cases folder.
    public var image: String
    /// The captured display, AppKit global points.
    public var display: EvalRect
    public var screenshotWidth: Int
    public var screenshotHeight: Int
    /// Ground truth, AppKit global points.
    public var target: EvalRect
    /// Accessibility snapshot of the front app (for snap and marks).
    public var elements: [EvalElement]
    public var capturedAt: String

    public init(id: String, app: String, question: String, targetName: String, image: String,
                display: EvalRect, screenshotWidth: Int, screenshotHeight: Int,
                target: EvalRect, elements: [EvalElement], capturedAt: String) {
        self.id = id
        self.app = app
        self.question = question
        self.targetName = targetName
        self.image = image
        self.display = display
        self.screenshotWidth = screenshotWidth
        self.screenshotHeight = screenshotHeight
        self.target = target
        self.elements = elements
        self.capturedAt = capturedAt
    }

    public var capturedDisplay: CapturedDisplay {
        CapturedDisplay(frame: display.screenRect, screenshotWidth: screenshotWidth, screenshotHeight: screenshotHeight, isCursorScreen: true)
    }

    public var snapCandidates: [SnapCandidate] {
        elements.enumerated().map { SnapCandidate(frame: $1.frame.screenRect, label: $1.label, role: $1.role, elementIndex: $0) }
    }

    public var markCandidates: [MarkCandidate] {
        elements.enumerated().map { MarkCandidate(frame: $1.frame.screenRect, label: $1.label, role: $1.role, elementIndex: $0) }
    }

    /// The marks the app would draw for this screen.
    public var setOfMarks: SetOfMarks {
        SetOfMarksBuilder.build(candidates: markCandidates, display: capturedDisplay, screenNumber: 1)
    }
}

public enum PointingEvalMode: String, CaseIterable, Codable, Sendable {
    case raw, snap, marks

    public var precision: PointingPrecision {
        switch self {
        case .raw: return .raw
        case .snap: return .snap
        case .marks: return .marks
        }
    }
}

public enum PointingEvalScorer {
    /// Points of grace around the target (the buddy's tip is ~4 pt wide).
    public static let tolerance = 4.0

    public static func isHit(x: Double, y: Double, target: EvalRect) -> Bool {
        Snapper.distanceFromPoint(x: x, y: y, to: target.screenRect) <= tolerance
    }

    /// Where the buddy would land for this answer, the way the app does it:
    /// the first [POINT] tag; marks go to the element's centre; coordinates
    /// are mapped, then snapped unless the mode is raw. nil = no point.
    public static func landingPoint(answer: String, mode: PointingEvalMode, evalCase: PointingEvalCase,
                                    convention: CoordinateConvention) -> (x: Double, y: Double)? {
        let firstTag = TagStreamParser.parse(answer).lazy.compactMap { event -> PointTag? in
            if case .point(let tag) = event { return tag }
            return nil
        }.first
        guard let tag = firstTag else { return nil }
        switch tag.target {
        case .none:
            return nil
        case .mark(let number):
            guard mode == .marks, let mark = evalCase.setOfMarks.mark(number: number) else { return nil }
            let frame = mark.candidate.frame
            return (frame.x + frame.width / 2, frame.y + frame.height / 2)
        case .coordinate(let x, let y):
            guard let mapped = CoordinateMapper.map(x: x, y: y, convention: convention, screenNumber: nil,
                                                    displays: [evalCase.capturedDisplay]) else { return nil }
            if mode != .raw, let snap = Snapper.snap(x: mapped.x, y: mapped.y, modelLabel: tag.label, candidates: evalCase.snapCandidates) {
                return (snap.x, snap.y)
            }
            return (mapped.x, mapped.y)
        }
    }
}

/// One setup × mode result, for the table in docs/eval.md.
public struct PointingEvalSummary: Equatable, Sendable {
    public var setup: String
    public var mode: PointingEvalMode
    public var hits: Int
    public var total: Int
    public var medianSeconds: Double

    public init(setup: String, mode: PointingEvalMode, hits: Int, total: Int, medianSeconds: Double) {
        self.setup = setup
        self.mode = mode
        self.hits = hits
        self.total = total
        self.medianSeconds = medianSeconds
    }

    public var percent: Int { total == 0 ? 0 : Int((Double(hits) / Double(total) * 100).rounded()) }

    public static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return 0 }
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    /// | Setup | Raw | Snap | Marks |, one row per setup.
    public static func markdownTable(_ summaries: [PointingEvalSummary]) -> String {
        var setups: [String] = []
        for summary in summaries where !setups.contains(summary.setup) { setups.append(summary.setup) }
        var lines = ["| Setup | Raw | Snap | Marks |", "|---|---|---|---|"]
        for setup in setups {
            let cells = PointingEvalMode.allCases.map { mode -> String in
                guard let s = summaries.first(where: { $0.setup == setup && $0.mode == mode }) else { return "—" }
                return "\(s.percent)% (\(s.hits)/\(s.total), \(String(format: "%.1f", s.medianSeconds)) s)"
            }
            lines.append("| \(setup) | " + cells.joined(separator: " | ") + " |")
        }
        return lines.joined(separator: "\n")
    }
}
