//
//  SpeechRateMapping.swift
//  PipCore
//
//  Maps Pip's user-facing speed multiplier (0.5x-2.0x, 1.0x = normal) to the
//  AVSpeechUtterance.rate domain (0.0...1.0, default 0.5), without needing
//  AVFoundation here.
//

public enum SpeechRateMapping {
    public static let minimumUtteranceRate: Double = 0.0
    public static let maximumUtteranceRate: Double = 1.0
    public static let defaultUtteranceRate: Double = 0.5

    /// `speed` is Pip's 0.5x-2.0x multiplier; the result is clamped to
    /// AVSpeechUtterance's valid rate range.
    public static func utteranceRate(forSpeed speed: Double) -> Double {
        let rate = defaultUtteranceRate * speed
        return min(max(rate, minimumUtteranceRate), maximumUtteranceRate)
    }
}
