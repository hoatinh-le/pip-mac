//
//  DesignSystem+Pip.swift
//  Pip
//
//  Tokens and small components for the HeyClicky-style look (docs/ui-spec.md
//  §1 and §2.9, quick-win restyle §4.1). The upstream tokens stay in
//  DesignSystem.swift; everything added for Pip's look lives here so the
//  restyle is easy to review.
//

import AppKit
import PipCore
import SwiftUI

// MARK: - Colours

extension DS.Colors {
    /// Notch island and the black panel.
    static let notch = Color(hex: "#000000")
    /// Floating cards (missing-key card, notch cards) and the dark reply card.
    static let card = Color(hex: "#151515")
    /// The round ✕ on cards.
    static let closeButtonFill = Color(hex: "#2A2A2C")
    static let closeButtonStroke = Color(hex: "#3A3A3A")
    static let closeButtonGlyph = Color(hex: "#A9A9AE")
    /// Primary pill buttons are white with near-black text.
    static let pillWhite = Color(hex: "#FFFFFF")
    static let textOnLight = Color(hex: "#111111")
    /// Primary text on pure black.
    static let textOnBlack = Color(hex: "#F5F5F7")
    /// Stroke of secondary pills and unselected speed pills.
    static let pillStroke = Color(hex: "#3D3D3D")

    /// Fixed island state colours (decision D2), not the buddy colour.
    static let islandListening = Color(hex: "#5FE8F5")
    static let islandThinking = Color(hex: "#EC7CD8")
    static let islandSpeaking = Color(hex: "#FCA858")

    /// The user's cursor-buddy colour (Home › Cursor). Drives the triangle,
    /// its glow, the pointer bubble and selected states. Views that must
    /// redraw when it changes also read `@AppStorage(BuddyPalette.storageKey)`.
    static var buddy: Color {
        Color(hex: BuddyPalette.resolvedHex(UserDefaults.standard.string(forKey: BuddyPalette.storageKey)))
    }
}

// MARK: - Type styles (spec §1.2)

enum PipType {
    static let micro = Font.system(size: 10, weight: .semibold, design: .rounded)
    static let caption = Font.system(size: 11)
    static let bubble = Font.system(size: 11, weight: .medium)
    static let footnote = Font.system(size: 12, weight: .medium)
    static let body = Font.system(size: 13)
    static let bodyEmph = Font.system(size: 13, weight: .semibold)
    static let headline = Font.system(size: 14, weight: .semibold)
    static let cardTitle = Font.system(size: 15, weight: .bold)
    static let pageTitle = Font.system(size: 20, weight: .bold)
    static let keycapGlyph = Font.system(size: 12, weight: .medium, design: .monospaced)
    static let keycapWord = Font.system(size: 12, weight: .medium)
}

// MARK: - Radii and motion (spec §1.4, §1.7)

enum PipRadius {
    static let bubble: CGFloat = 6
    static let small: CGFloat = 8
    static let panel: CGFloat = 12
    static let card: CGFloat = 16
    static let sheet: CGFloat = 20
}

enum PipLayout {
    /// Panel width (decision D1).
    static let panelWidth: CGFloat = 440
    static let panelInset: CGFloat = 16
}

enum PipMotion {
    static let hover = Animation.easeOut(duration: 0.15)
    static let select = Animation.spring(response: 0.3, dampingFraction: 0.8)
}

// MARK: - Buttons (spec §2.9)

/// White capsule, near-black 13 pt semibold label: the main action on a card or row.
struct PrimaryPillButtonStyle: ButtonStyle {
    var height: CGFloat = 28

    func makeBody(configuration: Configuration) -> some View {
        PillBody(configuration: configuration, height: height, isPrimary: true)
    }
}

/// Dark capsule with a thin stroke and white label: secondary actions.
struct SecondaryPillButtonStyle: ButtonStyle {
    var height: CGFloat = 28

    func makeBody(configuration: Configuration) -> some View {
        PillBody(configuration: configuration, height: height, isPrimary: false)
    }
}

private struct PillBody: View {
    let configuration: ButtonStyleConfiguration
    let height: CGFloat
    let isPrimary: Bool
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        configuration.label
            .font(PipType.bodyEmph)
            .lineLimit(1)
            // Reference look: primary = pale-blue capsule, secondary = light grey capsule.
            .foregroundColor(isPrimary ? HC.Colors.primaryText : Color(hex: "#111111"))
            .padding(.horizontal, 14)
            .frame(height: height)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        isPrimary
                            ? AnyShapeStyle(LinearGradient(colors: [HC.Colors.primaryTop, HC.Colors.primaryBottom], startPoint: .top, endPoint: .bottom))
                            : AnyShapeStyle(Color(hex: "#E5E5E5"))
                    )
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(isPrimary ? HC.Colors.primaryStroke : Color(hex: "#F5F5F5"), lineWidth: 1)
            )
            .brightness(configuration.isPressed ? -0.08 : (isHovered ? 0.04 : 0))
            .opacity(isEnabled ? 1 : 0.4)
            .contentShape(Capsule())
            .onHover { hovering in
                withAnimation(PipMotion.hover) { isHovered = hovering }
            }
            .pointerCursor(isEnabled: isEnabled)
    }
}

