//
//  CompanionPanelView.swift
//  Pip
//
//  The SwiftUI content hosted inside the menu bar panel. Shows the companion
//  voice status, push-to-talk shortcut, and quick settings. Designed to feel
//  like Loom's recording panel — dark, rounded, minimal, and special.
//

import AVFoundation
import PipCore
import SwiftUI

struct CompanionPanelView: View {
    @ObservedObject var companionManager: CompanionManager
    @ObservedObject private var providerSettings = ProviderSettings.shared

    @AppStorage(BuddyPalette.storageKey) private var buddyColorHex: String = BuddyPalette.defaultHex

    private var buddyColor: Color { Color(hex: BuddyPalette.resolvedHex(buddyColorHex)) }
    private var isSteadyState: Bool { companionManager.hasCompletedOnboarding && companionManager.allPermissionsGranted }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            tabBar

            Rectangle()
                .fill(DS.Colors.borderSubtle.opacity(0.6))
                .frame(height: 1)

            VStack(alignment: .leading, spacing: 16) {
                statusRow

                permissionsCopySection

                if companionManager.allPermissionsGranted && providerSettings.anthropicKeyState == .missing {
                    missingKeyCard
                }

                if !companionManager.allPermissionsGranted {
                    settingsSection
                }

                if !companionManager.hasCompletedOnboarding && companionManager.allPermissionsGranted {
                    startButton
                }

                if isSteadyState {
                    cursorSection
                    presetAndCursorRow
                }
            }
            .padding(.horizontal, PipLayout.panelInset)
            .padding(.top, 14)
            .padding(.bottom, 16)

            Rectangle()
                .fill(DS.Colors.borderSubtle.opacity(0.6))
                .frame(height: 1)

