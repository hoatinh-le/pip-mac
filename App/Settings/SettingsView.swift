//
//  SettingsView.swift
//  Pip
//
//  The ⌘, Settings window in the dark HeyClicky look (docs/ui-spec.md §2.6,
//  quick-win step 3): #101211 background, sidebar, a page title, and
//  grouped sections drawn as `surface1` cards. The same pages move into the
//  notch panel's Settings tab in M4.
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

    var body: some View {
        NavigationSplitView {
            List(SettingsPane.allCases, selection: $navigation.selectedPane) { pane in
                Label(pane.title, systemImage: pane.systemImageName)
                    .font(PipType.body)
                    .tag(pane)
            }
            .scrollContentBackground(.hidden)
            .background(DS.Colors.background)
            .navigationSplitViewColumnWidth(190)
        } detail: {
            Group {
                switch navigation.selectedPane ?? .providers {
                case .providers:
                    ProvidersView(
                        providerSettings: providerSettings,
                        isPasteKeySheetPresented: $navigation.isPasteKeySheetPresented
                    )
                case .voice:
                    VoiceSettingsView(voiceSettings: voiceSettings)
                case .debug:
                    DebugView(companionManager: companionManager)
                case .about:
                    AboutView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(DS.Colors.background)
        }
        .preferredColorScheme(.dark)
        .tint(DS.Colors.buddy)
        .frame(minWidth: 700, minHeight: 480)
    }
}

// MARK: - Page anatomy

/// Page title + scrolling sections, 24 pt insets.
struct SettingsPage<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    /// Snapshot tests set this: ImageRenderer does not draw ScrollView content.
    static var rendersWithoutScrolling: Bool { ProcessInfo.processInfo.environment["PIP_SNAPSHOT_DIR"] != nil }

    var body: some View {
        if Self.rendersWithoutScrolling {
            pageContent
        } else {
            ScrollView { pageContent }
                .scrollContentBackground(.hidden)
        }
    }

    private var pageContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(title)
                .font(PipType.pageTitle)
                .foregroundColor(DS.Colors.textOnBlack)
            content
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A micro section label above a `surface1` card of rows.
struct SettingsSection<Content: View>: View {
    let label: String?
    @ViewBuilder let content: Content

    init(_ label: String? = nil, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let label {
                SectionLabel(title: label)
            }
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: PipRadius.panel, style: .continuous)
                    .fill(DS.Colors.surface1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PipRadius.panel, style: .continuous)
                    .stroke(DS.Colors.borderSubtle.opacity(0.6), lineWidth: 1)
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
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(PipType.bodyEmph)
                    .foregroundColor(DS.Colors.textOnBlack)
                if let caption {
                    Text(caption)
                        .font(PipType.caption)
                        .foregroundColor(DS.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            trailing
        }
        .frame(minHeight: 44)
    }
}

struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(DS.Colors.borderSubtle.opacity(0.6))
            .frame(height: 1)
    }
}

struct SettingsFootnote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(PipType.caption)
            .foregroundColor(DS.Colors.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Providers & Keys

struct ProvidersView: View {
    @ObservedObject var providerSettings: ProviderSettings
    @Binding var isPasteKeySheetPresented: Bool

    var body: some View {
        SettingsPage(title: "Providers & Keys") {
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
        SettingsPage(title: "Voice") {
            SettingsSection("Pip's voice") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Engine")
                        .font(PipType.bodyEmph)
                        .foregroundColor(DS.Colors.textOnBlack)
                    HStack(spacing: 8) {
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
                }
                .padding(.vertical, 10)

                SettingsDivider()

                SettingsRow(title: "Voice") {
                    HStack(spacing: 10) {
                        voicePicker
                        PreviewButton()
                    }
                }

                if voiceSettings.selectedEngine == .system {
                    SettingsFootnote(text: "Get better voices: System Settings › Accessibility › Spoken Content › System Voice › Manage Voices…")
                    Button("Open Spoken Content Settings…") { openSpokenContentSettings() }
                        .buttonStyle(.link)
                        .font(PipType.caption)
                        .padding(.bottom, 8)
                }

                SettingsDivider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Speed")
                        .font(PipType.bodyEmph)
                        .foregroundColor(DS.Colors.textOnBlack)
                    SpeedPills(speed: $voiceSettings.speechRate)
                    Text("How fast Pip talks. Kicks in on the next reply.")
                        .font(PipType.caption)
                        .foregroundColor(DS.Colors.textSecondary)
                }
                .padding(.vertical, 10)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(PipType.bodyEmph)
                .foregroundColor(DS.Colors.textOnBlack)
            Text(subtitle)
                .font(PipType.caption)
                .foregroundColor(DS.Colors.textSecondary)
            Text(detail)
                .font(PipType.caption)
                .foregroundColor(DS.Colors.textTertiary)
            Spacer(minLength: 6)
            status
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: PipRadius.panel, style: .continuous)
                .fill(DS.Colors.surface2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PipRadius.panel, style: .continuous)
                .stroke(isSelected ? DS.Colors.buddy : DS.Colors.borderSubtle.opacity(0.6), lineWidth: isSelected ? 2 : 1)
        )
        .shadow(color: isSelected ? DS.Colors.buddy.opacity(0.35) : .clear, radius: 8)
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
            if isSelected { selectedLabel } else { Text(" ").font(PipType.caption) }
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
        SettingsPage(title: "Debug") {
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
        SettingsPage(title: "About") {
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
