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
    @Test func voiceStatesMapToIslandStates() {
        #expect(NotchController.islandState(for: .idle) == .idle)
        #expect(NotchController.islandState(for: .listening) == .listening)
        #expect(NotchController.islandState(for: .processing) == .thinking)
        #expect(NotchController.islandState(for: .responding) == .speaking)
    }

    /// The notch home on a 14" MacBook Pro screen in every state, plus the pill.
    @Test func renderNotchShell() throws {
        guard let snapshotDirectory = ProcessInfo.processInfo.environment["PIP_SNAPSHOT_DIR"] else { return }
        let companionManager = CompanionManager()
        func geometry(pill: Bool) -> NotchGeometry {
            NotchGeometry(
                screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
                safeAreaTop: 32,
                auxiliaryTopLeft: CGRect(x: 0, y: 950, width: 663.5, height: 32),
                auxiliaryTopRight: CGRect(x: 848.5, y: 950, width: 663.5, height: 32),
                menuBarHeight: 37,
                forcePill: pill
            )
        }
        let cases: [(String, NotchIslandState, Bool, Bool, Bool)] = [
            ("ui-notch-idle", .idle, false, false, false),
            ("ui-notch-peek", .idle, true, false, false),
            ("ui-notch-listening", .listening, false, false, false),
            ("ui-notch-thinking", .thinking, false, false, false),
            ("ui-notch-speaking", .speaking, false, false, false),
            ("ui-notch-open", .idle, false, true, false),
            ("ui-pill-idle", .idle, false, false, true),
            ("ui-pill-speaking", .speaking, false, false, true),
        ]
        for (name, state, peek, open, pill) in cases {
            let model = NotchViewModel(geometry: geometry(pill: pill))
            model.islandState = state
            model.level = 0.9
            model.isPeeking = peek
            model.isOpen = open
            let size = model.geometry.windowRect.size
            // A mid-grey "menu bar" behind, so the black shapes show.
            let view = ZStack(alignment: .top) {
                Color(white: 0.45)
                Color(white: 0.75).frame(height: 37)
                NotchShellView(model: model, companionManager: companionManager)
            }
            try SnapshotRendering.writePNG(view, size: size,
                                           to: URL(fileURLWithPath: snapshotDirectory).appendingPathComponent("\(name).png"))
        }
    }
    /// Regression: the notch window must stay above the menu bar and flush
    /// with the top of the screen (it was pushed 33 pt down once).
    @Test func notchWindowSitsOnTopOfTheMenuBar() {
        guard let screen = NSScreen.main else { return }
        let frame = CGRect(x: screen.frame.midX - 300, y: screen.frame.maxY - 400, width: 600, height: 400)
        let panel = NotchController.makePanel(frame: frame)
        panel.setFrame(frame, display: false)
        #expect(panel.level.rawValue > NSWindow.Level.mainMenu.rawValue)
        #expect(panel.frame.maxY == screen.frame.maxY)
        #expect(panel.collectionBehavior.contains(.canJoinAllSpaces))
        #expect(panel.collectionBehavior.contains(.stationary))
        #expect(panel.ignoresMouseEvents)
    }
}