            footerSection
                .padding(.horizontal, PipLayout.panelInset)
                .padding(.vertical, 12)
        }
        .frame(width: PipLayout.panelWidth)
        .background(panelBackground)
    }

    // MARK: - Tab bar

    /// Home · Settings (spec U6). Agents arrive in v1; the Settings tab opens
    /// the Settings window until the in-panel pages land with the notch (M4).
    private var tabBar: some View {
        HStack(spacing: 20) {
            tabButton(title: "Home", systemImage: "house", isActive: true) {}

            Spacer()

            tabButton(title: "Settings", systemImage: "gearshape", isActive: false) {
                SettingsWindowController.shared.show()
            }

            CloseCircleButton(size: 20) {
                NotificationCenter.default.post(name: .clickyDismissPanel, object: nil)
            }
        }
        .padding(.horizontal, PipLayout.panelInset)
        .frame(height: 44)
    }

    private func tabButton(title: String, systemImage: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: .medium))
                    Text(title)
                        .font(PipType.bodyEmph)
                }
                .foregroundColor(isActive ? DS.Colors.textOnBlack : DS.Colors.textSecondary)

                Capsule()
                    .fill(isActive ? buddyColor : Color.clear)
                    .frame(width: 16, height: 2)
            }
            .padding(.top, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointerCursor()
    }

    // MARK: - Status

    private var statusRow: some View {
        HStack(spacing: 8) {
            StatusDot(color: statusDotColor)
            Text(statusText)
                .font(PipType.footnote)
                .foregroundColor(DS.Colors.textOnBlack)
            Spacer()
        }
        .frame(height: 20)
    }

    // MARK: - Permissions Copy

    @ViewBuilder
    private var permissionsCopySection: some View {
        if isSteadyState {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("Hold")
                    KeycapChip(glyph: "⌃", word: "control")
                    Text("+")
                    KeycapChip(glyph: "⌥", word: "option")
                    Text("to talk.")
                }
                .font(PipType.bodyEmph)
                .foregroundColor(DS.Colors.textOnBlack)

                Text("Ask out loud. Pip looks at your screen and answers.")
                    .font(PipType.footnote)
                    .foregroundColor(DS.Colors.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if companionManager.allPermissionsGranted {
            Text("You're all set. Hit Start to meet Pip.")
                .font(PipType.footnote)
                .foregroundColor(DS.Colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if companionManager.hasCompletedOnboarding {
            // Permissions were revoked after onboarding — tell user to re-grant
            VStack(alignment: .leading, spacing: 6) {
                Text("Permissions needed")
                    .font(PipType.bodyEmph)
                    .foregroundColor(DS.Colors.textOnBlack)

                Text("Some permissions were revoked. Grant all four below to keep using Pip.")
                    .font(PipType.caption)
                    .foregroundColor(DS.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("Hi, I'm Pip.")
                    .font(PipType.headline)
                    .foregroundColor(DS.Colors.textOnBlack)

                Text("An AI buddy that lives next to your cursor. Hold Control+Option, ask out loud, and I'll look at your screen and help.")
                    .font(PipType.caption)
                    .foregroundColor(DS.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Nothing runs in the background. Pip only takes a screenshot while you hold the shortcut, and sends it only to the AI provider you choose.")
                    .font(PipType.caption)
                    .foregroundColor(DS.Colors.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Start Button

    @ViewBuilder
    private var startButton: some View {
        if !companionManager.hasCompletedOnboarding && companionManager.allPermissionsGranted {
            Button(action: {
                companionManager.triggerOnboarding()
            }) {
                Text("Start")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryPillButtonStyle(height: 34))
        }
    }

    // MARK: - Permissions

    private var settingsSection: some View {
        VStack(spacing: 2) {
            SectionLabel(title: "Permissions")
                .padding(.bottom, 6)

            microphonePermissionRow

            accessibilityPermissionRow

            screenRecordingPermissionRow

            if companionManager.hasScreenRecordingPermission {
                screenContentPermissionRow
            }

        }
    }

    private var accessibilityPermissionRow: some View {
        let isGranted = companionManager.hasAccessibilityPermission
        return HStack {
            HStack(spacing: 8) {
                Image(systemName: "hand.raised")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(isGranted ? DS.Colors.textTertiary : DS.Colors.warning)
                    .frame(width: 16)

                Text("Accessibility")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(DS.Colors.textSecondary)
            }

            Spacer()

            if isGranted {
                HStack(spacing: 4) {
                    Circle()
                        .fill(DS.Colors.success)
                        .frame(width: 6, height: 6)
                    Text("Granted")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(DS.Colors.success)
                }
            } else {
                HStack(spacing: 6) {
                    Button(action: {
                        // Triggers the system accessibility prompt (AXIsProcessTrustedWithOptions)
                        // on first attempt, then opens System Settings on subsequent attempts.
                        WindowPositionManager.requestAccessibilityPermission()
                    }) {
                        Text("Grant")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(DS.Colors.textOnLight)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(DS.Colors.pillWhite)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointerCursor()

                    Button(action: {
                        // Reveals the app in Finder so the user can drag it into
                        // the Accessibility list if it doesn't appear automatically
                        // (common with unsigned dev builds).
                        WindowPositionManager.revealAppInFinder()
                        WindowPositionManager.openAccessibilitySettings()
                    }) {
                        Text("Find App")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(DS.Colors.textSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .stroke(DS.Colors.borderSubtle, lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointerCursor()
                }
            }
        }
        .padding(.vertical, 6)
    }

    private var screenRecordingPermissionRow: some View {
        let isGranted = companionManager.hasScreenRecordingPermission
        return HStack {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.dashed.badge.record")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(isGranted ? DS.Colors.textTertiary : DS.Colors.warning)
                    .frame(width: 16)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Screen Recording")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(DS.Colors.textSecondary)

                    Text(isGranted
                         ? "Only takes a screenshot when you use the hotkey"
                         : "Quit and reopen after granting")
                        .font(.system(size: 10))
                        .foregroundColor(DS.Colors.textTertiary)
                }
            }

            Spacer()

            if isGranted {
                HStack(spacing: 4) {
                    Circle()
                        .fill(DS.Colors.success)
                        .frame(width: 6, height: 6)
                    Text("Granted")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(DS.Colors.success)
                }
            } else {
                Button(action: {
                    // Triggers the native macOS screen recording prompt on first
                    // attempt (auto-adds app to the list), then opens System Settings
                    // on subsequent attempts.
                    WindowPositionManager.requestScreenRecordingPermission()
                }) {
                    Text("Grant")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(DS.Colors.textOnLight)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(DS.Colors.accent)
                        )
                }
                .buttonStyle(.plain)
                .pointerCursor()
            }
        }
        .padding(.vertical, 6)
    }

    private var screenContentPermissionRow: some View {
        let isGranted = companionManager.hasScreenContentPermission
        return HStack {
            HStack(spacing: 8) {
                Image(systemName: "eye")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(isGranted ? DS.Colors.textTertiary : DS.Colors.warning)
                    .frame(width: 16)

                Text("Screen Content")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(DS.Colors.textSecondary)
            }

            Spacer()

            if isGranted {
                HStack(spacing: 4) {
                    Circle()
                        .fill(DS.Colors.success)
                        .frame(width: 6, height: 6)
                    Text("Granted")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(DS.Colors.success)
                }
            } else {
                Button(action: {
                    companionManager.requestScreenContentPermission()
                }) {
                    Text("Grant")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(DS.Colors.textOnLight)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(DS.Colors.accent)
                        )
                }
                .buttonStyle(.plain)
                .pointerCursor()
            }
        }
        .padding(.vertical, 6)
    }

    private var microphonePermissionRow: some View {
        let isGranted = companionManager.hasMicrophonePermission
        return HStack {
            HStack(spacing: 8) {
                Image(systemName: "mic")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(isGranted ? DS.Colors.textTertiary : DS.Colors.warning)
                    .frame(width: 16)

                Text("Microphone")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(DS.Colors.textSecondary)
            }

            Spacer()

            if isGranted {
                HStack(spacing: 4) {
                    Circle()
                        .fill(DS.Colors.success)
                        .frame(width: 6, height: 6)
                    Text("Granted")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(DS.Colors.success)
                }
            } else {
                Button(action: {
                    // Triggers the native macOS microphone permission dialog on
                    // first attempt. If already denied, opens System Settings.
                    let status = AVCaptureDevice.authorizationStatus(for: .audio)
                    if status == .notDetermined {
                        AVCaptureDevice.requestAccess(for: .audio) { _ in }
                    } else {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                }) {
                    Text("Grant")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(DS.Colors.textOnLight)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(DS.Colors.accent)
                        )
                }
                .buttonStyle(.plain)
                .pointerCursor()
            }
        }
        .padding(.vertical, 6)
    }

    private func permissionRow(
        label: String,
        iconName: String,
        isGranted: Bool,
        settingsURL: String
    ) -> some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: iconName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(isGranted ? DS.Colors.textTertiary : DS.Colors.warning)
                    .frame(width: 16)

                Text(label)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(DS.Colors.textSecondary)
            }

            Spacer()

            if isGranted {
                HStack(spacing: 4) {
                    Circle()
                        .fill(DS.Colors.success)
                        .frame(width: 6, height: 6)
                    Text("Granted")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(DS.Colors.success)
                }
            } else {
                Button(action: {
                    if let url = URL(string: settingsURL) {
                        NSWorkspace.shared.open(url)
                    }
                }) {
                    Text("Grant")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(DS.Colors.textOnLight)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(DS.Colors.accent)
                        )
                }
                .buttonStyle(.plain)
                .pointerCursor()
            }
        }
        .padding(.vertical, 6)
    }



    // MARK: - Show Clicky Cursor Toggle

    private var showClickyCursorToggleRow: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "cursorarrow")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(DS.Colors.textTertiary)
                    .frame(width: 16)

                Text("Show Pip")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(DS.Colors.textSecondary)
            }

            Spacer()

            Toggle("", isOn: Binding(
                get: { companionManager.isClickyCursorEnabled },
                set: { companionManager.setClickyCursorEnabled($0) }
            ))
            .toggleStyle(.switch)
            .labelsHidden()
            .tint(DS.Colors.accent)
            .scaleEffect(0.8)
        }
        .padding(.vertical, 4)
    }

    private var speechToTextProviderRow: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "mic.badge.waveform")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(DS.Colors.textTertiary)
                    .frame(width: 16)

                Text("Speech to Text")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(DS.Colors.textSecondary)
            }

            Spacer()

            Text(companionManager.buddyDictationManager.transcriptionProviderDisplayName)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(DS.Colors.textTertiary)
        }
        .padding(.vertical, 4)
    }

    // MARK: - Missing Key Card

    /// Shown until an Anthropic key is saved (M1.4, spec U7). Moves into the notch panel in M4.3.
    private var missingKeyCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "key.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(DS.Colors.warning)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 6) {
                Text("Add your Anthropic key to start")
                    .font(PipType.headline)
                    .foregroundColor(DS.Colors.textOnBlack)

                Text("Pip uses your own key. You pay Anthropic directly, about 1¢ per question.")
                    .font(PipType.caption)
                    .foregroundColor(DS.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button("Add key") {
                        SettingsWindowController.shared.show(openPasteKeySheet: true)
                    }
                    .buttonStyle(PrimaryPillButtonStyle())

                    // Works from M2.3, when local models arrive.
                    Button("Use local models") {}
                        .buttonStyle(SecondaryPillButtonStyle())
                        .disabled(true)
                        .help("Coming in 0.0.3")
                }
                .padding(.top, 6)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: PipRadius.card, style: .continuous)
                .fill(DS.Colors.surface1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PipRadius.card, style: .continuous)
                .stroke(DS.Colors.warning.opacity(0.4), lineWidth: 1)
        )
    }

    // MARK: - Cursor colour

    /// Six swatch tiles + Custom (decision D4). The choice is stored as hex in
    /// UserDefaults and read by the overlay triangle and the pointer bubble.
    private var cursorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title: "Cursor")

            HStack(spacing: 8) {
                ForEach(BuddyPalette.swatches) { swatch in
                    cursorTile(color: Color(hex: swatch.hex), isSelected: BuddyPalette.resolvedHex(buddyColorHex) == swatch.hex) {
                        buddyColorHex = swatch.hex
                    }
                    .help(swatch.name)
                }

                customColorTile
            }
        }
    }

    private func cursorTile(color: Color, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Triangle()
                .fill(color)
                .frame(width: 16, height: 16)
                .rotationEffect(.degrees(-35))
                .shadow(color: color.opacity(0.7), radius: 6)
                .frame(width: 48, height: 40)
                .background(
                    RoundedRectangle(cornerRadius: PipRadius.panel, style: .continuous)
                        .fill(isSelected ? color.opacity(0.12) : DS.Colors.surface1)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: PipRadius.panel, style: .continuous)
                        .stroke(isSelected ? color : DS.Colors.borderSubtle, lineWidth: isSelected ? 2 : 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: PipRadius.panel))
        }
        .buttonStyle(.plain)
        .pointerCursor()
    }

    private var isCustomColorSelected: Bool {
        !BuddyPalette.swatches.contains { $0.hex == BuddyPalette.resolvedHex(buddyColorHex) }
    }

    private var customColorTile: some View {
        ColorPicker(
            selection: Binding(
                get: { buddyColor },
                set: { newColor in
                    if let hex = newColor.pipClampedForGlow.pipHexString { buddyColorHex = hex }
                }
            ),
            supportsOpacity: false
        ) {
            Text("Custom")
        }
        .labelsHidden()
        .frame(width: 48, height: 40)
        .background(
            RoundedRectangle(cornerRadius: PipRadius.panel, style: .continuous)
                .fill(DS.Colors.surface1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PipRadius.panel, style: .continuous)
                .stroke(isCustomColorSelected ? buddyColor : DS.Colors.borderSubtle, lineWidth: isCustomColorSelected ? 2 : 1)
        )
        .help("Custom colour")
    }

    // MARK: - Preset chip + cursor pill

    private var presetAndCursorRow: some View {
        HStack {
            Button(action: {
                SettingsWindowController.shared.show()
            }) {
                HStack(spacing: 6) {
                    Text("One key · Anthropic · \(providerSettings.selectedModelDisplayName)")
                        .font(PipType.footnote)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                }
                .foregroundColor(DS.Colors.textOnBlack)
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(Capsule(style: .continuous).fill(DS.Colors.surface2))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .pointerCursor()
            .help("Provider and model (Settings › Providers & Keys)")

            Spacer()

            Button(companionManager.isClickyCursorEnabled ? "Hide cursor" : "Show cursor") {
                companionManager.setClickyCursorEnabled(!companionManager.isClickyCursorEnabled)
            }
            .buttonStyle(SecondaryPillButtonStyle())
        }
    }

    // MARK: - Footer

    private var footerSection: some View {
        HStack {
            Text("v\(AppVersion.displayString)")
                .font(PipType.caption)
                .monospacedDigit()
                .foregroundColor(DS.Colors.textTertiary)

            Spacer()

            Button(action: {
                NSApp.terminate(nil)
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "power")
                        .font(.system(size: 11, weight: .medium))
                    Text("Quit Pip")
                        .font(PipType.footnote)
                }
                .foregroundColor(DS.Colors.textSecondary)
            }
            .buttonStyle(.plain)
            .pointerCursor()
        }
    }

    // MARK: - Visual Helpers

    private var panelBackground: some View {
        UnevenRoundedRectangle(
            topLeadingRadius: PipRadius.panel,
            bottomLeadingRadius: PipRadius.sheet,
            bottomTrailingRadius: PipRadius.sheet,
            topTrailingRadius: PipRadius.panel,
            style: .continuous
        )
        .fill(DS.Colors.notch)
        .shadow(color: Color.black.opacity(0.5), radius: 20, x: 0, y: 10)
    }

    private var statusDotColor: Color {
        if !companionManager.isOverlayVisible {
            return DS.Colors.textTertiary
        }
        if !companionManager.allPermissionsGranted || providerSettings.anthropicKeyState == .missing {
            return DS.Colors.warning
        }
        switch companionManager.voiceState {
        case .idle:
            return DS.Colors.success
        case .listening:
            return DS.Colors.islandListening
        case .processing:
            return DS.Colors.islandThinking
        case .responding:
            return DS.Colors.islandSpeaking
        }
    }

    private var statusText: String {
        if !companionManager.hasCompletedOnboarding || !companionManager.allPermissionsGranted {
            return "Needs setup"
        }
        if providerSettings.anthropicKeyState == .missing {
            return "Needs a key"
        }
        if !companionManager.isOverlayVisible {
            return "Cursor hidden"
        }
        switch companionManager.voiceState {
        case .idle:
            return "Ready"
        case .listening:
            return "Listening"
        case .processing:
            return "Thinking"
        case .responding:
            return "Speaking"
        }
    }

}

