//
//  SpeechRecognitionSettingsView.swift
//  Pip
//
//  Settings › Voice › Speech recognition (M2.4): On this Mac (Whisper,
//  default) / Apple, the Whisper model (base / small) with Download,
//  progress and Remove. Plain rows on purpose: the UI owner restyles and
//  embeds it.
//

import PipCore
import SwiftUI

struct SpeechRecognitionSettingsView: View {
    @ObservedObject var settings: SpeechRecognitionSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Speech recognition", selection: $settings.engine) {
                ForEach(SpeechRecognitionEngine.allCases) { engine in
                    Text(engine.displayName).tag(engine)
                }
            }
            .pickerStyle(.segmented)

            if settings.engine == .onThisMac {
                Picker("Model", selection: $settings.whisperModel) {
                    ForEach(WhisperModelChoice.allCases) { model in
                        Text("\(model.displayName) (\(model.approximateSizeText))").tag(model)
                    }
                }
                .disabled(isBusy)

                modelStatus

                Text("Whisper runs on this Mac: free, works offline, and your voice never leaves the Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Apple's speech recognition. It may send audio to Apple unless on-device dictation is available for your language.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var isBusy: Bool {
        switch settings.modelState {
        case .downloading, .loading: return true
        default: return false
        }
    }

    @ViewBuilder
    private var modelStatus: some View {
        switch settings.modelState {
        case .notInstalled:
            HStack {
                Button("Download") { settings.installSelectedModel() }
                Text(settings.whisperModel.approximateSizeText).font(.caption).foregroundStyle(.secondary)
            }
        case .downloading(let progress):
            HStack {
                ProgressView(value: progress.fraction)
                Text("Downloading \(settings.whisperModel.rawValue) model… \(progress.percentText)")
                    .font(.caption)
                    .monospacedDigit()
                Button("Cancel") { settings.cancelInstall() }
            }
        case .loading:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Getting ready…").font(.caption)
            }
        case .ready:
            HStack {
                Label("Installed", systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
                Spacer()
                Button("Remove") { settings.removeSelectedModel() }
            }
        case .failed(let message):
            HStack {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                Button("Try again") { settings.installSelectedModel() }
            }
        }
    }
}
