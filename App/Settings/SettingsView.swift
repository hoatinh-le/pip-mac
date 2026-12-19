//
//  SettingsView.swift
//  Pip
//
//  The Settings panel, copied from the reference app's 800 x 648 pt settings
//  panel: black top bar, a 199.5 pt sidebar of pastel-tiled rows, and pages
//  made of a tiled header plus #282828 cards. Building blocks and measured
//  values live in App/UI/HCSettingsKit.swift.
//

import AppKit
import Combine
import PipCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var navigation: SettingsNavigation
    @ObservedObject var providerSettings: ProviderSettings
    @ObservedObject var voiceSettings: VoiceSettings
    let companionManager: CompanionManager?

    private var selectedPane: SettingsPane { navigation.selectedPane ?? .providers }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            HStack(spacing: 0) {
                sidebar
                Rectangle().fill(HC.Settings.divider).frame(width: 1)
                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(
                        ZStack {
                            HC.Settings.paneFill
                            DotGrid(color: HC.Settings.paneDot, pitch: 16, dotSize: 2, origin: CGPoint(x: 8, y: 8.5))
                        }
                    )
            }
        }
        .background(HC.Settings.paneFill)
        .toggleStyle(HCToggleStyle())
        .preferredColorScheme(.dark)
        .tint(HC.Colors.primaryTop)
        .frame(width: HC.Metrics.settingsSize.width, height: HC.Metrics.settingsSize.height)
    }

    // MARK: Top bar (the traffic lights sit where the reference has its icon capsule)

    private var topBar: some View {
        HStack(spacing: 6.5) {
            // Live capture: the reference repeats its Home top-left controls
            // here (a filled capsule button, then a bare grey glyph).
            if let companionManager {
                SettingsTopBarLeading(companionManager: companionManager)
            }
            Spacer()
            Button(providerSettings.anthropicKeyState == .missing && !LocalProviderSettings.shared.useLocalProvider
                   ? "Add key" : CompanionPanelView.shortModelName(providerSettings.selectedModelDisplayName)) {
                navigation.selectedPane = .providers
            }
            .buttonStyle(HCPrimaryCapsuleStyle())
            .help("Provider and model")
            HCIconCapsule(items: [.init(systemImage: "xmark", help: "Close Settings") {
                NSApp.keyWindow?.performClose(nil)
            }], itemWidth: 36.5)
        }
        .padding(.horizontal, 21)
        .padding(.top, 6)
        .frame(height: HC.Settings.topBarHeight, alignment: .top)
        .background(Color.black)
    }

    // MARK: Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(SettingsPane.groups.enumerated()), id: \.offset) { _, group in
                if let header = group.0 {
                    HCSidebarHeader(title: header)
                        .padding(.top, 16.5)
                        .padding(.bottom, 6)
                }
                VStack(alignment: .leading, spacing: 3.5) {
                    ForEach(group.1) { pane in
                        HCSidebarRow(title: pane.sidebarTitle, tile: pane.tile(), isSelected: pane == selectedPane) {
                            navigation.selectedPane = pane
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            Text("Pip \(AppVersion.displayString)")
                .font(.system(size: 10))
                .foregroundColor(HC.Settings.versionText)
                .padding(.leading, 10)
                .padding(.bottom, 16)
        }
        .padding(.leading, 20)
        .padding(.top, 7.5)
        .frame(width: HC.Settings.sidebarWidth, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(HC.Settings.sidebarFill)
    }

    // MARK: Pages

    @ViewBuilder private var detail: some View {
        switch selectedPane {
        case .providers:
            ProvidersView(
                providerSettings: providerSettings,
                isPasteKeySheetPresented: $navigation.isPasteKeySheetPresented
            )
        case .general:
            GeneralSettingsView(companionManager: companionManager)
        case .voice:
            VoiceSettingsView(voiceSettings: voiceSettings)
        case .debug:
            DebugView(companionManager: companionManager)
        case .about:
            AboutView()
        }
    }
}

// MARK: - Page anatomy

/// Tiled page header + sections, scrolling.
struct SettingsPage<Content: View>: View {
    let pane: SettingsPane?
    let title: String
    @ViewBuilder let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.pane = SettingsPane.allCases.first { $0.title == title }
        self.title = title
        self.content = content()
    }

    init(pane: SettingsPane, @ViewBuilder content: () -> Content) {
        self.pane = pane
        self.title = pane.title
        self.content = content()
    }

    /// Snapshot tests set this: ImageRenderer does not draw ScrollView content.
    static var rendersWithoutScrolling: Bool { ProcessInfo.processInfo.environment["PIP_SNAPSHOT_DIR"] != nil }

    var body: some View {
        if Self.rendersWithoutScrolling {
            pageContent
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxHeight: .infinity, alignment: .top)
                .clipped()
        } else {
            ScrollView { pageContent }
                .scrollContentBackground(.hidden)
        }
    }

    private var pageContent: some View {
        VStack(alignment: .leading, spacing: 22) {
            HCPageHeader(
                title: title,
                subtitle: pane?.subtitle,
                tile: pane?.tile(size: 32) ?? HCIconTile(systemImage: "gearshape.fill", fill: Color(hex: "#E7E7FF"), glyph: Color(hex: "#5D2CE8"), size: 32)
            )
            .padding(.leading, 3)
            content
        }
        .padding(.leading, HC.Settings.pageLeading)
        .padding(.trailing, HC.Settings.pageTrailing)
        .padding(.top, 16)
        .padding(.bottom, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A grey heading above a #282828 card of rows.
struct SettingsSection<Content: View>: View {
    let label: String?
    /// When true the card hugs its content (the reference's speed control).
    var hugsContent = false
    @ViewBuilder let content: Content

    init(_ label: String? = nil, hugsContent: Bool = false, @ViewBuilder content: () -> Content) {
        self.label = label
        self.hugsContent = hugsContent
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let label {
                Text(label)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(HC.Settings.heading)
                    .padding(.leading, 2.5)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(.horizontal, 13)
            .padding(.vertical, hugsContent ? 12 : 2)
            .frame(maxWidth: hugsContent ? nil : .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: HC.Settings.cardRadius, style: .continuous)
                    .fill(HC.Settings.cardFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: HC.Settings.cardRadius, style: .continuous)
                    .stroke(HC.Settings.cardStroke, lineWidth: 1)
            )
        }
    }
}

/// One row inside a SettingsSection: title (+ caption) on the left, controls on the right.
struct SettingsRow<Trailing: View>: View {
    let title: String
    var caption: String? = nil
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(HC.Settings.rowTitle)
                if let caption {
                    Text(caption)
                        .font(.system(size: 11.5))
                        .foregroundColor(HC.Settings.rowCaption)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            trailing
        }
        .padding(.vertical, 9.5)
        .frame(minHeight: 58.5)
    }
}

struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(HC.Settings.rowDivider)
            .frame(height: 1)
    }
}

struct SettingsFootnote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundColor(HC.Settings.rowCaption.opacity(0.85))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 2.5)
    }
}

// MARK: - General

struct GeneralSettingsView: View {
    let companionManager: CompanionManager?
    @State private var cursorShown = true
    @AppStorage(StatusItemController.showDefaultsKey) private var showMenuBarItem = true

    var body: some View {
        SettingsPage(pane: .general) {
            SettingsSection("Behavior") {
                SettingsRow(title: "Show Pip's cursor", caption: "Turn off to keep Pip in the menu bar only.") {
                    Toggle("Show Pip's cursor", isOn: Binding(
                        get: { companionManager?.isClickyCursorEnabled ?? cursorShown },
                        set: { newValue in
                            cursorShown = newValue
                            companionManager?.setClickyCursorEnabled(newValue)
                        }
                    ))
                    .labelsHidden()
                }
                SettingsDivider()
                SettingsRow(title: "Show in menu bar", caption: "Pip lives in the notch. The menu-bar icon is a backup for Settings and Quit.") {
                    Toggle("Show in menu bar", isOn: $showMenuBarItem).labelsHidden()
                }
                SettingsDivider()
                SettingsRow(title: "Talk to Pip", caption: "Hold both keys, ask out loud, then let go.") {
                    HStack(spacing: 4) {
                        KeycapChip(glyph: "⌃", word: "control")
                        KeycapChip(glyph: "⌥", word: "option")
                    }
                }
            }

            SettingsSection("Pointing") {
                PointingSettingsView(settings: PointingSettings.shared)
            }

            SettingsSection("Updates") {
                SettingsRow(title: "App updates", caption: "You're on version \(AppVersion.displayString).") {
                    EmptyView()
                }
                SettingsDivider()
                // Live capture: the reference lists "What's new" as its own row.
                SettingsRow(title: "What's new", caption: "Release notes for every Pip version.") {
                    Button("Open") {
                        NSWorkspace.shared.open(URL(string: "https://github.com/hoatinh-le/pip-mac/releases")!)
                    }
                    .buttonStyle(HCLightCapsuleStyle())
                }
                SettingsDivider()
                SettingsRow(title: "Quit Pip", caption: "Pip stops listening and leaves the menu bar.") {
                    Button("Quit") { NSApp.terminate(nil) }
                        .buttonStyle(HCLightCapsuleStyle())
                }
            }
        }
    }
}

