//
//  CompanionPanelView.swift
//  Pip
//
//  The Home panel that hangs from the top of the screen. Layout copied from
//  a still 2x capture of the reference notch panel (516 x 403 pt):
//    top bar      y 6-33.5   dark icon capsule (left), pale-blue action + gear (right)
//    greeting     y 48       17 pt bold, centred; subtitle 11.5 pt semibold
//    cream card   y 116.5    345 x 220, inset header strip, text column left,
//                            a deck of white cards right, one pale-blue button
//    pills        y 352.5    mint (left), dark status, dark icon cluster (right)
//  Tokens live in App/UI/HCStyle.swift.
//

import AVFoundation
import PipCore
import SwiftUI

struct CompanionPanelView: View {
    @ObservedObject var companionManager: CompanionManager
    @ObservedObject private var providerSettings = ProviderSettings.shared
    /// Observed only so the panel refreshes when the local model is toggled.
    @ObservedObject private var localSettings = LocalProviderSettings.shared

    @AppStorage(BuddyPalette.storageKey) private var buddyColorHex: String = BuddyPalette.defaultHex

    /// Fixed clock for snapshot tests; nil means "now".
    var now: Date? = nil

    /// Snapshot tests force a state; the app always passes nil.
    enum ForcedState { case ready, needsKey }
    var forcedState: ForcedState? = nil

    static let panelHeight: CGFloat = 403

    private var buddyColor: Color { Color(hex: BuddyPalette.resolvedHex(buddyColorHex)) }
    private var permissionsOK: Bool { forcedState != nil || companionManager.allPermissionsGranted }
    private var onboarded: Bool { forcedState != nil || companionManager.hasCompletedOnboarding }
    private var isSteadyState: Bool { onboarded && permissionsOK }
    private var needsKey: Bool { forcedState.map { $0 == .needsKey } ?? !ProviderRegistry.shared.canAnswer }

