//
//  HCStyle.swift
//  Pip
//
//  Tokens and building blocks for the notch-panel look, measured from live
//  2x captures of the reference app (Dec 2026): pure-black panels hanging
//  from the top edge of the screen, a 1 pt dot grid every 16 pt, dark
//  capsule controls in a 27 pt top bar, a pale-blue primary capsule, and
//  warm cream cards. Values are points.
//

import AppKit
import SwiftUI

enum HC {

    // MARK: Colours

    enum Colors {
        /// Panel and notch black.
        static let panel = Color.black
        /// The dot grid on black panels (#202020).
        static let dot = Color(white: 0.125)
        /// Hairline around the panel's sides and bottom.
        static let panelStroke = Color.white.opacity(0.10)
        /// Dark capsule controls in the top bar.
        static let control = Color(hex: "#1C1C1E")
        static let controlStroke = Color.white.opacity(0.08)
        static let controlGlyph = Color(hex: "#8E8E93")
        static let controlGlyphBright = Color(hex: "#D7D8DC")
        /// Live capture: the filled top-left button (#2F2F2F, white glyph)
        /// and the bare grey glyphs beside it and at the top-right.
        static let roundButton = Color(hex: "#2F2F2F")
        static let roundButtonGlyph = Color(hex: "#EEEEEE")
        static let bareGlyph = Color(hex: "#878787")
        /// Status capsule at the bottom ("Back in 6h 50m"): #1C1C1C, no stroke.
        static let statusPill = Color(hex: "#1C1C1C")
        /// Greeting and subtitle on black.
        static let greeting = Color(hex: "#EDEDED")
        static let subtitle = Color(hex: "#C7C7C7")
        /// Pale-blue primary capsule ("Upgrade" in the reference).
        /// Pixel-sampled from the live still: a strong top-to-bottom gradient,
        /// a dark indigo rim and a light inner rim at the bottom (gloss).
        static let primaryTop = Color(hex: "#E3ECFB")
        static let primaryBottom = Color(hex: "#8FB0D8")
        static let primaryStroke = Color(hex: "#3D36A6")
        static let primaryStrokeBottom = Color(hex: "#201892")
        static let primaryText = Color(hex: "#111522")
        /// Mint capsule (bottom-left action).
        static let mintTop = Color(hex: "#EAF8EB")
        static let mintBottom = Color(hex: "#B8D4C3")
        static let mintStroke = Color(hex: "#A5A5A5")
        static let mintStrokeBottom = Color(hex: "#5F6B60")
        static let mintText = Color(hex: "#111111")
        /// Dark capsule (bottom-right action).
        static let darkPill = Color(hex: "#1B1B1B")
        static let darkPillText = Color(hex: "#E4E4E4")
        /// Cream card.
        static let cream = Color(hex: "#F6F0E0")
        static let creamHeader = Color(hex: "#F6EEDA")
        static let creamStroke = Color(hex: "#D8CFBA")
        static let creamDot = Color(hex: "#D8D3C5")
        static let creamText = Color(hex: "#101010")
        static let creamSecondary = Color(hex: "#737373")
        static let creamHeaderText = Color(hex: "#575757")
        static let creamHeaderMuted = Color(hex: "#999999")
        /// Island state colours (decision D2).
        static let islandListening = Color(hex: "#5FE8F5")
        static let islandThinking = Color(hex: "#EC7CD8")
        static let islandSpeaking = Color(hex: "#FCA858")
        /// White mini card inside the cream card.
        static let paper = Color.white
        static let paperHeader = Color(hex: "#F4F5F7")
        static let paperStroke = Color(hex: "#D8DCE3")
        static let paperText = Color(hex: "#292929")
        static let paperLabel = Color(hex: "#424242")
    }

    // MARK: Metrics

    enum Metrics {
        /// Home panel width (measured 516 pt).
        static let homeWidth: CGFloat = 516
        /// Settings panel size (measured 800 x 648 pt).
        static let settingsSize = CGSize(width: 800, height: 648)
        static let dotPitch: CGFloat = 16
        static let dotSize: CGFloat = 1.2
        /// Live window capture of the reference: bottom corners ~18 pt, and
        /// 6 pt concave ears where the panel meets the top of the screen.
        static let panelBottomRadius: CGFloat = 18
        static let panelEarRadius: CGFloat = 6
        /// Top bar: controls from y 6 to 33.5 pt.
        static let topBarHeight: CGFloat = 40
        static let topBarControlHeight: CGFloat = 27
        static let homeSideInset: CGFloat = 20.5
        static let creamRadius: CGFloat = 10
        static let innerCardRadius: CGFloat = 10
    }

