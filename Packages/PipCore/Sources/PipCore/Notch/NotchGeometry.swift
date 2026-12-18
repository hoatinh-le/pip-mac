//
//  NotchGeometry.swift
//  PipCore
//
//  Where Pip's home sits at the top of a screen (M4.1). Pure maths on values
//  the app reads from NSScreen (frame, safeAreaInsets.top and the two
//  auxiliary top areas), so it is testable without a Mac.
//
//  All rects are in AppKit screen coordinates (origin bottom-left, y up).
//
//  Sizes copied from 2x captures of the reference app on a 14" MacBook Pro:
//  the idle island is the notch itself (185.5 x 33 pt, a hair bigger than
//  the hardware so no edge shows), the active island grows 80 pt on each
//  side (345.5 pt), and the open home panel is 516 x 403 pt, all centred
//  on the notch.
//

import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

public struct NotchGeometry: Equatable, Sendable {
    public enum Mode: Equatable, Sendable {
        /// A real camera notch: the island grows out of it.
        case notch
        /// No notch (external display, older Mac, or forced): a floating pill.
        case pill
    }

    public let mode: Mode
    public let screenFrame: CGRect
    /// The idle shape: the notch (slightly enlarged) or the floating pill.
    public let idleRect: CGRect
    /// The shape while listening, thinking or speaking.
    public let activeRect: CGRect
    /// The open home panel, hanging from the top edge of the screen.
    public let panelRect: CGRect

    // Measured constants.
    public static let leftWing: CGFloat = 80
    public static let rightWing: CGFloat = 80
    public static let panelSize = CGSize(width: 516, height: 403)
    public static let pillSize = CGSize(width: 200, height: 32)
    public static let pillGapBelowMenuBar: CGFloat = 6
    /// How much bigger than the hardware notch the idle island is drawn.
    public static let notchBleed = CGSize(width: 0.25, height: 1)

    /// - Parameters:
    ///   - screenFrame: `NSScreen.frame`.
    ///   - safeAreaTop: `NSScreen.safeAreaInsets.top` (0 without a notch).
    ///   - auxiliaryTopLeft / auxiliaryTopRight: `NSScreen.auxiliaryTopLeftArea` /
    ///     `auxiliaryTopRightArea` (nil without a notch).
    ///   - menuBarHeight: `screenFrame.maxY - visibleFrame.maxY`, used by the pill.
    ///   - forcePill: Debug › Force pill mode.
    public init(
        screenFrame: CGRect,
        safeAreaTop: CGFloat,
        auxiliaryTopLeft: CGRect?,
        auxiliaryTopRight: CGRect?,
        menuBarHeight: CGFloat,
        forcePill: Bool = false
    ) {
        self.screenFrame = screenFrame
        let top = screenFrame.maxY
        let midX = screenFrame.midX

        if !forcePill, safeAreaTop > 0, let left = auxiliaryTopLeft, let right = auxiliaryTopRight,
           right.minX > left.maxX {
            mode = .notch
            let notchWidth = right.minX - left.maxX
            let notchMidX = (left.maxX + right.minX) / 2
            let width = notchWidth + 2 * Self.notchBleed.width
            let height = safeAreaTop + Self.notchBleed.height
            idleRect = CGRect(x: notchMidX - width / 2, y: top - height, width: width, height: height)
            activeRect = CGRect(x: idleRect.minX - Self.leftWing, y: idleRect.minY,
                                width: idleRect.width + Self.leftWing + Self.rightWing, height: idleRect.height)
            panelRect = CGRect(x: notchMidX - Self.panelSize.width / 2, y: top - Self.panelSize.height,
                               width: Self.panelSize.width, height: Self.panelSize.height)
        } else {
            mode = .pill
            let pillTop = top - max(0, menuBarHeight) - Self.pillGapBelowMenuBar
            idleRect = CGRect(x: midX - Self.pillSize.width / 2, y: pillTop - Self.pillSize.height,
                              width: Self.pillSize.width, height: Self.pillSize.height)
            activeRect = CGRect(x: idleRect.minX - Self.leftWing, y: idleRect.minY,
                                width: Self.pillSize.width + Self.leftWing + Self.rightWing, height: Self.pillSize.height)
            panelRect = CGRect(x: midX - Self.panelSize.width / 2, y: top - Self.panelSize.height,
                               width: Self.panelSize.width, height: Self.panelSize.height)
        }
    }

    /// One window covers everything the home can become; content is laid out
    /// top-centred inside it. Includes room for the panel's shadow.
    public var windowRect: CGRect {
        let union = idleRect.union(activeRect).union(panelRect)
        let shadow: CGFloat = 30
        return CGRect(x: union.minX - shadow, y: union.minY - shadow,
                      width: union.width + 2 * shadow, height: screenFrame.maxY - union.minY + shadow)
    }

    /// Converts a rect in screen coordinates to top-left-origin coordinates
    /// inside `windowRect` (what SwiftUI uses).
    public func localRect(_ rect: CGRect) -> CGRect {
        let window = windowRect
        return CGRect(x: rect.minX - window.minX, y: window.maxY - rect.maxY, width: rect.width, height: rect.height)
    }

    /// Picks the screen for Pip's home: the first one with a notch, otherwise
    /// the one under the cursor (index into the list), otherwise the first.
    public static func homeScreenIndex(hasNotch: [Bool], cursorScreenIndex: Int?, forcePill: Bool = false) -> Int? {
        guard !hasNotch.isEmpty else { return nil }
        if !forcePill, let notchIndex = hasNotch.firstIndex(of: true) { return notchIndex }
        if let cursorScreenIndex, hasNotch.indices.contains(cursorScreenIndex) { return cursorScreenIndex }
        return 0
    }
}
