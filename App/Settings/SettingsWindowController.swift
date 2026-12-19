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
    case general
    case voice
    case debug
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .providers: return "Providers & Keys"
        case .general: return "General"
        case .voice: return "Voice"
        case .debug: return "Debug"
        case .about: return "About"
        }
    }

    /// Short one-line label for the sidebar (live capture: every reference
    /// sidebar label is a single word on one line; "Providers & Keys" wrapped).
    var sidebarTitle: String {
        switch self {
        case .providers: return "Providers"
        default: return title
        }
    }

    var subtitle: String {
        switch self {
        case .providers: return "Where Pip's answers come from. Your keys stay on this Mac."
        case .general: return "How Pip behaves on your Mac."
        case .voice: return "How Pip speaks and listens. Changes apply from the next reply."
        case .debug: return "Try every error line without touching your key."
        case .about: return "Version, source code and credits."
        }
    }

    var systemImageName: String {
        switch self {
        case .providers: return "key.fill"
        case .general: return "asterisk"
        case .voice: return "waveform"
        case .debug: return "ladybug.fill"
        case .about: return "info"
        }
    }

    /// Sidebar groups: (header, panes). The first group has no header.
    static let groups: [(String?, [SettingsPane])] = [
        (nil, [.providers, .general]),
        ("Pip", [.voice]),
        ("Advanced", [.debug, .about]),
    ]

    /// Pastel tile + darker glyph of the same hue, like the reference sidebar.
    func tile(size: CGFloat = 22) -> HCIconTile {
        let colors: (String, String) = {
            switch self {
            case .providers: return ("#E7E7FF", "#5D2CE8")
            case .general: return ("#FFF4D8", "#2A211D")
            case .voice: return ("#DDE2FF", "#4056B8")
            case .debug: return ("#FFE1C7", "#D35B13")
            case .about: return ("#DDF5E6", "#187B2D")
            }
        }()
        return HCIconTile(systemImage: systemImageName, fill: Color(hex: colors.0), glyph: Color(hex: colors.1), size: size)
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

    /// Closes the window (DEBUG UI hooks).
    func debugClose() { settingsWindow?.close() }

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
            contentRect: NSRect(origin: .zero, size: HC.Metrics.settingsSize),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Pip Settings"
        window.isReleasedWhenClosed = false
        // 800 x 648 pt dark panel.
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = NSColor(HC.Settings.paneFill)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.styleMask.insert(.fullSizeContentView)
        // Live capture: the reference window is exactly 800 x 648 pt with no
        // traffic lights (its own close capsule sits in the black top bar).
        // fullSizeContentView would otherwise add the 32 pt title bar on top.
        window.setContentSize(HC.Metrics.settingsSize)
        for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(kind)?.isHidden = true
        }
        window.isMovableByWindowBackground = true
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
