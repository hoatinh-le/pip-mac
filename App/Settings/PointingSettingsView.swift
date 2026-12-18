//
//  PointingSettingsView.swift
//  Pip
//
//  Settings › General › Pointing precision (M3.5), in the reference
//  Settings style (HCSegmented in a SettingsRow).
//

import PipCore
import SwiftUI

struct PointingSettingsView: View {
    @ObservedObject var settings: PointingSettings

    /// A Settings row in the reference style: title and the current mode's
    /// explanation on the left, the segmented control on the right.
    var body: some View {
        SettingsRow(title: "Pointing precision", caption: explanation) {
            HCSegmented(
                options: PointingPrecision.allCases,
                isSelected: { $0 == settings.precision },
                label: { $0.displayName },
                select: { settings.precision = $0 }
            )
            .fixedSize()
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
