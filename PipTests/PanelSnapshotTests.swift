//
//  PanelSnapshotTests.swift
//  PipTests
//
//  Renders the menu-bar panel to a PNG for design review (compare with the
//  references named in docs/ui-spec.md §4.1). Skipped unless the environment
//  variable PIP_SNAPSHOT_DIR is set, e.g.:
//
//      TEST_RUNNER_PIP_SNAPSHOT_DIR=/tmp xcodebuild test -scheme Pip \
//          -only-testing:PipTests/PanelSnapshotTests
//

import AppKit
import SwiftUI
import Testing
@testable import Pip

@MainActor
struct PanelSnapshotTests {

    @Test func renderPanel() throws {
        guard let snapshotDirectory = ProcessInfo.processInfo.environment["PIP_SNAPSHOT_DIR"] else { return }
        let companionManager = CompanionManager()
        companionManager.refreshAllPermissions()

        let panel = CompanionPanelView(companionManager: companionManager)
            .environment(\.colorScheme, .dark)
            .padding(24)
            .background(Color(white: 0.35))
        let renderer = ImageRenderer(content: panel)
        renderer.scale = 2
        let image = try #require(renderer.nsImage)
        let tiff = try #require(image.tiffRepresentation)
        let png = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
        try png.write(to: URL(fileURLWithPath: snapshotDirectory).appendingPathComponent("ui-panel.png"))
    }
}