// MARK: - Providers & Keys

struct ProvidersView: View {
    @ObservedObject var providerSettings: ProviderSettings
    @Binding var isPasteKeySheetPresented: Bool

    var body: some View {
        SettingsPage(pane: .providers) {
            SettingsSection("Setup") {
                PresetSettingsView(store: PresetStore.shared, localProviderSettings: LocalProviderSettings.shared)
                    .padding(.vertical, 8)
            }

            SettingsSection("Cloud") {
                AnthropicKeyRow(
                    providerSettings: providerSettings,
                    isPasteKeySheetPresented: $isPasteKeySheetPresented
                )

                if providerSettings.anthropicKeyState != .missing {
                    SettingsDivider()
                    SettingsRow(
                        title: "Model",
                        caption: providerSettings.availableModels.isEmpty ? "Press Test to load the models your key can use." : nil
                    ) {
                        Picker("Model", selection: $providerSettings.selectedModelID) {
                            if providerSettings.availableModels.isEmpty {
                                Text(providerSettings.selectedModelID).tag(providerSettings.selectedModelID)
                            }
                            ForEach(providerSettings.availableModels) { model in
                                Text(model.displayName).tag(model.id)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .fixedSize()
                        .disabled(providerSettings.availableModels.isEmpty)
                    }
                }
            }

            SettingsSection("On this Mac") {
                LocalProviderSettingsView(settings: LocalProviderSettings.shared)
                    .padding(.vertical, 8)
            }

            SettingsFootnote(text: "Keys are stored in your Mac's Keychain and only sent to the provider they belong to. Pip has no server of its own and sends no telemetry.")
        }
        .sheet(isPresented: $isPasteKeySheetPresented) {
            PasteKeySheet(providerSettings: providerSettings)
        }
        .task {
            if providerSettings.anthropicKeyState == .untested {
                await providerSettings.testAnthropicKey()
            }
        }
    }
}

struct AnthropicKeyRow: View {
    @ObservedObject var providerSettings: ProviderSettings
    @Binding var isPasteKeySheetPresented: Bool

    private var keyState: KeyState { providerSettings.anthropicKeyState }

    private var statusDotColor: Color {
        switch keyState {
        case .missing, .untested: return DS.Colors.textTertiary
        case .testing: return DS.Colors.warning
        case .works: return DS.Colors.success
        case .rejected: return DS.Colors.destructive
        case .couldNotTest: return DS.Colors.warning
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            StatusDot(color: statusDotColor, size: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text("Anthropic")
                    .font(PipType.bodyEmph)
                    .foregroundColor(DS.Colors.textOnBlack)
                HStack(spacing: 6) {
                    Text(keyState.statusText)
                    if let maskedKey = providerSettings.maskedAnthropicKey {
                        Text("·")
                        Text(maskedKey).font(.system(size: 11, design: .monospaced))
                    }
                }
                .font(PipType.caption)
                .foregroundColor(DS.Colors.textSecondary)
            }
            Spacer(minLength: 12)
            Button(keyState == .missing ? "Paste key" : "Replace") { isPasteKeySheetPresented = true }
                .buttonStyle(PrimaryPillButtonStyle())
            Button("Test") { Task { await providerSettings.testAnthropicKey() } }
                .buttonStyle(SecondaryPillButtonStyle())
                .disabled(keyState == .missing || keyState == .testing)
            Button("Remove") { providerSettings.removeAnthropicKey() }
                .buttonStyle(SecondaryPillButtonStyle())
                .disabled(keyState == .missing)
        }
        .frame(minHeight: 52)
    }
}

struct PasteKeySheet: View {
    @ObservedObject var providerSettings: ProviderSettings
    @Environment(\.dismiss) private var dismiss
    @State private var keyInput = ""
    @State private var saveFailed = false

    private var keyLooksValid: Bool { KeyMask.looksLikeAnthropicKey(keyInput) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "key.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(DS.Colors.warning)
                Text("Add your Anthropic key")
                    .font(PipType.cardTitle)
                    .foregroundColor(DS.Colors.textOnBlack)
            }
            Text("Paste your Anthropic API key. It's stored in your Mac's Keychain and only sent to api.anthropic.com.")
                .font(PipType.body)
                .foregroundColor(DS.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Link("Get a key ↗", destination: URL(string: "https://console.anthropic.com/settings/keys")!)
                .font(PipType.footnote)

            HStack(spacing: 8) {
                SecureField("sk-ant-…", text: $keyInput)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundColor(DS.Colors.textOnBlack)
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: PipRadius.small, style: .continuous)
                            .fill(DS.Colors.surface2)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: PipRadius.small, style: .continuous)
                            .stroke(DS.Colors.borderStrong, lineWidth: 1)
                    )
                Button("Paste") {
                    keyInput = NSPasteboard.general.string(forType: .string) ?? ""
                }
                .buttonStyle(SecondaryPillButtonStyle(height: 30))
            }

