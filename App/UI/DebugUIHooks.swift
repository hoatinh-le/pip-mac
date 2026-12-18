//
//  DebugUIHooks.swift
//  Pip
//
//  DEBUG builds only: drive the UI from a script for live visual checks,
//  with no mouse, keyboard or microphone. A distributed notification named
//  "io.github.hoatinh-le.pip.debug.ui" carries one command as its object:
//    island:idle|listening|thinking|speaking|auto
//    home:open|close
//    settings:general|voice|providers|close
//    bubble            the label bubble next to the buddy
//    reply             a sample reply card next to the cursor
//    reply:hide
//

import AppKit

#if DEBUG
@MainActor
final class DebugUIHooks {
    static let notificationName = Notification.Name("io.github.hoatinh-le.pip.debug.ui")

    private let notch: NotchController
    private let companionManager: CompanionManager
    private let replyOverlay = CompanionResponseOverlayManager()
    private var token: NSObjectProtocol?

    init(notch: NotchController, companionManager: CompanionManager) {
        self.notch = notch
        self.companionManager = companionManager
        token = DistributedNotificationCenter.default().addObserver(
            forName: Self.notificationName, object: nil, queue: .main
        ) { [weak self] note in
            guard let command = note.object as? String else { return }
            Task { @MainActor in self?.run(command) }
        }
    }

    private func run(_ command: String) {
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