    // MARK: Type

    enum Fonts {
        static let greeting = Font.system(size: 17, weight: .bold)
        static let subtitle = Font.system(size: 11.5, weight: .semibold)
        static let primaryPill = Font.system(size: 12, weight: .bold)
        static let pill = Font.system(size: 12, weight: .semibold)
        static let creamHeader = Font.system(size: 8.5, weight: .bold)
        static let creamHeadline = Font.system(size: 14.5, weight: .bold)
        static let creamBody = Font.system(size: 9.5, weight: .medium)
        static let paperLabel = Font.system(size: 8, weight: .semibold)
        static let paperBody = Font.system(size: 11, weight: .bold)
    }
}

// MARK: - Shapes and backgrounds

/// Flat top (it hangs from the screen edge), rounded bottom corners.
struct NotchPanelShape: Shape {
    var bottomRadius: CGFloat = HC.Metrics.panelBottomRadius

    func path(in rect: CGRect) -> Path {
        UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: bottomRadius,
            bottomTrailingRadius: bottomRadius,
            topTrailingRadius: 0,
            style: .continuous
        ).path(in: rect)
    }
}

/// A regular grid of small round dots.
struct DotGrid: View {
    var color: Color = HC.Colors.dot
    var pitch: CGFloat = HC.Metrics.dotPitch
    var dotSize: CGFloat = HC.Metrics.dotSize
    var origin: CGPoint = CGPoint(x: 8, y: 8)

    var body: some View {
        Canvas { context, size in
            var path = Path()
            var y = origin.y
            while y < size.height {
                var x = origin.x
                while x < size.width {
                    path.addEllipse(in: CGRect(x: x - dotSize / 2, y: y - dotSize / 2, width: dotSize, height: dotSize))
                    x += pitch
                }
                y += pitch
            }
            context.fill(path, with: .color(color))
        }
        .allowsHitTesting(false)
    }
}

/// Black notch panel: fill, dot grid, hairline and soft shadow.
struct NotchPanelBackground: View {
    var showsDots = true

    var body: some View {
        ZStack {
            NotchPanelShape().fill(HC.Colors.panel)
            if showsDots {
                DotGrid().clipShape(NotchPanelShape())
            }
            NotchPanelShape().stroke(HC.Colors.panelStroke, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.45), radius: 18, x: 0, y: 10)
    }
}

// MARK: - Top bar controls

/// Dark capsule holding one or more icon buttons (the reference pairs two).
struct HCIconCapsule: View {
    struct Item: Identifiable {
        let id = UUID()
        let systemImage: String
        let help: String
        let action: () -> Void
    }

    let items: [Item]
    var itemWidth: CGFloat = 36

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                HCCapsuleIconButton(systemImage: item.systemImage, width: itemWidth, action: item.action)
                    .help(item.help)
                    .accessibilityLabel(item.help)
            }
        }
        .frame(height: HC.Metrics.topBarControlHeight)
        .background(Capsule(style: .continuous).fill(HC.Colors.control))
        .overlay(Capsule(style: .continuous).stroke(HC.Colors.controlStroke, lineWidth: 1))
    }
}

private struct HCCapsuleIconButton: View {
    let systemImage: String
    let width: CGFloat
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(isHovered ? HC.Colors.controlGlyphBright : HC.Colors.controlGlyph)
                .frame(width: width, height: HC.Metrics.topBarControlHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in withAnimation(PipMotion.hover) { isHovered = hovering } }
        .pointerCursor()
    }
}

