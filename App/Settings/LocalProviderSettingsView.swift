//
//  LocalProviderSettingsView.swift
//  Pip
//
//  Settings › Providers & Keys › Local (M2.3): base URL with Ollama /
//  LM Studio presets, model picker from /models, Test, and "answer with the
//  local model". Plain Form rows on purpose: the UI owner restyles and embeds
//  it (see docs/ui-spec.md U10).
//

import PipCore
import SwiftUI

struct LocalProviderSettingsView: View {
    @ObservedObject var settings: LocalProviderSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            rows
        }
    }

    @ViewBuilder
    private var rows: some View {
        Toggle("Answer with a model on this Mac (Ollama / LM Studio)", isOn: $settings.useLocalProvider)

        HStack {
            TextField("Base URL", text: $settings.baseURL)
                .textFieldStyle(.roundedBorder)
            Menu("Presets") {
                ForEach(OpenAICompatibleAPI.presets) { preset in
                    Button("\(preset.name)  \(preset.baseURL)") { settings.baseURL = preset.baseURL }
                }
            }
            .fixedSize()
            Button("Test") { Task { await settings.testConnection() } }
                .disabled(settings.connectionState == .testing)
        }

        statusLine

        Picker("Model", selection: $settings.selectedModelID) {
            if settings.availableModels.isEmpty {
                Text(settings.selectedModelID.isEmpty ? "Press Test to load models" : settings.selectedModelID)
                    .tag(settings.selectedModelID)
            }
            ForEach(settings.availableModels) { model in
                Text(model.displayName).tag(model.id)
            }
        }
        .disabled(settings.availableModels.isEmpty)

        if !settings.isOnThisMac {
            Text("This server is not on this Mac: your screenshots and questions go to it.")
                .font(.caption)
                .foregroundStyle(.orange)
        }
        Text("Pip always sends a screenshot, so pick a model that can see images. Recommended: qwen3-vl:8b-instruct (in Terminal: ollama pull qwen3-vl:8b-instruct). “Thinking” models are too slow to talk. Local answers are free but slower.")
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var statusLine: some View {
        switch settings.connectionState {
        case .notTested:
            EmptyView()
        case .testing:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Connecting…").font(.caption)
            }
        case .works(let modelCount):
            Label("Connected · \(modelCount) model\(modelCount == 1 ? "" : "s")", systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
        }
    }
}