            if !keyInput.isEmpty && !keyLooksValid {
                Text("That doesn't look like an Anthropic key. They start with sk-ant-.")
                    .font(PipType.caption)
                    .foregroundColor(DS.Colors.destructiveText)
            }
            if saveFailed {
                Text("Couldn't save the key to the Keychain.")
                    .font(PipType.caption)
                    .foregroundColor(DS.Colors.destructiveText)
            }

            HStack(spacing: 8) {
                Spacer()
                Button("Cancel") {
                    keyInput = ""
                    dismiss()
                }
                .buttonStyle(SecondaryPillButtonStyle())
                .keyboardShortcut(.cancelAction)
                Button("Save") {
                    do {
                        try providerSettings.saveAnthropicKey(keyInput)
                        keyInput = ""
                        dismiss()
                    } catch {
                        saveFailed = true
                    }
                }
                .buttonStyle(PrimaryPillButtonStyle())
                .keyboardShortcut(.defaultAction)
                .disabled(!keyLooksValid)
            }
        }
        .padding(24)
        .frame(width: 460)
        .background(DS.Colors.card)
        .preferredColorScheme(.dark)
    }
}

// MARK: - Voice

struct VoiceSettingsView: View {
    @ObservedObject var voiceSettings: VoiceSettings
    @ObservedObject private var kokoroInstaller = KokoroModelInstaller.shared
    @State private var installedVoices: [InstalledVoiceInfo] = SystemSpeechEngine.installedEnglishVoices()

    static let previewText = "hi! this is how i sound. ask me anything on your screen."

    private func voiceIdentifierBinding(for engine: SpeechEngineKind) -> Binding<String?> {
        Binding(
            get: { voiceSettings.voiceIdentifier(for: engine) },
            set: { voiceSettings.setVoiceIdentifier($0, for: engine) }
        )
    }

