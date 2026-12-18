//
//  PresetSettingsView.swift
//  Pip
//
//  Setup presets (M2.7): two cards, "One key – Anthropic" (Recommended) and
//  "Fully local", plus "Custom" when the settings match neither. Plain
//  controls on purpose: the UI owner restyles and embeds it.
//

import PipCore
import SwiftUI

struct PresetSettingsView: View {
    @ObservedObject var store: PresetStore
    @ObservedObject var localProviderSettings: LocalProviderSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(Preset.allCases) { preset in
                    presetCard(preset)
                }
            }

            if store.currentPreset == nil {
                Label("Custom: you changed a setting, so this matches neither card.", systemImage: "slider.horizontal.3")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if store.currentPreset == .fullyLocal, !localProviderSettings.isConfigured {
                Text("Start Ollama (or LM Studio) and pick a model under Providers & Keys › On this Mac.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            Text("More (untested): OpenAI or OpenRouter work through the same Local settings with a custom Base URL.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func presetCard(_ preset: Preset) -> some View {
        let isSelected = store.currentPreset == preset
        return Button {
            store.apply(preset)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    Text(preset.title).bold()
                    if let badge = preset.badge {
                        Text(badge)
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .overlay(Capsule().stroke(.secondary))
                    }
                }
                Text(preset.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(preset == .oneKeyAnthropic ? store.anthropicCostText : "free")
                    .font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .contentShape(Rectangle())
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.4), lineWidth: isSelected ? 2 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