    var body: some View {
        ZStack(alignment: .top) {
            NotchPanelBackground()

            VStack(spacing: 0) {
                topBar
                greeting.padding(.top, 15.5)
                creamCard.padding(.top, 25.5)
                bottomPills.padding(.top, 16.5)
                Spacer(minLength: 0)
            }
        }
        .frame(width: HC.Metrics.homeWidth, height: Self.panelHeight, alignment: .top)
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 0) {
            // Live capture: a filled capsule button at x 22, then a bare grey glyph.
            HCRoundIconButton(
                systemImage: companionManager.isClickyCursorEnabled ? "cursorarrow.rays" : "cursorarrow",
                help: companionManager.isClickyCursorEnabled ? "Hide Pip's cursor" : "Show Pip's cursor"
            ) {
                companionManager.setClickyCursorEnabled(!companionManager.isClickyCursorEnabled)
            }
            .padding(.leading, 1.5)
            HCBareIconButton(systemImage: "power", help: "Quit Pip") { NSApp.terminate(nil) }
                .padding(.leading, 7)

            Spacer()

            Button(needsKey ? "Add key" : modelPillTitle) {
                SettingsWindowController.shared.show(pane: .providers, openPasteKeySheet: needsKey)
            }
            .buttonStyle(HCPrimaryCapsuleStyle())
            .help("Provider and model")
            .padding(.trailing, 25.5)

            HCGearButton { SettingsWindowController.shared.show() }
        }
        .padding(.leading, HC.Metrics.homeSideInset)
        .padding(.trailing, 26)
        .padding(.top, 8)
        .frame(height: 33.5, alignment: .top)
    }

    private var modelPillTitle: String {
        if forcedState == nil, localSettings.useLocalProvider {
            return localSettings.selectedModelID.isEmpty ? "Local" : localSettings.selectedModelID
        }
        return Self.shortModelName(providerSettings.selectedModelDisplayName)
    }

    // MARK: - Greeting

    private var greeting: some View {
        VStack(spacing: 7) {
            Text(Self.greetingText(for: now ?? Date()))
                .font(HC.Fonts.greeting)
                .foregroundColor(HC.Colors.greeting)
            Text(subtitleText)
                .font(HC.Fonts.subtitle)
                .foregroundColor(HC.Colors.subtitle)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    static func greetingText(for date: Date, fullName: String = NSFullUserName()) -> String {
        let hour = Calendar.current.component(.hour, from: date)
        let part: String
        switch hour {
        case 5..<12: part = "Morning"
        case 12..<17: part = "Afternoon"
        case 17..<22: part = "Evening"
        default: part = "Hi"
        }
        // "Hoa Tinh" and "hoa-tinh" both become "Hoa".
        let firstWord = fullName.split(whereSeparator: { $0 == " " || $0 == "-" || $0 == "." || $0 == "_" }).first.map(String.init) ?? ""
        let firstName = firstWord.prefix(1).uppercased() + firstWord.dropFirst()
        return firstName.isEmpty ? "\(part)." : "\(part), \(firstName)."
    }

    /// "claude-sonnet-4-6" -> "Sonnet 4.6"; anything else passes through.
    static func shortModelName(_ name: String) -> String {
        let parts = name.lowercased().split(separator: "-")
        guard parts.first == "claude", parts.count >= 2 else { return name }
        let family = parts[1].prefix(1).uppercased() + parts[1].dropFirst()
        let version = parts.dropFirst(2).prefix(while: { $0.allSatisfy(\.isNumber) && $0.count <= 2 }).joined(separator: ".")
        return version.isEmpty ? family : "\(family) \(version)"
    }

    private var subtitleText: String {
        if !permissionsOK { return "\(missingPermissionCount) permissions to go" }
        if !onboarded { return "Ready when you are" }
        if needsKey { return "One key and we're off" }
        switch companionManager.voiceState {
        case .idle: return "Ask about anything on screen"
        case .listening: return "Listening…"
        case .processing: return "Thinking…"
        case .responding: return "Speaking…"
        }
    }

    private var missingPermissionCount: Int {
        [companionManager.hasMicrophonePermission,
         companionManager.hasAccessibilityPermission,
         companionManager.hasScreenRecordingPermission,
         companionManager.hasScreenContentPermission].filter { !$0 }.count
    }

    // MARK: - Cream card

    private var creamCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text("Pip").foregroundColor(HC.Colors.creamHeaderText)
                Text("·").foregroundColor(HC.Colors.creamHeaderMuted)
                Text(cardStatus).foregroundColor(HC.Colors.creamHeaderMuted).fontWeight(.regular)
            }
            .font(HC.Fonts.creamHeader)
            .frame(maxWidth: .infinity)
            .frame(height: 25)
            .background(HC.Colors.creamHeader)
            .overlay(alignment: .bottom) { Rectangle().fill(HC.Colors.creamStroke).frame(height: 1) }

            ZStack(alignment: .topLeading) {
                textColumn
                    .padding(.leading, 16.5)
                    .padding(.top, 33.25)
                deck
                    .padding(.leading, 154.5)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: 153, alignment: .top)

            Button(action: primaryAction) {
                HStack(spacing: 6) {
                    Image(systemName: primaryIcon).font(.system(size: 11, weight: .semibold))
                    Text(primaryTitle)
                }
                .font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(HCPrimaryCapsuleStyle(height: 28, textColor: .black))
            .padding(.bottom, 4.5)
            .frame(maxWidth: .infinity)
        }
        .frame(width: 335.5, height: 210.5, alignment: .top)
        .background(
            ZStack {
                HC.Colors.cream
                DotGrid(color: HC.Colors.creamDot, pitch: 11.25, dotSize: 1.5, origin: CGPoint(x: 11, y: 10.5))
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        // The cream sheet sits in a 4.5 pt dark bezel, like the reference.
        .padding(4.5)
        .background(RoundedRectangle(cornerRadius: 11.5, style: .continuous).fill(Color(hex: "#242424")))
        .overlay(
            RoundedRectangle(cornerRadius: 11.5, style: .continuous)
                .stroke(Color(hex: "#3B3B3B"), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.4), radius: 10, x: 0, y: 4)
    }

    private var cardStatus: String {
        if !permissionsOK { return "\(missingPermissionCount) to grant" }
        if !onboarded { return "all granted" }
        if needsKey { return "needs a key" }
        return "ready"
    }

    // Left column: big two-line headline, one grey line, a row of round icons.
    private var textColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(headline)
                .font(HC.Fonts.creamHeadline)
                .foregroundColor(HC.Colors.creamText)
                .lineSpacing(0.5)
                .fixedSize(horizontal: false, vertical: true)
            Text(bodyLine)
                .font(HC.Fonts.creamBody)
                .foregroundColor(HC.Colors.creamSecondary)
                .padding(.top, 6)
            HStack(spacing: 6) {
                capabilityDot("mic.fill", on: companionManager.hasMicrophonePermission || forcedState != nil, help: "Microphone")
                capabilityDot("eye.fill", on: companionManager.hasScreenRecordingPermission || forcedState != nil, help: "Screen")
                capabilityDot("speaker.wave.2.fill", on: true, help: "Voice")
            }
            .padding(.top, 8)
        }
        .frame(width: 140, alignment: .leading)
    }

    private var headline: String {
        if !permissionsOK { return "Let Pip see\nand hear" }
        if !onboarded { return "You're all\nset up" }
        if needsKey { return "Add your\nAnthropic key" }
        return "Point, ask,\nI'll answer"
    }

    private var bodyLine: String {
        if !permissionsOK { return "Only while you hold the keys." }
        if !onboarded { return "Hit Start to meet Pip." }
        if needsKey { return "About 1¢ a question." }
        return "Hold ⌃ + ⌥ and talk."
    }

    private func capabilityDot(_ symbol: String, on: Bool, help: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 7.5, weight: .bold))
            .foregroundColor(on ? Color(hex: "#1F1F1F") : Color(hex: "#B0B0B0"))
            .frame(width: 16, height: 16)
            .background(Circle().fill(Color.white))
            .overlay(Circle().stroke(Color.black.opacity(0.06), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.08), radius: 1, x: 0, y: 0.5)
            .help(help)
    }

    // MARK: Deck of white cards

    /// Front card 181 x 104 with two cards behind it peeking 25 and 13 pt above it.
    private var deck: some View {
        ZStack(alignment: .topLeading) {
            deckSheet(color: Color(hex: "#E9E9E9"))
                .frame(width: 151, height: 60)
                .offset(x: 24.5, y: 0)
            deckSheet(color: Color(hex: "#EEEEEE"))
                .frame(width: 170, height: 70)
                .offset(x: 6, y: 11.5)
            frontCard
                .frame(width: 181, height: 104)
                .offset(x: 0, y: 24)
        }
        .frame(width: 181, height: 128, alignment: .topLeading)
    }

    private func deckSheet(color: Color) -> some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(color)
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Color(hex: "#D8D8D8"), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.06), radius: 2, x: 0, y: 1)
    }

    private var frontCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Image(systemName: isSteadyState ? "cursorarrow" : "lock.fill")
                    .font(.system(size: 8, weight: .bold))
                Text(isSteadyState ? "CURSOR" : "PERMISSIONS")
                    .font(HC.Fonts.paperLabel)
                    .tracking(0.6)
            }
            .foregroundColor(Color(hex: "#666666"))
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 19)
            .background(Color(hex: "#E4E4E4"))

            Group {
                if isSteadyState { cursorPicker } else { permissionList }
            }
            .padding(.horizontal, 18)
            .padding(.top, isSteadyState ? 9 : 5)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(hex: "#F7F7F7"))
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Color(hex: "#D8D8D8"), lineWidth: 0.5))
        // Live still: the front card casts a soft shadow ~15 pt onto the cream
        // (45 levels darker 3 pt below its edge).
        .shadow(color: .black.opacity(0.07), radius: 1, x: 0, y: 1)
        .shadow(color: .black.opacity(0.30), radius: 6, x: 0, y: 4)
    }

    private var cursorPicker: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Pick the colour\nof my cursor")
                .font(HC.Fonts.paperBody)
                .foregroundColor(Color(hex: "#111111"))
                .lineSpacing(1)
            HStack(spacing: 5) {
                ForEach(BuddyPalette.swatches.prefix(4)) { swatch in
                    swatchButton(hex: swatch.hex, name: swatch.name)
                }
                customSwatch
            }
        }
    }

    private func swatchButton(hex: String, name: String) -> some View {
        let color = Color(hex: hex)
        let isSelected = BuddyPalette.resolvedHex(buddyColorHex) == hex
        return Button {
            withAnimation(PipMotion.select) { buddyColorHex = hex }
        } label: {
            Triangle()
                .fill(color)
                .frame(width: 9, height: 9)
                .rotationEffect(.degrees(-35))
                .frame(width: 22, height: 22)
                .background(Circle().fill(isSelected ? color.opacity(0.16) : Color.white))
                .overlay(Circle().stroke(isSelected ? color : Color(hex: "#DDDDDD"), lineWidth: isSelected ? 1.5 : 0.5))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .help(name)
        .accessibilityLabel("\(name) cursor")
    }

    private var isCustomColorSelected: Bool {
        !BuddyPalette.swatches.prefix(4).contains { $0.hex == BuddyPalette.resolvedHex(buddyColorHex) }
    }

    private var customSwatch: some View {
        ColorPicker(
            selection: Binding(
                get: { buddyColor },
                set: { newColor in
                    if let hex = newColor.pipClampedForGlow.pipHexString { buddyColorHex = hex }
                }
            ),
            supportsOpacity: false
        ) { Text("Custom") }
        .labelsHidden()
        .frame(width: 22, height: 22)
        .overlay(
            Circle().stroke(isCustomColorSelected ? buddyColor : Color.clear, lineWidth: 1.5).allowsHitTesting(false)
        )
        .help("Custom colour")
    }

    private var permissionList: some View {
        VStack(alignment: .leading, spacing: 3) {
            permissionRow("Microphone", granted: companionManager.hasMicrophonePermission) {
                if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
                    AVCaptureDevice.requestAccess(for: .audio) { _ in }
                } else if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                    NSWorkspace.shared.open(url)
                }
            }
            permissionRow("Accessibility", granted: companionManager.hasAccessibilityPermission) {
                WindowPositionManager.requestAccessibilityPermission()
            }
            permissionRow("Screen Recording", granted: companionManager.hasScreenRecordingPermission) {
                WindowPositionManager.requestScreenRecordingPermission()
            }
            permissionRow("Screen Content", granted: companionManager.hasScreenContentPermission) {
                companionManager.requestScreenContentPermission()
            }
        }
    }

    private func permissionRow(_ title: String, granted: Bool, grant: @escaping () -> Void) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(Color(hex: "#111111"))
            Spacer(minLength: 2)
            if granted {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Color(hex: "#2DA44E"))
                    .accessibilityLabel("Granted")
            } else {
                Button("Grant", action: grant)
                    .buttonStyle(.plain)
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 6)
                    .frame(height: 14)
                    .background(Capsule().fill(Color(hex: "#1F1F1F")))
                    .pointerCursor()
            }
        }
        .frame(height: 17)
    }

    // MARK: Primary action (pale-blue button at the card's foot)

    private var primaryTitle: String {
        if !permissionsOK { return "Grant access" }
        if !onboarded { return "Start" }
        if needsKey { return "Add key" }
        return "Settings"
    }

    private var primaryIcon: String {
        if !permissionsOK { return "lock.open.fill" }
        if !onboarded { return "play.fill" }
        if needsKey { return "key.fill" }
        return "slider.horizontal.3"
    }

    private func primaryAction() {
        if !permissionsOK {
            if !companionManager.hasAccessibilityPermission {
                WindowPositionManager.requestAccessibilityPermission()
            } else if !companionManager.hasScreenRecordingPermission {
                WindowPositionManager.requestScreenRecordingPermission()
            } else if !companionManager.hasScreenContentPermission {
                companionManager.requestScreenContentPermission()
            } else {
                AVCaptureDevice.requestAccess(for: .audio) { _ in }
            }
        } else if !onboarded {
            companionManager.triggerOnboarding()
        } else if needsKey {
            SettingsWindowController.shared.show(pane: .providers, openPasteKeySheet: true)
        } else {
            SettingsWindowController.shared.show()
        }
    }

    // MARK: - Bottom pills

    private var bottomPills: some View {
        HStack(spacing: 12) {
            Button {
                companionManager.setClickyCursorEnabled(!companionManager.isClickyCursorEnabled)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: companionManager.isClickyCursorEnabled ? "eye.slash" : "eye")
                        .font(.system(size: 12, weight: .semibold))
                    Text(companionManager.isClickyCursorEnabled ? "Hide Pip" : "Show Pip")
                }
            }
            .buttonStyle(HCPillStyle(kind: .mint))

            statusPill

            Spacer()

            Button {
                SettingsWindowController.shared.show(pane: .voice)
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "waveform")
                    Image(systemName: "mic.fill")
                    Image(systemName: "plus")
                }
                .font(.system(size: 11.5, weight: .semibold))
            }
            .buttonStyle(HCPillStyle(kind: .dark))
            .help("Voice settings")
        }
        .padding(.horizontal, 19.5)
    }

    /// Dark capsule with a coloured ring + text ("Back in 6h 50m" in the reference).
    private var statusPill: some View {
        let (text, color): (String, Color) = {
            if !permissionsOK || !onboarded { return ("Setup", Color(hex: "#FF9F0A")) }
            if needsKey { return ("No key yet", Color(hex: "#FF3B30")) }
            switch companionManager.voiceState {
            case .idle: return ("Ready", Color(hex: "#30D158"))
            case .listening: return ("Listening", HC.Colors.islandListening)
            case .processing: return ("Thinking", HC.Colors.islandThinking)
            case .responding: return ("Speaking", HC.Colors.islandSpeaking)
            }
        }()
        return HStack(spacing: 8) {
            Circle()
                .stroke(color, lineWidth: 2)
                .frame(width: 13, height: 13)
            Text(text).foregroundColor(color)
        }
        .font(HC.Fonts.pill)
        .padding(.horizontal, 12)
        .frame(height: 28)
        .background(Capsule(style: .continuous).fill(HC.Colors.statusPill))
    }
}
