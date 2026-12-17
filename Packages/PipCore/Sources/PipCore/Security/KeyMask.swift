//
//  KeyMask.swift
//  PipCore
//
//  Shows an API key without revealing it: "sk-ant-…a1B2".
//

import Foundation

public enum KeyMask {
    private static let anthropicKeyPrefix = "sk-ant-"

    /// "sk-ant-api03-…long…a1B2" -> "sk-ant-…a1B2". Short or odd strings are
    /// never revealed: they become bullets.
    public static func mask(_ key: String) -> String {
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedKey.count >= 12 else {
            return String(repeating: "•", count: 4)
        }
        let lastFourCharacters = trimmedKey.suffix(4)
        let visiblePrefix = trimmedKey.hasPrefix(anthropicKeyPrefix) ? anthropicKeyPrefix : ""
        return "\(visiblePrefix)…\(lastFourCharacters)"
    }

    /// A light format check before saving, so an obvious copy mistake (an
    /// empty clipboard, a sentence, a different provider's key) is caught.
    public static func looksLikeAnthropicKey(_ key: String) -> Bool {
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedKey.hasPrefix(anthropicKeyPrefix)
            && trimmedKey.count >= 20
            && !trimmedKey.contains(where: { $0.isWhitespace })
    }
}
