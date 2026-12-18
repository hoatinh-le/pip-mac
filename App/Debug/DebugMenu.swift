//
//  DebugMenu.swift
//  Pip
//
//  ⌥-click the menu-bar icon (M2.8): Show latency HUD, Copy debug log,
//  Simulate error.
//

import AppKit
import PipCore

@MainActor
final class DebugMenu: NSObject {
    private let companionManager: CompanionManager

    init(companionManager: CompanionManager) {
        self.companionManager = companionManager
        super.init()
    }

    func makeMenu() -> NSMenu {
        let menu = NSMenu(title: "Debug")
        let header = NSMenuItem(title: "Pip debug", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        let hud = NSMenuItem(title: "Show Latency HUD", action: #selector(toggleHUD), keyEquivalent: "")
        hud.state = LatencyHUDController.shared.isVisible ? .on : .off
        hud.target = self
        menu.addItem(hud)

        let copy = NSMenuItem(title: "Copy Debug Log", action: #selector(copyDebugLog), keyEquivalent: "")
        copy.target = self
        menu.addItem(copy)

        let marks = NSMenuItem(title: "Show Marks", action: #selector(showMarks), keyEquivalent: "")
        marks.target = self
        menu.addItem(marks)

        let simulate = NSMenuItem(title: "Simulate Error", action: #selector(simulateError), keyEquivalent: "")
        simulate.target = self
        menu.addItem(simulate)

        let pill = NSMenuItem(title: "Force Pill Mode", action: #selector(toggleForcePill), keyEquivalent: "")
        pill.state = UserDefaults.standard.bool(forKey: NotchController.forcePillDefaultsKey) ? .on : .off
        pill.target = self
        menu.addItem(pill)
        return menu
    }

    @objc private func toggleHUD() { LatencyHUDController.shared.toggle() }

    @objc private func copyDebugLog() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(LatencyRecorder.shared.debugLogText(), forType: .string)
    }

    /// Shows the floating pill instead of the notch home (M4.1 check).
    @objc private func toggleForcePill() {
        let key = NotchController.forcePillDefaultsKey
        UserDefaults.standard.set(!UserDefaults.standard.bool(forKey: key), forKey: key)
    }

    /// Draws the set-of-marks chips (M3.5) on a fresh screenshot of the cursor
    /// screen and opens it in Preview. The image stays in a temporary folder.
    @objc private func showMarks() {
        Task { @MainActor in
            guard let frames = try? await OnDemandScreenSource().captureFrames(FrameRequest()),
                  let index = frames.firstIndex(where: \.isCursorScreen) ?? (frames.isEmpty ? nil : 0) else { return }
            let inspection = AXInspector.inspectFrontmostApp()
            let marks = SetOfMarksBuilder.build(candidates: inspection.candidates, display: frames[index].capturedDisplay, screenNumber: index + 1)
            guard let image = MarkRenderer.draw(marks, on: frames[index].imageData) else { return }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("pip-marks.jpg")
            try? image.write(to: url)
            print("🔢 Show Marks: \(marks.marks.count) marks\n\(marks.textList)")
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func simulateError() {
        companionManager.presentError(.providerBusy)
    }
}
