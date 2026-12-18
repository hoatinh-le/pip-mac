//
//  AXInspector.swift
//  PipCore (macOS only; shared by the app and Tools/PointingEval)
//
//  Reads the accessibility tree around a point (M3.4, plan §4.5) so Snapper
//  can land the buddy on the real control. Within a 50 ms / 2000-element
//  budget: the element under the point, a few parents up, and everything
//  inside the nearest parents. Chromium/Electron apps only build their tree
//  when asked, so AXManualAccessibility is switched on for them.
//
//  Uses the Accessibility permission Pip already has; reads, never clicks.
//

#if canImport(AppKit)
import AppKit
import ApplicationServices

/// The real accessibility element Pip snapped to. Kept so a later version
/// (M9) can act on what it points at; today it is only read.
public struct AXElementReference: @unchecked Sendable {
    public let element: AXUIElement
    public init(element: AXUIElement) { self.element = element }
}

@MainActor
public enum AXInspector {
    public static let timeBudget: TimeInterval = 0.05
    public static let nodeBudget = 2000
    private static let parentLevels = 4

    public struct Inspection {
        public let candidates: [SnapCandidate]
        public let elements: [AXUIElement]
        public init(candidates: [SnapCandidate], elements: [AXUIElement]) {
            self.candidates = candidates
            self.elements = elements
        }
    }

    /// Elements around an AppKit global point.
    public static func inspect(aroundAppKitPoint point: CGPoint) -> Inspection {
        guard AXIsProcessTrusted() else { return Inspection(candidates: [], elements: []) }
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 0.02)

