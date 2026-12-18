//
//  SetOfMarks.swift
//  PipCore
//
//  Set-of-marks pointing (M3.5): small local models are poor at reading
//  pixel coordinates but good at reading numbers. Every clickable element
//  from the accessibility tree gets a numbered chip drawn on the screenshot
//  and a line in a text list; the model answers [POINT:#17] and Pip flies
//  to that element's exact frame.
//

import Foundation

/// How Pip turns the model's answer into a point on screen.
public enum PointingPrecision: String, CaseIterable, Identifiable, Sendable {
    /// Marks for local models, Snap for cloud models.
    case auto
    /// The model's coordinates as they are.
    case raw
    /// Coordinates, then snapped to the nearest matching control (M3.4).
    case snap
    /// Numbered marks on the screenshot (M3.5).
    case marks

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return "Auto"
        case .raw: return "Raw"
        case .snap: return "Snap"
        case .marks: return "Marks"
        }
    }

    /// What "Auto" means for a provider.
    public func resolved(for provider: ProviderKind) -> PointingPrecision {
        guard self == .auto else { return self }
        return provider == .openAICompatible ? .marks : .snap
    }
}

/// An element that may get a mark, in AppKit global coordinates.
public struct MarkCandidate: Equatable, Sendable {
    public let frame: ScreenRect
    public let label: String
    public let role: String
    /// Index back into the caller's element list.
    public let elementIndex: Int

    public init(frame: ScreenRect, label: String, role: String, elementIndex: Int) {
        self.frame = frame
        self.label = label
        self.role = role
        self.elementIndex = elementIndex
    }
}

public struct Mark: Equatable, Sendable {
    public let number: Int
    public let candidate: MarkCandidate
    /// The element in screenshot pixels, top-left origin (where the chip is drawn).
    public let pixelX: Double
    public let pixelY: Double
    public let pixelWidth: Double
    public let pixelHeight: Double
}

public struct SetOfMarks: Equatable, Sendable {
    public let marks: [Mark]
    /// 1-based screen the marks were drawn on.
    public let screenNumber: Int

    public func mark(number: Int) -> Mark? {
        marks.first { $0.number == number }
    }

    /// The list sent with the question, one line per mark.
    public var textList: String {
        marks.map { mark in
            let role = mark.candidate.role.hasPrefix("AX") ? String(mark.candidate.role.dropFirst(2)).lowercased() : mark.candidate.role
            return "#\(mark.number) \(role) \"\(mark.candidate.label)\""
        }.joined(separator: "\n")
    }
}

public enum SetOfMarksBuilder {
    public static let maximumMarks = 150
    /// Chips need a few pixels to be readable.
    public static let minimumPixelSize = 6.0

    /// Roles worth a mark, most useful first (used when there are too many).
    static let rolePriority: [String: Int] = [
        "AXButton": 0, "AXMenuBarItem": 0, "AXPopUpButton": 0, "AXMenuButton": 0, "AXCheckBox": 0,
        "AXRadioButton": 0, "AXTab": 0, "AXLink": 0, "AXTextField": 0, "AXSearchField": 0,
        "AXComboBox": 0, "AXSlider": 0, "AXSwitch": 0, "AXToggle": 0, "AXDisclosureTriangle": 0,
        "AXSegmentedControl": 1, "AXMenuItem": 1, "AXIncrementor": 1, "AXColorWell": 1, "AXDockItem": 1,
        "AXTextArea": 1, "AXCell": 2, "AXRow": 2, "AXImage": 2, "AXStaticText": 3,
    ]

    /// Numbers the elements that are visible on `display`, in reading order.
    public static func build(candidates: [MarkCandidate], display: CapturedDisplay, screenNumber: Int) -> SetOfMarks {
        let frame = display.frame
        let scaleX = Double(display.screenshotWidth) / frame.width
        let scaleY = Double(display.screenshotHeight) / frame.height

        struct Placed { let candidate: MarkCandidate; let x, y, width, height: Double; let priority: Int }
        var placed: [Placed] = []
        for candidate in candidates {
            guard let priority = rolePriority[candidate.role] else { continue }
            let rect = candidate.frame
            // Only elements whose centre is on this display.
            let centreX = rect.x + rect.width / 2, centreY = rect.y + rect.height / 2
            guard frame.contains(x: centreX, y: centreY),
                  rect.width * rect.height <= Snapper.maximumTargetArea else { continue }
            let x = (rect.x - frame.x) * scaleX
            let y = (frame.maxY - rect.maxY) * scaleY
            let width = rect.width * scaleX, height = rect.height * scaleY
            guard width >= minimumPixelSize, height >= minimumPixelSize else { continue }
            // The same control is often exposed twice (e.g. a cell and its text).
            if placed.contains(where: { abs($0.x - x) < 2 && abs($0.y - y) < 2 && abs($0.width - width) < 2 && abs($0.height - height) < 2 }) { continue }
            placed.append(Placed(candidate: candidate, x: x, y: y, width: width, height: height, priority: priority))
        }
        // Too many: keep the most useful roles.
        if placed.count > maximumMarks {
            placed = Array(placed.enumerated()
                .sorted { ($0.element.priority, $0.offset) < ($1.element.priority, $1.offset) }
                .prefix(maximumMarks)
                .map(\.element))
        }
        // Reading order: rows of ~12 px, then left to right.
        placed.sort { a, b in
            let rowA = Int(a.y / 12), rowB = Int(b.y / 12)
            return rowA != rowB ? rowA < rowB : a.x < b.x
        }
        let marks = placed.enumerated().map { index, item in
            Mark(number: index + 1, candidate: item.candidate, pixelX: item.x, pixelY: item.y, pixelWidth: item.width, pixelHeight: item.height)
        }
        return SetOfMarks(marks: marks, screenNumber: screenNumber)
    }
}
