//
//  Snapper.swift
//  PipCore
//
//  Accessibility snapping (M3.4, plan §4.5): models aim roughly; the real
//  button is often 10-30 pt away. Given the elements found around the
//  model's point (from the accessibility tree), pick the one the model most
//  likely meant and land on its centre.
//
//  score = 0.6 × label match + 0.4 × closeness; snap only when score ≥ 0.7.
//  Without a label, snap only to a small element that contains the point.
//

import Foundation

public struct SnapCandidate: Equatable, Sendable {
    /// AppKit global coordinates.
    public let frame: ScreenRect
    /// Title, description or value as read from accessibility.
    public let label: String
    /// e.g. "AXButton".
    public let role: String
    /// Opaque index back into the caller's element list (to keep the real element).
    public let elementIndex: Int

    public init(frame: ScreenRect, label: String, role: String, elementIndex: Int) {
        self.frame = frame
        self.label = label
        self.role = role
        self.elementIndex = elementIndex
    }
}

public struct SnapResult: Equatable, Sendable {
    public let candidate: SnapCandidate
    public let score: Double
    /// The element's centre (AppKit global).
    public let x: Double
    public let y: Double
}

public enum Snapper {
    public static let threshold = 0.7
    /// Beyond this distance (points) from the model's point, closeness is 0.
    public static let searchRadius = 60.0
    /// Elements bigger than this are containers (windows, groups), never targets.
    public static let maximumTargetArea = 400.0 * 200.0

    /// Roles that can be clicked or read; containers are skipped.
    public static let targetRoles: Set<String> = [
        "AXButton", "AXMenuBarItem", "AXMenuItem", "AXCheckBox", "AXRadioButton", "AXPopUpButton",
        "AXMenuButton", "AXTextField", "AXSearchField", "AXComboBox", "AXSlider", "AXTab", "AXLink",
        "AXDisclosureTriangle", "AXSwitch", "AXToggle", "AXSegmentedControl", "AXIncrementor",
        "AXStaticText", "AXImage", "AXCell", "AXRow", "AXTextArea", "AXColorWell", "AXDockItem",
    ]

    public static func snap(x: Double, y: Double, modelLabel: String?, candidates: [SnapCandidate]) -> SnapResult? {
        let usable = candidates.filter { candidate in
            targetRoles.contains(candidate.role)
                && candidate.frame.width >= 2 && candidate.frame.height >= 2
                && candidate.frame.width * candidate.frame.height <= maximumTargetArea
        }
        let label = modelLabel?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        var best: SnapResult?
        for candidate in usable {
            let distance = distanceFromPoint(x: x, y: y, to: candidate.frame)
            let closeness = max(0, 1 - distance / searchRadius)
            let score: Double
            if label.isEmpty {
                // No label: only an element right under the point.
                guard distance == 0 else { continue }
                score = closeness
            } else {
                score = 0.6 * labelSimilarity(label, candidate.label) + 0.4 * closeness
            }
            guard score >= threshold else { continue }
            let isBetter: Bool
            if let current = best {
                // Ties go to the smaller element (the leaf, not its group).
                isBetter = score > current.score + 1e-9
                    || (abs(score - current.score) <= 1e-9 && area(candidate.frame) < area(current.candidate.frame))
            } else {
                isBetter = true
            }
            if isBetter {
                best = SnapResult(candidate: candidate, score: score,
                                  x: candidate.frame.x + candidate.frame.width / 2,
                                  y: candidate.frame.y + candidate.frame.height / 2)
            }
        }
        return best
    }

    /// 0 inside the rectangle, else the distance to its nearest edge.
    public static func distanceFromPoint(x: Double, y: Double, to rect: ScreenRect) -> Double {
        let dx = max(rect.x - x, 0, x - rect.maxX)
        let dy = max(rect.y - y, 0, y - rect.maxY)
        return (dx * dx + dy * dy).squareRoot()
    }

    /// 0...1: 1 when one contains the other ("wi-fi" vs "Wi-Fi switch"),
    /// otherwise the share of the model's words found in the element's label.
    public static func labelSimilarity(_ modelLabel: String, _ elementLabel: String) -> Double {
        let a = normalized(modelLabel), b = normalized(elementLabel)
        guard !a.isEmpty, !b.isEmpty else { return 0 }
        // Whole-word containment, so "file" does not match "profile".
        let paddedA = " " + a + " ", paddedB = " " + b + " "
        if a == b || paddedB.contains(paddedA) || paddedA.contains(paddedB) { return 1 }
        let modelWords = Set(words(a)).subtracting(genericWords)
        let elementWords = Set(words(b))
        guard !modelWords.isEmpty else { return 0 }
        return Double(modelWords.intersection(elementWords).count) / Double(modelWords.count)
    }

    /// Words a model adds that an element's own label rarely has.
    static let genericWords: Set<String> = ["button", "menu", "icon", "the", "tab", "field", "switch", "toggle", "link", "item", "bar"]

    private static func normalized(_ text: String) -> String {
        let lowered = text.lowercased().replacingOccurrences(of: "-", with: "")
        return lowered.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " ")
    }

    private static func words(_ text: String) -> [String] {
        text.split(separator: " ").map(String.init)
    }

    private static func area(_ rect: ScreenRect) -> Double { rect.width * rect.height }
}
