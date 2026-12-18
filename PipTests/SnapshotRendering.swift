//
//  SnapshotRendering.swift
//  PipTests
//
//  Renders a SwiftUI view through a real NSHostingView in an off-screen
//  window, so AppKit-backed controls (menus, colour wells, cursor rects) are
//  drawn too. ImageRenderer replaces those with placeholders.
//

import AppKit
import SwiftUI

@MainActor
enum SnapshotRendering {
    static func writePNG<Content: View>(_ view: Content, size: CGSize, to url: URL) throws {
        let hostingView = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        hostingView.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: hostingView.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = hostingView
        window.setFrameOrigin(NSPoint(x: -10_000, y: -10_000))
        window.orderFrontRegardless()
        hostingView.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        guard let bitmap = hostingView.bitmapImageRepForCachingDisplay(in: hostingView.bounds) else { return }
        hostingView.cacheDisplay(in: hostingView.bounds, to: bitmap)
        window.orderOut(nil)
        try bitmap.representation(using: .png, properties: [:])?.write(to: url)
    }
}
