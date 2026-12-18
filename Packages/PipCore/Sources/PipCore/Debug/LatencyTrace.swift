//
//  LatencyTrace.swift
//  PipCore
//
//  Measure before optimising (M2.8). One LatencyTurn per question:
//  - stt: key released -> transcript ready
//  - ttft: request sent -> first answer text
//  - firstAudio: key released -> first audio playing
//  The last 50 turns are kept for p50/p95. Nothing is sent anywhere.
//

import Foundation

public struct LatencyTurn: Equatable, Sendable {
    public var stt: TimeInterval?
    public var ttft: TimeInterval?
    public var firstAudio: TimeInterval?
    /// e.g. "Anthropic · claude-sonnet-4-6" or "Local · qwen3-vl:8b-instruct".
    public var provider: String?

    public init(stt: TimeInterval? = nil, ttft: TimeInterval? = nil, firstAudio: TimeInterval? = nil, provider: String? = nil) {
        self.stt = stt
        self.ttft = ttft
        self.firstAudio = firstAudio
        self.provider = provider
    }

    /// "stt 210ms · ttft 840ms · first audio 1.31s"
    public var hudLine: String {
        [("stt", stt), ("ttft", ttft), ("first audio", firstAudio)]
            .map { name, value in "\(name) \(value.map(LatencyTrace.format) ?? "–")" }
            .joined(separator: " · ")
    }
}

public struct LatencyTrace: Sendable {
    public static let capacity = 50
    public private(set) var turns: [LatencyTurn] = []

    public init() {}

    public mutating func record(_ turn: LatencyTurn) {
        turns.append(turn)
        if turns.count > Self.capacity { turns.removeFirst(turns.count - Self.capacity) }
    }

    /// Nearest-rank percentile (p in 0...100) of one measurement over the kept turns.
    public func percentile(_ p: Double, of keyPath: KeyPath<LatencyTurn, TimeInterval?>) -> TimeInterval? {
        let values = turns.compactMap { $0[keyPath: keyPath] }.sorted()
        guard !values.isEmpty else { return nil }
        let rank = Int((p / 100 * Double(values.count)).rounded(.up))
        return values[min(max(rank, 1), values.count) - 1]
    }

    /// "first audio p50 1.20s · p95 2.40s (12 turns)"
    public var summary: String {
        let parts: [(String, KeyPath<LatencyTurn, TimeInterval?>)] = [("stt", \.stt), ("ttft", \.ttft), ("first audio", \.firstAudio)]
        let lines = parts.map { name, keyPath in
            "\(name) p50 \(percentile(50, of: keyPath).map(Self.format) ?? "–") · p95 \(percentile(95, of: keyPath).map(Self.format) ?? "–")"
        }
        return lines.joined(separator: "\n") + "\n(\(turns.count) turn\(turns.count == 1 ? "" : "s"))"
    }

    /// 0.21 -> "210ms", 1.314 -> "1.31s".
    public static func format(_ seconds: TimeInterval) -> String {
        seconds < 1 ? "\(Int((seconds * 1000).rounded()))ms" : String(format: "%.2fs", seconds)
    }
}
