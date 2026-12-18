//
//  LatencyHUD.swift
//  Pip
//
//  A small always-on-top readout of the last question's latency (M2.8):
//  "stt 210ms · ttft 840ms · first audio 1.31s". Shown from the Debug menu
//  (⌥-click the menu-bar icon). Plain on purpose; the UI owner may restyle.
//

import AppKit
import Combine
import PipCore
import SwiftUI

@MainActor
final class LatencyHUDController {
    static let shared = LatencyHUDController()
    private static let visibleKey = "debug.latencyHUDVisible"

    private var panel: NSPanel?

    var isVisible: Bool { panel?.isVisible ?? false }

    func restoreIfNeeded() {
        if UserDefaults.standard.bool(forKey: Self.visibleKey) { show() }
    }

    func toggle() { isVisible ? hide() : show() }

    func show() {
        if panel == nil { panel = makePanel() }
        positionTopRight()
        panel?.orderFrontRegardless()
        UserDefaults.standard.set(true, forKey: Self.visibleKey)
    }

    func hide() {
        panel?.orderOut(nil)
        UserDefaults.standard.set(false, forKey: Self.visibleKey)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 44),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = NSHostingView(rootView: LatencyHUDView(recorder: .shared))
        return panel
    }

    private func positionTopRight() {
        guard let panel, let screen = NSScreen.main else { return }
        let frame = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x: frame.maxX - panel.frame.width - 12, y: frame.maxY - panel.frame.height - 12))
    }
}

struct LatencyHUDView: View {
    @ObservedObject var recorder: LatencyRecorder

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(recorder.lastTurn?.hudLine ?? "ask a question to measure")
                .font(.system(size: 12, design: .monospaced))
            if let provider = recorder.lastTurn?.provider {
                Text(provider).font(.system(size: 10, design: .monospaced)).opacity(0.7)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .foregroundStyle(.white)
        .background(Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 8))
        .frame(width: 360, height: 44, alignment: .topTrailing)
    }
}
