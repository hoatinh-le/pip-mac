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

    @Test func everyPaneHasAGroupAndATile() {
        let grouped = SettingsPane.groups.flatMap(\.1)
        #expect(Set(grouped) == Set(SettingsPane.allCases))
        #expect(grouped.count == SettingsPane.allCases.count)
        for pane in SettingsPane.allCases { #expect(!pane.subtitle.isEmpty) }
    }

    /// The whole 800 x 648 pt panel per page, same framing as keep/settings-*.png.
    @Test func renderSettingsPages() throws {
        guard let snapshotDirectory = ProcessInfo.processInfo.environment["PIP_SNAPSHOT_DIR"] else { return }
        let pages: [(String, SettingsPane)] = [
            ("ui-settings-providers.png", .providers),
            ("ui-settings-general.png", .general),
            ("ui-settings-voice.png", .voice),
        ]
        for (fileName, pane) in pages {
            let navigation = SettingsNavigation()
            navigation.selectedPane = pane
            let content = SettingsView(
                navigation: navigation,
                providerSettings: ProviderSettings.shared,
                voiceSettings: VoiceSettings.shared,
                companionManager: nil
            )
            .environment(\.colorScheme, .dark)
            try SnapshotRendering.writePNG(content, size: HC.Metrics.settingsSize,
                                           to: URL(fileURLWithPath: snapshotDirectory).appendingPathComponent(fileName))
        }
    }
}