    private var kokoroVoiceBinding: Binding<String> {
        Binding(
            get: { KokoroVoiceCatalog.resolvedVoice(voiceSettings.voiceIdentifier(for: .kokoro)) },
            set: { voiceSettings.setVoiceIdentifier($0, for: .kokoro) }
        )
    }

    var body: some View {
        SettingsPage(pane: .voice) {
            SettingsSection("Engine") {
                HStack(spacing: 12) {
                    ForEach(SpeechEngineKind.allCases) { engine in
                        EngineCard(
                            engine: engine,
                            isSelected: voiceSettings.selectedEngine == engine,
                            kokoroInstaller: kokoroInstaller
                        ) {
                            voiceSettings.chooseEngine(engine)
                        }
                    }
                }
                .padding(.vertical, 12)
            }

            SettingsSection("Pip's voice") {
                SettingsRow(title: "Voice", caption: "Press play to hear a sample.") {
                    HStack(spacing: 10) {
                        voicePicker
                        PreviewButton()
                    }
                }

                if voiceSettings.selectedEngine == .system {
                    SettingsDivider()
                    SettingsRow(title: "Get better voices", caption: "System Settings › Accessibility › Spoken Content › System Voice › Manage Voices…") {
                        Button("Open") { openSpokenContentSettings() }
                            .buttonStyle(HCLightCapsuleStyle())
                    }
                }
            }

            SettingsSection("Speech speed", hugsContent: true) {
                SpeedPills(speed: $voiceSettings.speechRate)
            }

            SettingsSection("Speech recognition") {
                SpeechRecognitionSettingsView(settings: SpeechRecognitionSettings.shared)
                    .padding(.vertical, 8)
            }
        }
    }

