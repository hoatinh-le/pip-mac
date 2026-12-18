//
//  PanelSnapshotTests.swift
//  PipTests
//
//  Renders the Home panel to a PNG for design review against the reference
//  captures. Skipped unless PIP_SNAPSHOT_DIR is set, e.g.:
//
//      TEST_RUNNER_PIP_SNAPSHOT_DIR=/tmp xcodebuild test -scheme Pip \
//          -only-testing:PipTests/PanelSnapshotTests
//

import AppKit
import PipCore
import SwiftUI
import Testing
@testable import Pip

@MainActor
struct PanelSnapshotTests {

    @Test func greetingFollowsTheClock() {
        func date(hour: Int) -> Date {
            Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date())!
        }
        #expect(CompanionPanelView.greetingText(for: date(hour: 9), fullName: "Hoa Tinh") == "Morning, Hoa.")
        #expect(CompanionPanelView.greetingText(for: date(hour: 15), fullName: "Hoa Tinh") == "Afternoon, Hoa.")
        #expect(CompanionPanelView.greetingText(for: date(hour: 19), fullName: "") == "Evening.")
        #expect(CompanionPanelView.greetingText(for: date(hour: 2), fullName: "Sam") == "Hi, Sam.")
        #expect(CompanionPanelView.greetingText(for: date(hour: 15), fullName: "hoa-tinh") == "Afternoon, Hoa.")
    }

    @Test func shortModelNames() {
        #expect(CompanionPanelView.shortModelName("claude-sonnet-4-6") == "Sonnet 4.6")
        #expect(CompanionPanelView.shortModelName("claude-opus-4-1-20250805") == "Opus 4.1")
        #expect(CompanionPanelView.shortModelName("llama3.2") == "llama3.2")
    }

    @Test func renderPanel() throws {
        guard let snapshotDirectory = ProcessInfo.processInfo.environment["PIP_SNAPSHOT_DIR"] else { return }
        let companionManager = CompanionManager()
        companionManager.refreshAllPermissions()
        let afternoon = Calendar.current.date(bySettingHour: 15, minute: 0, second: 0, of: Date())!

        // Same framing as the reference still: exactly the 516 x 403 pt panel,
        // flush with the top edge, over a neutral backdrop.
        let variants: [(String, CompanionPanelView.ForcedState?)] = [("ui-panel", nil), ("ui-panel-ready", .ready), ("ui-panel-key", .needsKey)]
        for (name, state) in variants {
            let panel = CompanionPanelView(companionManager: companionManager, now: afternoon, forcedState: state)
                .environment(\.colorScheme, .dark)
                .frame(width: 516, height: 403, alignment: .top)
                .background(Color(white: 0.55))
            try SnapshotRendering.writePNG(panel, size: CGSize(width: 516, height: 403),
                                           to: URL(fileURLWithPath: snapshotDirectory).appendingPathComponent("\(name).png"))
        }
    }
    @Test func islandBarsStayInRange() {
        for i in 0..<4 {
            #expect(NotchIslandView.barHeight(t: 0, index: i, level: 0) == 2)
            #expect(NotchIslandView.barHeight(t: 1.3, index: i, level: 1) <= 10)
        }
        #expect((0...1).contains(NotchIslandView.pulse(t: 0.4, index: 2)))
    }

    /// Four islands stacked on a grey backdrop, same framing as keep/notch-island-*.png.
    @Test func renderIslands() throws {
        guard let snapshotDirectory = ProcessInfo.processInfo.environment["PIP_SNAPSHOT_DIR"] else { return }
        let states: [NotchIslandState] = [.idle, .listening, .thinking, .speaking]
        let view = VStack(spacing: 12) {
            ForEach(states, id: \.title) { state in
                NotchIslandView(state: state, level: state == .listening ? 0.15 : 0.8, phase: 0.35)
                    .frame(width: 340, height: 33, alignment: .top)
            }
        }
        .padding(12)
        .background(Color(white: 0.55))
        try SnapshotRendering.writePNG(view, size: CGSize(width: 364, height: 4 * 33 + 3 * 12 + 24),
                                       to: URL(fileURLWithPath: snapshotDirectory).appendingPathComponent("ui-islands.png"))
    }
    /// Buddy triangle with its label bubble, and the reply card, on a light page.
    @Test func renderBuddy() throws {
        guard let snapshotDirectory = ProcessInfo.processInfo.environment["PIP_SNAPSHOT_DIR"] else { return }
        let buddy = Color(hex: BuddyPalette.defaultHex)
        let view = ZStack(alignment: .topLeading) {
            Color(white: 0.93)
            HStack(alignment: .top, spacing: 4) {
                Triangle()
                    .fill(buddy)
                    .frame(width: 16, height: 16)
                    .rotationEffect(.degrees(-35))
                    .shadow(color: buddy, radius: 8)
                Text("right here!").hcBuddyBubble(color: buddy).fixedSize().padding(.top, 10)
            }
            .padding(.leading, 30).padding(.top, 30)
            VStack(alignment: .leading, spacing: 6) {
                Triangle()
                    .fill(buddy)
                    .frame(width: 16, height: 16)
                    .rotationEffect(.degrees(-35))
                    .shadow(color: buddy, radius: 8)
                Text("That's the Export button, top right. Click it and pick MP4.")
                    .hcReplyCard(maxWidth: 260)
                    .padding(.top, 8)
            }
            .padding(.leading, 30).padding(.top, 90)
        }
        try SnapshotRendering.writePNG(view, size: CGSize(width: 360, height: 220),
                                       to: URL(fileURLWithPath: snapshotDirectory).appendingPathComponent("ui-buddy.png"))
    }
    @Test func buddyGlowFollowsTheSpec() {
        #expect(BuddyGlow.radius(flightScale: 1, speakingPhase: 0) == 8)
        #expect(BuddyGlow.radius(flightScale: 1, speakingPhase: 1) == 12)
        #expect(BuddyGlow.radius(flightScale: 1, speakingPhase: 3) == 12)
        #expect(BuddyGlow.glintDuration == 0.12)
        #expect(BuddyGlow.glintPeakScale == 1.15)
    }
}
