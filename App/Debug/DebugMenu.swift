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

    @objc private func simulateError() {
        companionManager.presentError(.providerBusy)
    }
}
