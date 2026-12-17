//
//  KeyState.swift
//  PipCore
//
//  What Pip knows about the user's Anthropic key. Drives the status dot in
//  Settings and the "Add your Anthropic key" card in the panel.
//

import Foundation

public enum KeyState: Equatable, Sendable {
    /// No key in the Keychain.
    case missing
    /// A key is stored but has not been tested in this session.
    case untested
    /// A test request is running.
    case testing
    /// Anthropic accepted the key.
    case works
    /// Anthropic rejected the key (401/403).
    case rejected
    /// The test could not reach Anthropic (offline, timeout, server busy).
    case couldNotTest

    /// True when Pip may try to answer: there is a key that was not rejected.
    public var canAskQuestions: Bool {
        switch self {
        case .missing, .rejected: return false
        case .untested, .testing, .works, .couldNotTest: return true
        }
    }

    /// Short label shown next to the status dot.
    public var statusText: String {
        switch self {
        case .missing: return "No key"
        case .untested: return "Not tested yet"
        case .testing: return "Testing…"
        case .works: return "Key works"
        case .rejected: return "Key rejected"
        case .couldNotTest: return "Couldn't reach Anthropic"
        }
    }

    /// Result of a key test: works, rejected, or could not test.
    public static func afterTest(error: PipError?) -> KeyState {
        guard let error else { return .works }
        return error == .keyRejected ? .rejected : .couldNotTest
    }
}
