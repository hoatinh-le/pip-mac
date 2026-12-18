//
//  SettingsSnapshotTests.swift
//  PipTests
//
//  Renders Settings pages to PNGs for design review. Skipped unless
//  PIP_SNAPSHOT_DIR is set (see PanelSnapshotTests).
//

import AppKit
import SwiftUI
import Testing
@testable import Pip

@MainActor
struct SettingsSnapshotTests {

    @Test func renderSettingsPages() throws {
        guard let snapshotDirectory = ProcessInfo.processInfo.environment["PIP_SNAPSHOT_DIR"] else { return }
        let pages: [(String, AnyView)] = [
            ("ui-settings-voice.png", AnyView(VoiceSettingsView(voiceSettings: VoiceSettings.shared))),
            ("ui-settings-providers.png", AnyView(ProvidersView(providerSettings: ProviderSettings.shared, isPasteKeySheetPresented: .constant(false)))),
        ]
        for (fileName, page) in pages {
            let content = page
                .background(DS.Colors.background)
                .environment(\.colorScheme, .dark)
            try SnapshotRendering.writePNG(content, size: CGSize(width: 560, height: 600),
                                           to: URL(fileURLWithPath: snapshotDirectory).appendingPathComponent(fileName))
        }
    }
}
