//
//  BuddyPalette.swift
//  PipCore
//
//  The cursor-buddy colour choices (UI spec §1.1, decision D4) and the hex
//  handling behind the stored "buddyColorHex" setting. Pure Swift, so it is
//  tested on macOS and Linux; the app turns the hex into a SwiftUI Color.
//

public struct BuddySwatch: Equatable, Sendable, Identifiable {
    public let name: String
    public let hex: String
    public var id: String { hex }
}

public enum BuddyPalette {
    /// UserDefaults / @AppStorage key holding "#RRGGBB".
    public static let storageKey = "buddyColorHex"

    /// Upstream's triangle blue, so nothing changes until the user picks.
    public static let defaultHex = "#3380FF"

    /// The four HeyClicky-style swatches first, then two from upstream's palette.
    public static let swatches: [BuddySwatch] = [
        BuddySwatch(name: "Red", hex: "#FF4045"),
        BuddySwatch(name: "Blue", hex: "#3380FF"),
        BuddySwatch(name: "Yellow", hex: "#FFD91A"),
        BuddySwatch(name: "Green", hex: "#00DF8A"),
        BuddySwatch(name: "Purple", hex: "#8F46EB"),
        BuddySwatch(name: "Orange", hex: "#FF8C33"),
    ]

    /// Uppercase "#RRGGBB", or nil when the text is not a 6-digit hex colour.
    public static func normalizedHex(_ text: String) -> String? {
        var digits = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if digits.hasPrefix("#") { digits.removeFirst() }
        guard digits.count == 6, digits.allSatisfy({ $0.isHexDigit }) else { return nil }
        return "#" + digits
    }

    /// The stored value, falling back to the default when it is missing or broken.
    public static func resolvedHex(_ storedText: String?) -> String {
        storedText.flatMap(normalizedHex) ?? defaultHex
    }

    /// RGB components 0...1 of a valid hex colour.
    public static func rgb(fromHex hex: String) -> (red: Double, green: Double, blue: Double)? {
        guard let normalized = normalizedHex(hex),
              let value = UInt32(normalized.dropFirst(), radix: 16) else { return nil }
        return (Double((value >> 16) & 0xFF) / 255, Double((value >> 8) & 0xFF) / 255, Double(value & 0xFF) / 255)
    }

    /// "#RRGGBB" from RGB components 0...1 (clamped).
    public static func hex(red: Double, green: Double, blue: Double) -> String {
        func byte(_ component: Double) -> Int { Int((min(max(component, 0), 1) * 255).rounded()) }
        let digits = [byte(red), byte(green), byte(blue)].map { value -> String in
            let text = String(value, radix: 16, uppercase: true)
            return text.count == 1 ? "0" + text : text
        }
        return "#" + digits.joined()
    }

    /// Custom colours keep saturation >= 0.5 and brightness >= 0.7 so the
    /// buddy's glow still reads on both dark and light apps (spec §1.1).
    public static func clampedForGlow(hue: Double, saturation: Double, brightness: Double)
        -> (hue: Double, saturation: Double, brightness: Double) {
        (hue, max(saturation, 0.5), max(brightness, 0.7))
    }
}
