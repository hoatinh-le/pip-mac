//
//  SettingsView.swift
//  Pip
//

import AppKit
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
                    .tag(pane)
            }
            .navigationSplitViewColumnWidth(190)
        } detail: {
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
        .frame(minWidth: 660, minHeight: 420)
    }
}

// MARK: - Providers & Keys

struct ProvidersView: View {
    @ObservedObject var providerSettings: ProviderSettings
    @Binding var isPasteKeySheetPresented: Bool

    var body: some View {
        Form {
            Section("Cloud") {
                AnthropicKeyRow(
                    providerSettings: providerSettings,
                    isPasteKeySheetPresented: $isPasteKeySheetPresented
                )

                if providerSettings.anthropicKeyState != .missing {
                    Picker("Model", selection: $providerSettings.selectedModelID) {
                        if providerSettings.availableModels.isEmpty {
                            Text(providerSettings.selectedModelID).tag(providerSettings.selectedModelID)
                        }
                        ForEach(providerSettings.availableModels) { model in
                            Text(model.displayName).tag(model.id)
                        }
                    }
                    .disabled(providerSettings.availableModels.isEmpty)

                    if providerSettings.availableModels.isEmpty {
                        Text("Press Test to load the models your key can use.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("On this Mac") {
                HStack(spacing: 10) {
                    Circle().fill(Color.gray.opacity(0.5)).frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Local (Ollama / LM Studio)").font(.headline)
                        Text("Coming in the next version").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .opacity(0.6)
            }

            Section {
                Text("Keys are stored in your Mac's Keychain and only sent to the provider they belong to. Pip has no server of its own and sends no telemetry.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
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
        case .missing, .untested: return .gray
        case .testing: return .yellow
        case .works: return .green
        case .rejected: return .red
        case .couldNotTest: return .orange
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(statusDotColor).frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text("Anthropic").font(.headline)
                Text(keyState.statusText).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let maskedKey = providerSettings.maskedAnthropicKey {
                Text(maskedKey)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Button("Paste key") { isPasteKeySheetPresented = true }
            Button("Test") { Task { await providerSettings.testAnthropicKey() } }
                .disabled(keyState == .missing || keyState == .testing)
            Button("Remove", role: .destructive) { providerSettings.removeAnthropicKey() }
                .disabled(keyState == .missing)
        }
        .padding(.vertical, 4)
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
            Text("Add your Anthropic key").font(.title3.bold())
            Text("Paste your Anthropic API key. It's stored in your Mac's Keychain and only sent to api.anthropic.com.")
                .fixedSize(horizontal: false, vertical: true)
            Link("Get a key ↗", destination: URL(string: "https://console.anthropic.com/settings/keys")!)

            HStack {
                SecureField("sk-ant-…", text: $keyInput)
                    .textFieldStyle(.roundedBorder)
                Button("Paste") {
                    keyInput = NSPasteboard.general.string(forType: .string) ?? ""
                }
            }

            if !keyInput.isEmpty && !keyLooksValid {
                Text("That doesn't look like an Anthropic key. They start with sk-ant-.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if saveFailed {
                Text("Couldn't save the key to the Keychain.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Cancel") {
                    keyInput = ""
                    dismiss()
                }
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
                .keyboardShortcut(.defaultAction)
                .disabled(!keyLooksValid)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}

// MARK: - Voice

struct VoiceSettingsView: View {
    @ObservedObject var voiceSettings: VoiceSettings
    @ObservedObject private var kokoroInstaller = KokoroModelInstaller.shared
    @State private var installedVoices: [InstalledVoiceInfo] = SystemSpeechEngine.installedEnglishVoices()

    static let previewText = "hi! this is how i sound. ask me anything on your screen."

    private var engineBinding: Binding<SpeechEngineKind> {
        Binding(
            get: { voiceSettings.selectedEngine },
            set: { voiceSettings.chooseEngine($0) }
        )
    }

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
        Form {
            Section("Engine") {
                Picker("Engine", selection: engineBinding) {
                    ForEach(SpeechEngineKind.allCases) { engine in
                        engineRow(engine).tag(engine)
                    }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
            }

            Section("Kokoro voice model") {
                kokoroInstallRow
            }

            Section("Voice") {
                switch voiceSettings.selectedEngine {
                case .kokoro:
                    Picker("Voice", selection: kokoroVoiceBinding) {
                        ForEach(KokoroVoiceCatalog.englishVoices, id: \.self) { voiceID in
                            Text(KokoroVoiceCatalog.displayName(for: voiceID)).tag(voiceID)
                        }
                    }
                case .system, .elevenLabs:
                    Picker("Voice", selection: voiceIdentifierBinding(for: .system)) {
                        Text("Automatic (best available)").tag(String?.none)
                        ForEach(installedVoices, id: \.identifier) { voice in
                            Text(VoiceRanking.displayName(for: voice)).tag(String?.some(voice.identifier))
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Get better voices: System Settings › Accessibility › Spoken Content › System Voice › Manage Voices…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Open Spoken Content Settings…") {
                            openSpokenContentSettings()
                        }
                    }
                }

                Button {
                    SpeechOutput.shared.speakText(Self.previewText)
                } label: {
                    Label("Preview", systemImage: "play.fill")
                }
            }

            Section("Speed") {
                HStack {
                    Slider(value: $voiceSettings.speechRate, in: VoiceSettings.speechRateRange, step: 0.05)
                    Text(String(format: "%.2f×", voiceSettings.speechRate))
                        .font(.system(.body, design: .monospaced))
                        .frame(width: 56, alignment: .trailing)
                }
                Text("How fast Pip talks. Kicks in on the next reply.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private func engineRow(_ engine: SpeechEngineKind) -> some View {
        let availability = engine.availability(kokoroInstalled: kokoroInstaller.isInstalled)
        VStack(alignment: .leading, spacing: 2) {
            Text(engine.displayName)
            if let caption = availability.caption {
                Text(caption).font(.caption).foregroundStyle(.secondary)
            }
        }
        .disabled(!availability.canSpeak)
    }

    /// Download / progress / ready / error for the Kokoro model (spec U11).
    @ViewBuilder
    private var kokoroInstallRow: some View {
        switch kokoroInstaller.state {
        case .notInstalled:
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Not downloaded")
                    Text("A natural voice that runs on this Mac. Free, works offline.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Download (\(KokoroModelInstaller.approximateDownloadSizeText))") {
                    kokoroInstaller.install()
                }
            }
        case .downloading(let progress):
            HStack(spacing: 10) {
                ProgressView(value: progress.fraction)
                Text(progress.percentText)
                    .font(.system(.body, design: .monospaced))
                    .frame(width: 52, alignment: .trailing)
                Button("Cancel") {
                    kokoroInstaller.cancelInstall()
                }
            }
        case .loading:
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("Getting the voice ready…")
            }
        case .ready:
            HStack {
                Label("Downloaded", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Spacer()
                Button("Remove") {
                    kokoroInstaller.remove()
                }
            }
        case .failed(let message):
            HStack {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Spacer()
                Button("Try again") {
                    kokoroInstaller.install()
                }
            }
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
        Form {
            Section("Simulate error") {
                Text("Each button shows the bubble next to your cursor and speaks the line, without touching your key.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(simulatedErrors, id: \.title) { simulatedError in
                    LabeledContent(simulatedError.title) {
                        Button("Simulate") {
                            companionManager?.presentError(simulatedError.error)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - About

struct AboutView: View {
    var body: some View {
        Form {
            Section {
                LabeledContent("Version", value: AppVersion.displayString)
                Link("github.com/hoatinh-le/pip-mac ↗", destination: URL(string: "https://github.com/hoatinh-le/pip-mac")!)
            }
            Section("Credits") {
                Text("Based on farzaa/clicky (MIT) by Farza Majeed. Not affiliated with HeyClicky / Humansongs Inc.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