    @ViewBuilder
    private var voicePicker: some View {
        switch voiceSettings.selectedEngine {
        case .kokoro:
            Picker("Voice", selection: kokoroVoiceBinding) {
                ForEach(KokoroVoiceCatalog.englishVoices, id: \.self) { voiceID in
                    Text(KokoroVoiceCatalog.displayName(for: voiceID)).tag(voiceID)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
        case .system, .elevenLabs:
            Picker("Voice", selection: voiceIdentifierBinding(for: .system)) {
                Text("Automatic (best available)").tag(String?.none)
                ForEach(installedVoices, id: \.identifier) { voice in
                    Text(VoiceRanking.displayName(for: voice)).tag(String?.some(voice.identifier))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
        }
    }

    private func openSpokenContentSettings() {
        let spokenContentSettingsURL = URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?Spoken_Content")!
        let accessibilitySettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.universalaccess")!
        if !NSWorkspace.shared.open(spokenContentSettingsURL) {
            NSWorkspace.shared.open(accessibilitySettingsURL)
        }
    }
}

/// ▶ in a 28 pt circle; ■ while Pip is talking (spec U11).
private struct PreviewButton: View {
    @State private var isPlaying = false
    private let playbackTimer = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    var body: some View {
        Button {
            if isPlaying {
                SpeechOutput.shared.stopPlayback()
                isPlaying = false
            } else {
                SpeechOutput.shared.speakText(VoiceSettingsView.previewText)
                isPlaying = true
            }
        } label: {
            Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(DS.Colors.textOnBlack)
                .frame(width: 28, height: 28)
                .background(Circle().fill(DS.Colors.surface3))
                .overlay(Circle().stroke(isPlaying ? DS.Colors.buddy : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .help("Preview")
        .accessibilityLabel(isPlaying ? "Stop preview" : "Preview voice")
        .onReceive(playbackTimer) { _ in
            if isPlaying && !SpeechOutput.shared.isPlaying { isPlaying = false }
        }
    }
}

/// One of the three engine cards (Kokoro / System / ElevenLabs), spec U11.
private struct EngineCard: View {
    let engine: SpeechEngineKind
    let isSelected: Bool
    @ObservedObject var kokoroInstaller: KokoroModelInstaller
    let select: () -> Void

    private var availability: SpeechEngineAvailability {
        engine.availability(kokoroInstalled: kokoroInstaller.isInstalled)
    }

    private var title: String {
        switch engine {
        case .kokoro: return "Kokoro"
        case .system: return "System"
        case .elevenLabs: return "ElevenLabs"
        }
    }

    private var subtitle: String {
        switch engine {
        case .kokoro: return "On this Mac"
        case .system: return "macOS voices"
        case .elevenLabs: return "Cloud · your key"
        }
    }

    private var detail: String {
        switch engine {
        case .kokoro: return "Free · natural"
        case .system: return "Free · instant"
        case .elevenLabs: return "~0.2¢ per answer"
        }
    }

    private var symbol: String {
        switch engine {
        case .kokoro: return "sparkles"
        case .system: return "desktopcomputer"
        case .elevenLabs: return "cloud"
        }
    }

    /// Reference voice-card look: centred glyph, name, trait; lavender ring + check when chosen.
    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundColor(Color(hex: "#A2A3AE"))
                .frame(height: 24)
                .padding(.top, 14)
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(Color(hex: "#F1F1F1"))
                .padding(.top, 10)
            Text("\(subtitle) · \(detail)")
                .font(.system(size: 10.5))
                .foregroundColor(Color(hex: "#8A8A8A"))
                .multilineTextAlignment(.center)
                .padding(.top, 3)
            Spacer(minLength: 8)
            status
                .padding(.bottom, 10)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: 128)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color(hex: "#202020"))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(isSelected ? Color(hex: "#91A7FF") : Color(hex: "#383838"), lineWidth: isSelected ? 1.5 : 1)
        )
        .overlay(alignment: .topTrailing) {
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundColor(Color(hex: "#315DD6"))
                    .frame(width: 17.5, height: 17.5)
                    .background(Circle().fill(Color(hex: "#D9DFFF")))
                    .overlay(Circle().stroke(Color(hex: "#91A7FF"), lineWidth: 0.5))
                    .padding(6.5)
            }
        }
        .opacity(engine.isComingSoon ? 0.6 : 1)
        .contentShape(RoundedRectangle(cornerRadius: PipRadius.panel))
        .onTapGesture {
            if availability.canSpeak { select() }
        }
        .help(engine.isComingSoon ? "Coming later" : "")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder
    private var status: some View {
        switch engine {
        case .system:
            if isSelected { selectedLabel } else { Text("Ready").font(PipType.caption).foregroundColor(Color(hex: "#8A8A8A")) }
        case .elevenLabs:
            Text("Coming soon")
                .font(PipType.caption)
                .foregroundColor(DS.Colors.textTertiary)
        case .kokoro:
            kokoroStatus
        }
    }

    private var selectedLabel: some View {
        Label("In use", systemImage: "checkmark")
            .font(PipType.caption)
            .foregroundColor(DS.Colors.success)
    }

    @ViewBuilder
    private var kokoroStatus: some View {
        switch kokoroInstaller.state {
        case .notInstalled:
            HStack(spacing: 6) {
                Button("Download") {
                    kokoroInstaller.install()
                }
                .buttonStyle(PrimaryPillButtonStyle(height: 24))
                Text(KokoroModelInstaller.approximateDownloadSizeText)
                    .font(PipType.caption)
                    .foregroundColor(DS.Colors.textTertiary)
                    .fixedSize()
            }
        case .downloading(let progress):
            HStack(spacing: 6) {
                ProgressBar(fraction: progress.fraction)
                Text(progress.percentText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(DS.Colors.textSecondary)
                Button {
                    kokoroInstaller.cancelInstall()
                } label: {
                    Image(systemName: "xmark").font(.system(size: 9, weight: .bold))
                }
                .buttonStyle(.plain)
                .foregroundColor(DS.Colors.textSecondary)
                .help("Cancel download")
            }
        case .loading:
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text("Getting ready…")
                    .font(PipType.caption)
                    .foregroundColor(DS.Colors.textSecondary)
            }
        case .ready:
            HStack(spacing: 8) {
                Label(isSelected ? "In use" : "Downloaded", systemImage: "checkmark")
                    .font(PipType.caption)
                    .foregroundColor(DS.Colors.success)
                Spacer(minLength: 0)
                Button("Remove") { kokoroInstaller.remove() }
                    .buttonStyle(.plain)
                    .font(PipType.caption)
                    .foregroundColor(DS.Colors.textTertiary)
                    .help("Delete the Kokoro model from this Mac (~145 MB)")
            }
        case .failed(let message):
            VStack(alignment: .leading, spacing: 4) {
                Text(message)
                    .font(PipType.caption)
                    .foregroundColor(DS.Colors.warningText)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Try again") { kokoroInstaller.install() }
                    .buttonStyle(PrimaryPillButtonStyle(height: 24))
            }
        }
    }
}

/// 4 pt progress bar: buddy colour on surface3 (spec U11 / U28).
private struct ProgressBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2).fill(DS.Colors.surface3)
                RoundedRectangle(cornerRadius: 2)
                    .fill(DS.Colors.buddy)
                    .frame(width: geometry.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 4)
    }
}

