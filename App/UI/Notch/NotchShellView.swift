//
//  NotchShellView.swift
//  Pip
//
//  Pip's home at the top of the screen (M4.1–M4.3). One black shape that
//  is the notch while idle, grows sideways into wings while Pip listens,
//  thinks or speaks, and grows down into the 516 x 403 pt Home panel when
//  you hover or click it. On screens without a notch the same view is a
//  floating pill below the menu bar.
//

import Combine
import PipCore
import SwiftUI

@MainActor
final class NotchViewModel: ObservableObject {
    @Published var geometry: NotchGeometry
    @Published var islandState: NotchIslandState = .idle
    @Published var level: CGFloat = 0
    @Published var isOpen = false
    /// The cursor is over the closed island: it swells a little before opening.
    @Published var isPeeking = false
    /// A full-screen app is in front: show only while Pip is busy.
    @Published var isFullScreenAppInFront = false
    /// Screen locked or asleep.
    @Published var isSuspended = false

    var onTapClosed: () -> Void = {}

    init(geometry: NotchGeometry) {
        self.geometry = geometry
    }

    var isVisible: Bool {
        if isSuspended { return false }
        if isFullScreenAppInFront { return isOpen || islandState != .idle }
        return true
    }

    static let peekGrowth = CGSize(width: 7, height: 3)

    /// The shape's rect in screen coordinates right now.
    var shapeRect: CGRect {
        if isOpen { return geometry.panelRect }
        var rect = islandState == .idle ? geometry.idleRect : geometry.activeRect
        if isPeeking {
            rect = rect.insetBy(dx: -Self.peekGrowth.width, dy: 0)
            rect.origin.y -= Self.peekGrowth.height
            rect.size.height += Self.peekGrowth.height
        }
        return rect
    }
}

struct NotchShellView: View {
    @ObservedObject var model: NotchViewModel
    let companionManager: CompanionManager
    @AppStorage(BuddyPalette.storageKey) private var buddyColorHex: String = BuddyPalette.defaultHex

    /// Spring for island state changes (build-steps M4.2).
    static let spring = Animation.spring(response: 0.35, dampingFraction: 0.8)

    // Measured from a 60 fps recording of the reference app (live, 2x):
    // the black shape reaches full size in ~0.15 s with no bounce, the
    // content then slides up ~150 pt into place and settles over ~0.45 s
    // (exponential ease-out), and closing takes ~0.15 s.
    static let openShape = Animation.spring(response: 0.28, dampingFraction: 0.92)
    static let closeShape = Animation.easeIn(duration: 0.15)
    static let contentRise: CGFloat = 150
    static let contentIn = Animation.timingCurve(0.16, 1, 0.3, 1, duration: 0.45)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isPill: Bool { model.geometry.mode == .pill }
    private var rect: CGRect { model.geometry.localRect(model.shapeRect) }

    private var shape: NotchIslandShape {
        if model.isOpen {
            return NotchIslandShape(topRadius: 0, bottomRadius: HC.Metrics.panelBottomRadius,
                                    earRadius: isPill ? 0 : HC.Metrics.panelEarRadius)
        }
        return NotchIslandShape(topRadius: isPill ? 16 : 0, bottomRadius: isPill ? 16 : NotchIslandView.bottomRadius,
                                earRadius: isPill ? 0 : NotchIslandView.earRadius)
    }

    /// The ears hang outside the body rect.
    private var ear: CGFloat { shape.earRadius }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            shell
                .frame(width: rect.width + 2 * ear, height: rect.height, alignment: .top)
                .offset(x: rect.minX - ear, y: rect.minY)
                .opacity(model.isVisible ? 1 : 0)
        }
        .frame(width: model.geometry.windowRect.width, height: model.geometry.windowRect.height, alignment: .topLeading)
        .animation(model.isOpen ? Self.openShape : Self.closeShape, value: model.isOpen)
        .animation(Self.spring, value: model.islandState)
        .animation(Self.spring, value: model.isPeeking)
        .animation(.easeOut(duration: 0.2), value: model.isVisible)
        .environment(\.colorScheme, .dark)
    }

    private var shell: some View {
        ZStack(alignment: .top) {
            shape.fill(Color.black.opacity(isPill && !model.isOpen ? 0.92 : 1))

            if model.isOpen {
                CompanionPanelView(companionManager: companionManager)
                    .fixedSize()
                    .transition(.asymmetric(
                        insertion: .offset(y: reduceMotion ? 0 : Self.contentRise)
                            .combined(with: .opacity)
                            .animation(reduceMotion ? .easeOut(duration: 0.15) : Self.contentIn),
                        removal: .opacity.animation(.easeIn(duration: 0.1))
                    ))
            } else {
                NotchIslandContent(
                    state: model.islandState,
                    level: model.level,
                    buddyColor: isPill ? Color(hex: BuddyPalette.resolvedHex(buddyColorHex)) : nil
                )
                .frame(width: rect.width, height: rect.height)
                .transition(.opacity.animation(.easeOut(duration: 0.12)))
            }
        }
        .clipShape(shape)
        .shadow(color: .black.opacity(model.isOpen || isPill ? 0.45 : 0), radius: model.isOpen ? 18 : 6, x: 0, y: model.isOpen ? 10 : 2)
        .contentShape(shape)
        .onTapGesture {
            if !model.isOpen { model.onTapClosed() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Pip")
        .accessibilityAddTraits(model.isOpen ? [] : .isButton)
    }
}
