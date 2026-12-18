//
//  StatusItemController.swift
//  Pip
//
//  The minimal menu-bar item (M4.4): a triangle icon with Open Pip,
//  Settings…, Check for updates… and Quit Pip. ⌥-click opens the Debug menu
//  (M2.8). Pip's real home is the notch; this is the fallback for when the
//  notch is hidden. Settings › General › "Show in menu bar" switches it off.
//

import AppKit

@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    static let showDefaultsKey = "pip.showMenuBarItem"

    private let statusItem: NSStatusItem
    private let notchController: NotchController
    private let debugMenu: DebugMenu
    private var defaultsObserver: NSObjectProtocol?

    init(notchController: NotchController, companionManager: CompanionManager) {
        self.notchController = notchController
        self.debugMenu = DebugMenu(companionManager: companionManager)
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        UserDefaults.standard.register(defaults: [Self.showDefaultsKey: true])

        if let button = statusItem.button {
            button.image = Self.makeIcon()
            button.image?.isTemplate = true
            button.setAccessibilityLabel("Pip")
            button.action = #selector(clicked)
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        applyVisibility()
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.applyVisibility() }
        }
    }

    private func applyVisibility() {
        let show = UserDefaults.standard.bool(forKey: Self.showDefaultsKey)
        if statusItem.isVisible != show { statusItem.isVisible = show }
    }

    @objc private func clicked() {
        guard let button = statusItem.button else { return }
        let menu = NSEvent.modifierFlags.contains(.option) ? debugMenu.makeMenu() : makeMenu()
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
    }

    func makeMenu() -> NSMenu {
        let menu = NSMenu(title: "Pip")
        menu.addItem(item("Open Pip", #selector(openPip)))
        menu.addItem(item("Settings…", #selector(openSettings), key: ","))
        menu.addItem(item("Check for Updates…", #selector(checkForUpdates)))
        menu.addItem(.separator())
        menu.addItem(item("Quit Pip", #selector(quit), key: "q"))
        return menu
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: action, keyEquivalent: key)
        menuItem.target = self
        return menuItem
    }

    @objc private func openPip() { notchController.open(byHover: false) }
    @objc private func openSettings() { SettingsWindowController.shared.show(pane: .general) }
    @objc private func checkForUpdates() {
        // Sparkle stays off until signed releases (M5.10); show the releases page.
        NSWorkspace.shared.open(URL(string: "https://github.com/hoatinh-le/pip-mac/releases")!)
    }
    @objc private func quit() { NSApp.terminate(nil) }

    /// Draws Pip's triangle as a menu bar icon. Uses the same shape
    /// and rotation as the in-app cursor so the menu bar icon matches.
    static func makeIcon() -> NSImage {
        let iconSize: CGFloat = 18
        let image = NSImage(size: NSSize(width: iconSize, height: iconSize))
        image.lockFocus()

        let triangleSize = iconSize * 0.7
        let cx = iconSize * 0.50
        let cy = iconSize * 0.50
        let height = triangleSize * sqrt(3.0) / 2.0

        let top = CGPoint(x: cx, y: cy + height / 1.5)
        let bottomLeft = CGPoint(x: cx - triangleSize / 2, y: cy - height / 3)
        let bottomRight = CGPoint(x: cx + triangleSize / 2, y: cy - height / 3)

        let angle = 35.0 * .pi / 180.0
        func rotate(_ point: CGPoint) -> CGPoint {
            let dx = point.x - cx, dy = point.y - cy
            let cosA = CGFloat(cos(angle)), sinA = CGFloat(sin(angle))
            return CGPoint(x: cx + cosA * dx - sinA * dy, y: cy + sinA * dx + cosA * dy)
        }

        let path = NSBezierPath()
        path.move(to: rotate(top))
        path.line(to: rotate(bottomLeft))
        path.line(to: rotate(bottomRight))
        path.close()

        NSColor.black.setFill()
        path.fill()

        image.unlockFocus()
        return image
    }

}