// MARK: - Debug

/// Debug › Simulate error: shows and speaks each error line without
/// touching the real key or the network (M1.5).
struct DebugView: View {
    let companionManager: CompanionManager?

    private let simulatedErrors: [(title: String, error: PipError)] = [
        ("Key rejected (401)", .keyRejected),
        ("Anthropic busy (429 / 529)", .providerBusy),
        ("No internet", .offline),
        ("Too slow (20 s timeout)", .timedOut),
        ("No key yet", .missingKey),
    ]

    var body: some View {
        SettingsPage(pane: .debug) {
            SettingsSection("Simulate error") {
                ForEach(Array(simulatedErrors.enumerated()), id: \.offset) { index, simulatedError in
                    if index > 0 { SettingsDivider() }
                    SettingsRow(title: simulatedError.title, caption: simulatedError.error.userFacingLine) {
                        Button("Simulate") {
                            companionManager?.presentError(simulatedError.error)
                        }
                        .buttonStyle(SecondaryPillButtonStyle())
                    }
                }
            }
            SettingsFootnote(text: "Each button shows the bubble next to your cursor and speaks the line, without touching your key.")
        }
    }
}

// MARK: - About

struct AboutView: View {
    var body: some View {
        SettingsPage(pane: .about) {
            SettingsSection {
                SettingsRow(title: "Version") {
                    Text(AppVersion.displayString)
                        .font(PipType.body)
                        .monospacedDigit()
                        .foregroundColor(DS.Colors.textSecondary)
                }
                SettingsDivider()
                SettingsRow(title: "Source code") {
                    Link("github.com/hoatinh-le/pip-mac ↗", destination: URL(string: "https://github.com/hoatinh-le/pip-mac")!)
                        .font(PipType.footnote)
                }
            }
            SettingsSection("Credits") {
                Text("Based on farzaa/clicky (MIT) by Farza Majeed. The voice uses Kokoro-82M and FluidAudio (Apache-2.0). Not affiliated with HeyClicky / Humansongs Inc.")
                    .font(PipType.caption)
                    .foregroundColor(DS.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 10)
            }
        }
    }
}

/// Settings top-bar leading controls. They mirror the Home panel's top-left,
/// and observe the manager so the cursor glyph follows the toggle.
private struct SettingsTopBarLeading: View {
    @ObservedObject var companionManager: CompanionManager

    var body: some View {
        HStack(spacing: 7) {
            HCRoundIconButton(
                systemImage: companionManager.isClickyCursorEnabled ? "cursorarrow.rays" : "cursorarrow",
                help: companionManager.isClickyCursorEnabled ? "Hide Pip's cursor" : "Show Pip's cursor"
            ) {
                companionManager.setClickyCursorEnabled(!companionManager.isClickyCursorEnabled)
            }
            HCBareIconButton(systemImage: "power", help: "Quit Pip") { NSApp.terminate(nil) }
        }
    }
}
