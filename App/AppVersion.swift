//
//  AppVersion.swift
//  Pip
//
//  The version string shown in the UI, e.g. "0.0.2" for releases and
//  "0.0.2-dev" for local Debug builds.
//

import Foundation

enum AppVersion {
    static var marketingVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    }

    static var displayString: String {
        #if DEBUG
        return "\(marketingVersion)-dev"
        #else
        return marketingVersion
        #endif
    }
}
