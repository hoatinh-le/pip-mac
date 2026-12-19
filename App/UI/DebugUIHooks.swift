//
//  DebugUIHooks.swift
//  Pip
//
//  DEBUG builds only: drive the UI from a script for live visual checks,
//  with no mouse, keyboard or microphone. A distributed notification named
//  "io.github.hoatinh-le.pip.debug.ui" carries one command as its object:
//    island:idle|listening|thinking|speaking|auto
//    home:open|close
//    settings:general|voice|providers|debug|about|close
//    bubble            the label bubble next to the buddy
//    reply             a sample reply card next to the cursor
//    reply:hide
//    ping              logs only (checks the channel without changing the screen)
//

import AppKit

#if DEBUG
@MainActor
final class DebugUIHooks: NSObject {
    static let notificationName = Notification.Name("io.github.hoatinh-le.pip.debug.ui")

    private let notch: NotchController
    private let companionManager: CompanionManager
    private let replyOverlay = CompanionResponseOverlayManager()

    init(notch: NotchController, companionManager: CompanionManager) {
        self.notch = notch
        self.companionManager = companionManager
        super.init()
        // A menu-bar app is usually inactive, and inactive apps get distributed
        // notifications suspended; ask for immediate delivery.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(received(_:)), name: Self.notificationName,
            object: nil, suspensionBehavior: .deliverImmediately
        )
        Self.trace("hooks ready")
    }

    /// Appends to /tmp/pip-debug-ui.log so a capture script can confirm delivery.
    private static func trace(_ line: String) {
        let url = URL(fileURLWithPath: "/tmp/pip-debug-ui.log")
        let data = Data((ISO8601DateFormatter().string(from: Date()) + " " + line + "\n").utf8)
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile(); handle.write(data); try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }

    @objc private func received(_ note: Notification) {
        guard let command = note.object as? String else { return }
        Task { @MainActor in self.run(command) }
    }

    private func run(_ command: String) {
        Self.trace("received \(command)")
        let parts = command.split(separator: ":", maxSplits: 1).map(String.init)
        let verb = parts.first ?? ""
        let argument = parts.count > 1 ? parts[1] : ""
        switch (verb, argument) {
        case ("island", "idle"): notch.debugIslandOverride = .idle
        case ("island", "listening"): notch.debugIslandOverride = .listening
        case ("island", "thinking"): notch.debugIslandOverride = .thinking
        case ("island", "speaking"): notch.debugIslandOverride = .speaking
        case ("island", "auto"): notch.debugIslandOverride = nil
        case ("home", "open"): notch.open(byHover: false)
        case ("home", "close"): notch.close()
        case ("settings", "general"): SettingsWindowController.shared.show(pane: .general)
        case ("settings", "voice"): SettingsWindowController.shared.show(pane: .voice)
        case ("settings", "providers"): SettingsWindowController.shared.show(pane: .providers)
        case ("settings", "debug"): SettingsWindowController.shared.show(pane: .debug)
        case ("settings", "about"): SettingsWindowController.shared.show(pane: .about)
        case ("settings", "close"): SettingsWindowController.shared.debugClose()
        case ("bubble", _): companionManager.showCursorBubble("right here!", isError: false, visibleForSeconds: 3)
        case ("reply", "hide"): replyOverlay.hideOverlay()
        case ("reply", _):
            replyOverlay.showOverlayAndBeginStreaming()
            replyOverlay.updateStreamingText("That's the Format menu. Click it, then choose Make Plain Text to strip the styling.")
        default: break
        }
    }
}
#endif
