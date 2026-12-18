//
//  PointingSettings.swift
//  Pip
//
//  "Pointing precision: Auto / Raw / Snap / Marks" (M3.5). Auto uses
//  numbered marks for local models and accessibility snapping for Claude.
//

import Combine
import Foundation
import PipCore

@MainActor
final class PointingSettings: ObservableObject {
    static let shared = PointingSettings()
    private static let precisionKey = "pointing.precision"

    @Published var precision: PointingPrecision {
        didSet { userDefaults.set(precision.rawValue, forKey: Self.precisionKey) }
    }

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.precision = userDefaults.string(forKey: Self.precisionKey).flatMap(PointingPrecision.init(rawValue:)) ?? .auto
    }
}