// MARK: - Small components

/// A keyboard key, e.g. [⌃ control].
struct KeycapChip: View {
    let glyph: String
    let word: String

    var body: some View {
        HStack(spacing: 4) {
            Text(glyph).font(PipType.keycapGlyph)
            Text(word).font(PipType.keycapWord)
        }
        .foregroundColor(DS.Colors.textOnBlack)
        .padding(.horizontal, 8)
        .frame(height: 22)
        .background(
            RoundedRectangle(cornerRadius: PipRadius.bubble, style: .continuous)
                .fill(DS.Colors.surface2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PipRadius.bubble, style: .continuous)
                .stroke(DS.Colors.borderSubtle, lineWidth: 1)
        )
    }
}

/// The round ✕ used on cards and the panel.
struct CloseCircleButton: View {
    var size: CGFloat = 22
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(DS.Colors.closeButtonGlyph)
                .frame(width: size, height: size)
                .background(Circle().fill(DS.Colors.closeButtonFill))
                .overlay(Circle().stroke(DS.Colors.closeButtonStroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .accessibilityLabel("Close")
    }
}

/// An 8 pt dot with a soft glow.
struct StatusDot: View {
    let color: Color
    var size: CGFloat = 8

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .shadow(color: color.opacity(0.6), radius: 4)
    }
}

/// "PERMISSIONS", "CURSOR": micro, uppercase, tertiary.
struct SectionLabel: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(PipType.micro)
            .tracking(0.6)
            .foregroundColor(DS.Colors.textTertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Five equal speed capsules (Settings › Voice, spec U11).
struct SpeedPills: View {
    @Binding var speed: Double
    var values: [Double] = [0.5, 0.75, 1.0, 1.25, 1.5]
    var accent: Color = DS.Colors.buddy

    var body: some View {
        HCSegmented(
            options: values,
            isSelected: { abs(speed - $0) < 0.01 },
            label: { Self.label(for: $0) },
            select: { speed = $0 }
        )
    }

    static func label(for value: Double) -> String {
        let text = value == value.rounded() ? String(Int(value)) : String(value)
        return text + "×"
    }
}

/// The dark reply card for text answers (spec U25, decision D6).
struct ReplyCard<Content: View>: View {
    @ViewBuilder let content: Content

    /// Same look as the streaming reply next to the buddy (App/UI/HCBuddy.swift).
    var body: some View {
        content.hcReplyCard(maxWidth: 360)
    }
}

/// The reference segmented control: a dark track, dark segments and a
/// pale-blue selected segment (Settings › Voice speed, General › Pointing).
struct HCSegmented<Option: Hashable>: View {
    let options: [Option]
    let isSelected: (Option) -> Bool
    let label: (Option) -> String
    let select: (Option) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.self) { option in
                let selected = isSelected(option)
                Button {
                    withAnimation(PipMotion.select) { select(option) }
                } label: {
                    Text(label(option))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(selected ? Color(hex: "#090909") : Color(hex: "#8A8A8A"))
                        .padding(.horizontal, 15)
                        .frame(height: 27.5)
                        .background(
                            RoundedRectangle(cornerRadius: 8.5, style: .continuous).fill(
                                selected
                                    ? AnyShapeStyle(LinearGradient(colors: [Color(hex: "#E2E4FF"), Color(hex: "#D4CAFF")], startPoint: .top, endPoint: .bottom))
                                    : AnyShapeStyle(Color(hex: "#2D2D2D"))
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                                .stroke(selected ? Color(hex: "#91A8FF") : Color.clear, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointerCursor()
                .accessibilityAddTraits(selected ? [.isSelected] : [])
            }
        }
        .padding(0.5)
        .background(RoundedRectangle(cornerRadius: 9.5, style: .continuous).fill(Color(hex: "#222222")))
    }
}

// MARK: - Buddy colour helpers

extension Color {
    /// "#RRGGBB" in sRGB, for storing a ColorPicker choice.
    var pipHexString: String? {
        guard let rgb = NSColor(self).usingColorSpace(.sRGB) else { return nil }
        return BuddyPalette.hex(red: Double(rgb.redComponent), green: Double(rgb.greenComponent), blue: Double(rgb.blueComponent))
    }

    /// The same hue with saturation >= 0.5 and brightness >= 0.7, so a custom
    /// buddy colour still glows on dark and light apps.
    var pipClampedForGlow: Color {
        guard let hsb = NSColor(self).usingColorSpace(.sRGB) else { return self }
        let clamped = BuddyPalette.clampedForGlow(
            hue: Double(hsb.hueComponent), saturation: Double(hsb.saturationComponent), brightness: Double(hsb.brightnessComponent))
        return Color(hue: clamped.hue, saturation: clamped.saturation, brightness: clamped.brightness)
    }
}