        // The accessibility API uses top-left-origin coordinates of the main display.
        let mainHeight = NSScreen.screens.first?.frame.height ?? 0
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(mainHeight - point.y), &hit) == .success,
              let hitElement = hit else {
            return Inspection(candidates: [], elements: [])
        }
        enableManualAccessibilityIfChromium(for: hitElement)
        // The first query to an app can be slow; the budget covers the scan.
        let deadline = Date().addingTimeInterval(timeBudget)

        // Walk up a few parents; scan the highest one's subtree.
        var scanRoot = hitElement
        var chain = [hitElement]
        for _ in 0..<parentLevels {
            guard let parent = copyElement(scanRoot, kAXParentAttribute), role(of: parent) != kAXApplicationRole as String else { break }
            scanRoot = parent
            chain.append(parent)
            if role(of: parent) == kAXWindowRole as String { break }
        }

        var candidates: [SnapCandidate] = []
        var elements: [AXUIElement] = []
        var queue: [AXUIElement] = [scanRoot]
        var visited = 0
        while !queue.isEmpty, visited < nodeBudget, Date() < deadline {
            let element = queue.removeFirst()
            visited += 1
            // One round trip per element (Chromium answers slowly).
            let attributes = batchAttributes(of: element)
            if let frame = attributes.frame.map({ appKitFrame(position: $0.origin, size: $0.size, mainHeight: mainHeight) }) {
                // Skip subtrees far from the point (whole sidebars, other panes).
                let distance = Snapper.distanceFromPoint(x: Double(point.x), y: Double(point.y), to: frame)
                if distance > Snapper.searchRadius * 3 && frame.width * frame.height < Snapper.maximumTargetArea { continue }
                if !attributes.label.isEmpty {
                    candidates.append(SnapCandidate(frame: frame, label: attributes.label, role: attributes.role, elementIndex: elements.count))
                    elements.append(element)
                }
            }
            queue.append(contentsOf: attributes.children.prefix(200))
        }
        return Inspection(candidates: candidates, elements: elements)
    }

    /// Every labelled element of the frontmost app's menu bar and focused
    /// window, for set-of-marks (M3.5). Bigger budget: it runs once per question.
    public static func inspectFrontmostApp(timeBudget: TimeInterval = 0.15, nodeBudget: Int = 3000) -> (candidates: [MarkCandidate], elements: [AXUIElement]) {
        guard AXIsProcessTrusted(),
              let app = NSWorkspace.shared.frontmostApplication,
              app.bundleIdentifier != Bundle.main.bundleIdentifier else { return ([], []) }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 0.05)
        enableManualAccessibilityIfChromium(for: appElement)
        let mainHeight = NSScreen.screens.first?.frame.height ?? 0
        let deadline = Date().addingTimeInterval(timeBudget)

        var queue: [AXUIElement] = []
        if let menuBar = copyElement(appElement, kAXMenuBarAttribute) { queue.append(menuBar) }
        if let window = copyElement(appElement, kAXFocusedWindowAttribute) { queue.append(window) }

        var candidates: [MarkCandidate] = []
        var elements: [AXUIElement] = []
        var visited = 0
        while !queue.isEmpty, visited < nodeBudget, Date() < deadline {
            let element = queue.removeFirst()
            visited += 1
            let attributes = batchAttributes(of: element)
            if let frame = attributes.frame, !attributes.label.isEmpty {
                candidates.append(MarkCandidate(
                    frame: appKitFrame(position: frame.origin, size: frame.size, mainHeight: mainHeight),
                    label: attributes.label, role: attributes.role, elementIndex: elements.count))
                elements.append(element)
            }
            // A menu bar item's children are its closed menu: not on screen.
            if attributes.role != kAXMenuBarItemRole as String {
                queue.append(contentsOf: attributes.children.prefix(300))
            }
        }
        return (candidates, elements)
    }

    /// The labelled element under an AppKit global point (the eval's ground
    /// truth: the user hovers the element). Walks up a few parents when the
    /// hit is an unlabelled leaf, e.g. the image inside a button.
    public static func labelledElement(atAppKitPoint point: CGPoint) -> EvalElement? {
        guard AXIsProcessTrusted() else { return nil }
        let systemWide = AXUIElementCreateSystemWide()
        let mainHeight = NSScreen.screens.first?.frame.height ?? 0
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(mainHeight - point.y), &hit) == .success,
              var element = hit else { return nil }
        for _ in 0..<4 {
            let attributes = batchAttributes(of: element)
            if !attributes.label.isEmpty, let frame = attributes.frame {
                return EvalElement(label: attributes.label, role: attributes.role,
                                   frame: EvalRect(appKitFrame(position: frame.origin, size: frame.size, mainHeight: mainHeight)))
            }
            guard let parent = copyElement(element, kAXParentAttribute) else { break }
            element = parent
        }
        return nil
    }

    // MARK: - Attributes

    private static func copyValue(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }

    private static func copyElement(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let value = copyValue(element, attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func copyArray(_ element: AXUIElement, _ attribute: String) -> [AXUIElement]? {
        copyValue(element, attribute) as? [AXUIElement]
    }

    private static func role(of element: AXUIElement) -> String? {
        copyValue(element, kAXRoleAttribute) as? String
    }

    private static let batchedAttributeNames = [
        kAXRoleAttribute, kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute, kAXHelpAttribute,
        kAXPositionAttribute, kAXSizeAttribute, kAXChildrenAttribute,
    ] as CFArray

    private struct BatchedAttributes {
        var role = ""
        var label = ""
        var frame: CGRect?
        var children: [AXUIElement] = []
    }

    private static func batchAttributes(of element: AXUIElement) -> BatchedAttributes {
        var result = BatchedAttributes()
        var valuesRef: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(element, batchedAttributeNames, AXCopyMultipleAttributeOptions(), &valuesRef) == .success,
              let values = valuesRef as? [AnyObject], values.count == 8 else { return result }
        result.role = values[0] as? String ?? ""
        for index in 1...4 {
            if let text = values[index] as? String {
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty && trimmed.count <= 80 { result.label = trimmed; break }
            }
        }
        var position = CGPoint.zero
        var size = CGSize.zero
        if CFGetTypeID(values[5]) == AXValueGetTypeID(), CFGetTypeID(values[6]) == AXValueGetTypeID(),
           AXValueGetValue(values[5] as! AXValue, .cgPoint, &position),
           AXValueGetValue(values[6] as! AXValue, .cgSize, &size) {
            result.frame = CGRect(origin: position, size: size)
        }
        result.children = values[7] as? [AXUIElement] ?? []
        return result
    }

    /// Top-left origin (accessibility) -> AppKit (bottom-left origin).
    private static func appKitFrame(position: CGPoint, size: CGSize, mainHeight: CGFloat) -> ScreenRect {
        ScreenRect(x: Double(position.x), y: Double(mainHeight - position.y - size.height),
                   width: Double(size.width), height: Double(size.height))
    }

    /// Chromium and Electron apps expose their tree only after this is set.
    private static func enableManualAccessibilityIfChromium(for element: AXUIElement) {
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success,
              let app = NSRunningApplication(processIdentifier: pid),
              let bundleURL = app.bundleURL,
              FileManager.default.fileExists(atPath: bundleURL.appendingPathComponent("Contents/Frameworks/Electron Framework.framework").path)
                || app.bundleIdentifier.map({ ["com.google.Chrome", "com.brave.Browser", "com.microsoft.edgemac", "company.thebrowser.Browser"].contains($0) }) == true
        else { return }
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }
}
#endif
