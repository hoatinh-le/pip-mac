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
        /// Greeting and subtitle on black.
        static let greeting = Color(hex: "#EDEDED")
        static let subtitle = Color(hex: "#B4B4B4")
        /// Pale-blue primary capsule ("Upgrade" in the reference).
        static let primaryTop = Color(hex: "#DCE6FF")
        static let primaryBottom = Color(hex: "#A9C1F5")
        static let primaryStroke = Color(hex: "#7C8CF0")
        static let primaryText = Color(hex: "#111522")
        /// Mint capsule (bottom-left action).
        static let mintTop = Color(hex: "#E6F6E5")
        static let mintBottom = Color(hex: "#C3E5C0")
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
        static let panelBottomRadius: CGFloat = 16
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
        static let primaryPill = Font.system(size: 12, weight: .medium)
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
            .overlay(Capsule(style: .continuous).stroke(HC.Colors.primaryStroke.opacity(0.8), lineWidth: 1))
            .shadow(color: HC.Colors.primaryStroke.opacity(0.25), radius: 2)
            .brightness(configuration.isPressed ? -0.06 : 0)
            .contentShape(Capsule())
            .pointerCursor()
    }
}

/// The round-ended gear button at the top-right.
struct HCGearButton: View {
    let action: () -> Void

    var body: some View {
        HCIconCapsule(items: [.init(systemImage: "gearshape.fill", help: "Settings", action: action)], itemWidth: 36.5)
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
            .shadow(color: .black.opacity(0.10), radius: 3, x: 0, y: 2)
            .brightness(configuration.isPressed ? -0.06 : 0)
            .contentShape(Capsule())
            .pointerCursor()
    }
}