/// Pale-blue capsule: the one primary action in the top bar.
struct HCPrimaryCapsuleStyle: ButtonStyle {
    var height: CGFloat = 23.5
    var textColor: Color = HC.Colors.primaryText

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(HC.Fonts.primaryPill)
            .foregroundColor(textColor)
            .lineLimit(1)
            .padding(.horizontal, height > 25 ? 14 : 12)
            .frame(height: height)
            .background(
                Capsule(style: .continuous)
                    .fill(LinearGradient(colors: [HC.Colors.primaryTop, HC.Colors.primaryBottom], startPoint: .top, endPoint: .bottom))
            )
            .modifier(HCGloss(rimTop: HC.Colors.primaryStroke, rimBottom: HC.Colors.primaryStrokeBottom))
            .brightness(configuration.isPressed ? -0.06 : 0)
            .contentShape(Capsule())
            .pointerCursor()
    }
}

/// The gear at the top-right: a bare grey glyph, no button chrome (live capture).
struct HCGearButton: View {
    let action: () -> Void

    var body: some View {
        HCBareIconButton(systemImage: "gearshape.fill", help: "Settings", action: action)
    }
}

/// A filled #2F2F2F capsule with a white glyph (top-left in the reference),
/// 33.5 x 23.5 pt.
struct HCRoundIconButton: View {
    let systemImage: String
    let help: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(HC.Colors.roundButtonGlyph)
                .frame(width: 33.5, height: 23.5)
                .background(Capsule(style: .continuous).fill(HC.Colors.roundButton.opacity(isHovered ? 1 : 0.92)))
                .brightness(isHovered ? 0.04 : 0)
                .contentShape(Capsule())
        }
        .buttonStyle(HCPressStyle())
        .help(help)
        .accessibilityLabel(help)
        .onHover { hovering in withAnimation(PipMotion.hover) { isHovered = hovering } }
        .pointerCursor()
    }
}

/// A bare grey glyph that brightens on hover (no background), 24 x 23.5 pt hit area.
struct HCBareIconButton: View {
    let systemImage: String
    let help: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(isHovered ? HC.Colors.controlGlyphBright : HC.Colors.bareGlyph)
                .frame(width: 24, height: 23.5)
                .contentShape(Rectangle())
        }
        .buttonStyle(HCPressStyle())
        .help(help)
        .accessibilityLabel(help)
        .onHover { hovering in withAnimation(PipMotion.hover) { isHovered = hovering } }
        .pointerCursor()
    }
}

/// Press feedback without layout shift: dims slightly while held.
struct HCPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Bottom capsules

struct HCPillStyle: ButtonStyle {
    enum Kind { case mint, dark }
    var kind: Kind

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(HC.Fonts.pill)
            .lineLimit(1)
            .foregroundColor(kind == .mint ? HC.Colors.mintText : HC.Colors.darkPillText)
            .padding(.horizontal, 12)
            .frame(height: 32.5)
            .background(
                Capsule(style: .continuous).fill(
                    kind == .mint
                        ? AnyShapeStyle(LinearGradient(colors: [HC.Colors.mintTop, HC.Colors.mintBottom], startPoint: .top, endPoint: .bottom))
                        : AnyShapeStyle(HC.Colors.darkPill)
                )
            )
            .modifier(HCGloss(rimTop: kind == .mint ? HC.Colors.mintStroke : .white.opacity(0.06),
                              rimBottom: kind == .mint ? HC.Colors.mintStrokeBottom : .white.opacity(0.03),
                              highlight: kind == .mint ? 0.35 : 0))
            .brightness(configuration.isPressed ? -0.06 : 0)
            .contentShape(Capsule())
            .pointerCursor()
    }
}


/// The glossy capsule finish sampled from the reference: a 1 pt rim that
/// darkens toward the bottom, plus a faint light rim just inside the bottom
/// edge, so the capsule reads as a lit, slightly convex button.
struct HCGloss: ViewModifier {
    var rimTop: Color
    var rimBottom: Color
    var highlight: Double = 0.4

    func body(content: Content) -> some View {
        content
            .overlay(
                Capsule(style: .continuous)
                    .inset(by: 1)
                    .stroke(LinearGradient(colors: [.white.opacity(0), .white.opacity(highlight)],
                                           startPoint: UnitPoint(x: 0.5, y: 0.55), endPoint: .bottom), lineWidth: 1)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(LinearGradient(colors: [rimTop, rimBottom], startPoint: .top, endPoint: .bottom), lineWidth: 1)
            )
    }
}
