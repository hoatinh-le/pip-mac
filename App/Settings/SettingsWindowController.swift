//
//  SettingsWindowController.swift
//  Pip
//
//  Pip lives in the menu bar, so Settings is a normal window we create
//  ourselves (opened from the panel's "Settings…" button or ⌘,).
//

import AppKit
import Combine
import SwiftUI

enum SettingsPane: String, CaseIterable, Identifiable {
    case providers
    case voice
    case debug
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .providers: return "Providers & Keys"
        case .voice: return "Voice"
        case .debug: return "Debug"
        case .about: return "About"
        }
    }

    var systemImageName: String {
        switch self {
        case .providers: return "key"
        case .voice: return "speaker.wave.2"
        case .debug: return "ladybug"
        case .about: return "info.circle"
        }
    }
}

@MainActor
final class SettingsNavigation: ObservableObject {
    @Published var selectedPane: SettingsPane? = .providers
    @Published var isPasteKeySheetPresented = false
}

@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()

    let navigation = SettingsNavigation()
    weak var companionManager: CompanionManager?
    private var settingsWindow: NSWindow?

    func show(pane: SettingsPane = .providers, openPasteKeySheet: Bool = false) {
        // Close the menu bar panel so it doesn't sit on top of the window.
        NotificationCenter.default.post(name: .clickyDismissPanel, object: nil)

        let window = settingsWindow ?? makeWindow()
        settingsWindow = window
        navigation.selectedPane = pane
        if openPasteKeySheet {
            navigation.isPasteKeySheetPresented = true
        }

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 460),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Pip Settings"
        window.isReleasedWhenClosed = false
        // Dark, HeyClicky-style window (docs/ui-spec.md §2.6): the content
        // runs under a transparent title bar on #101211.
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = NSColor(DS.Colors.background)
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)
        window.contentView = NSHostingView(rootView: SettingsView(
            navigation: navigation,
            providerSettings: ProviderSettings.shared,
            voiceSettings: VoiceSettings.shared,
            companionManager: companionManager
        ))
        window.center()
        return window
    }
}
