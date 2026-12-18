//
//  PointingSettingsView.swift
//  Pip
//
//  Settings › General › Pointing precision (M3.5). Plain controls on
//  purpose: the UI owner restyles and embeds it.
//

import PipCore
import SwiftUI

struct PointingSettingsView: View {
    @ObservedObject var settings: PointingSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Pointing precision", selection: $settings.precision) {
                ForEach(PointingPrecision.allCases) { precision in
                    Text(precision.displayName).tag(precision)
                }
            }
            .pickerStyle(.segmented)

            Text(explanation)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var explanation: String {
        switch settings.precision {
        case .auto: return "Auto: numbered marks for models on this Mac, snapping for Claude."
        case .raw: return "Raw: goes exactly where the model says."
        case .snap: return "Snap: lands on the nearest matching button or menu."
        case .marks: return "Marks: numbers every button on the screenshot so the model picks one. Most precise for small models."
        }
    }
}
