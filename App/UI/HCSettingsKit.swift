//
//  HCSettingsKit.swift
//  Pip
//
//  Building blocks for the Settings panel, measured from 2x captures of
//  the reference app's 800 x 648 pt settings panel:
//    top bar      48.5 pt, black, same controls as the Home panel
//    sidebar      199.5 pt, #1E1E1E, 1 pt #2D2D2D divider
//    sidebar row  164 x 41 pt every 44.5 pt, 22 pt pastel icon tile at x 32,
//                 13 pt semibold label at x 66; selected row #282828 fill
//                 with a 1 pt #393939 stroke, radius 8
//    page         header tile 32 pt + 19.5 pt bold title + 12.5 pt subtitle;
//                 section heading 13 pt semibold #989898; cards #282828,
//                 1 pt #393939, radius 12.5; rows ~59.5 pt with 13.5 pt
//                 semibold labels and 11.5 pt grey captions
//    toggle       46.5 x 24 pt: on = pale-blue track + black knob,
//                 off = grey track + white knob
//

import SwiftUI

extension HC {
    enum Settings {
        static let topBarHeight: CGFloat = 48.5
        static let sidebarWidth: CGFloat = 199.5
        static let sidebarFill = Color(hex: "#1E1E1E")
        static let paneFill = Color(hex: "#1E1E1E")
        static let paneDot = Color(hex: "#333333")
        static let divider = Color(hex: "#2D2D2D")
        static let cardFill = Color(hex: "#282828")
        static let cardStroke = Color(hex: "#393939")
        static let rowDivider = Color(hex: "#393939")
        static let selectedRowFill = Color(hex: "#282828")
        static let selectedRowStroke = Color(hex: "#393939")
        static let sidebarLabel = Color(hex: "#A3A3A3")
        static let sidebarLabelSelected = Color(hex: "#F3F3F3")
        static let sectionHeader = Color(hex: "#5A5A5A")
        static let versionText = Color(hex: "#555555")
        static let title = Color(hex: "#F2F2F2")
        static let subtitle = Color(hex: "#8B8B8B")
        static let heading = Color(hex: "#989898")
        static let rowTitle = Color(hex: "#F2F2F2")
        static let rowCaption = Color(hex: "#8A8A8A")
        static let cardRadius: CGFloat = 12.5
        static let pageLeading: CGFloat = 25.5
        static let pageTrailing: CGFloat = 43.5
    }
}

// MARK: - Icon tile

/// Pastel rounded square with a darker glyph of the same hue.
struct HCIconTile: View {
    let systemImage: String
    let fill: Color
    let glyph: Color
    var size: CGFloat = 22

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.5, weight: .bold))
            .foregroundColor(glyph)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.23, style: .continuous).fill(fill))
    }
}

// MARK: - Sidebar

struct HCSidebarRow: View {
    let title: String
    let tile: HCIconTile
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                tile
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .foregroundColor(isSelected || isHovered ? HC.Settings.sidebarLabelSelected : HC.Settings.sidebarLabel)
                Spacer(minLength: 0)
            }
            .padding(.leading, 12)
            .frame(width: 164, height: 41)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? HC.Settings.selectedRowFill : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(isSelected ? HC.Settings.selectedRowStroke : Color.clear, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .pointerCursor()
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

struct HCSidebarHeader: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 9, weight: .bold))
            .tracking(1)
            .foregroundColor(HC.Settings.sectionHeader)
            .padding(.leading, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Page header

struct HCPageHeader: View {
    let title: String
    let subtitle: String?
    let tile: HCIconTile

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            tile
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 19.5, weight: .bold))
                    .foregroundColor(HC.Settings.title)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(HC.Settings.subtitle)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, -4)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Toggle

struct HCToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.label
            HCSwitch(isOn: configuration.isOn) {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) { configuration.isOn.toggle() }
            }
        }
    }
}

private struct HCSwitch: View {
    let isOn: Bool
    let toggle: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: toggle) {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule(style: .continuous)
                    .fill(
                        isOn
                            ? AnyShapeStyle(LinearGradient(colors: [Color(hex: "#E6EFFF"), Color(hex: "#93AADC")], startPoint: .top, endPoint: .bottom))
                            : AnyShapeStyle(Color(hex: "#5E5E66"))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(isOn ? Color(hex: "#7C8FE0") : Color(hex: "#6E6E74"), lineWidth: 1)
                    )
                Circle()
                    .fill(isOn ? Color.black : Color(hex: "#F1F1F1"))
                    .frame(width: 18, height: 18)
                    .shadow(color: .black.opacity(isOn ? 0 : 0.25), radius: 1.5, x: 0, y: 1)
                    .padding(.horizontal, 3.5)
            }
            .frame(width: 46.5, height: 24)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.45)
        .pointerCursor(isEnabled: isEnabled)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

// MARK: - Buttons

/// Light grey capsule with black text ("Check for updates" in the reference).
struct HCLightCapsuleStyle: ButtonStyle {
    var height: CGFloat = 30.5

    func makeBody(configuration: Configuration) -> some View {
        HCLightCapsuleBody(configuration: configuration, height: height)
    }
}

private struct HCLightCapsuleBody: View {
    let configuration: ButtonStyleConfiguration
    let height: CGFloat
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .foregroundColor(Color(hex: "#111111"))
            .padding(.horizontal, 16)
            .frame(height: height)
            .background(Capsule(style: .continuous).fill(Color(hex: "#E5E5E5")))
            .overlay(Capsule(style: .continuous).stroke(Color(hex: "#F5F5F5"), lineWidth: 1))
            .brightness(configuration.isPressed ? -0.1 : (isHovered ? 0.03 : 0))
            .opacity(isEnabled ? 1 : 0.4)
            .contentShape(Capsule())
            .onHover { isHovered = $0 }
            .pointerCursor(isEnabled: isEnabled)
    }
}
