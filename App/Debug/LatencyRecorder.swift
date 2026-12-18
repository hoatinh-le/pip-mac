//
//  LatencyRecorder.swift
//  Pip
//
//  Collects the timestamps of one question (M2.8) and keeps the LatencyTrace.
//  CompanionManager / SpeechOutput call the mark functions; the HUD shows the
//  latest turn. Times stay in memory; "Copy debug log" puts them on the
//  clipboard only when the user asks.
//

import Combine
import Foundation
import PipCore

@MainActor
final class LatencyRecorder: ObservableObject {
    static let shared = LatencyRecorder()

    @Published private(set) var trace = LatencyTrace()
    @Published private(set) var lastTurn: LatencyTurn?

    private var keyUpAt: Date?
    private var requestStartedAt: Date?
    private var current = LatencyTurn()
    private var isTurnOpen = false

    /// Push-to-talk released: a new turn starts.
    func markKeyUp() {
        keyUpAt = Date()
        requestStartedAt = nil
        current = LatencyTurn()
        isTurnOpen = true
    }

    func markTranscriptReady() {
        guard isTurnOpen, let keyUpAt, current.stt == nil else { return }
        current.stt = Date().timeIntervalSince(keyUpAt)
    }

    func markRequestStarted(provider: String) {
        guard isTurnOpen else { return }
        requestStartedAt = Date()
        current.provider = provider
    }

    func markFirstToken() {
        guard isTurnOpen, let requestStartedAt, current.ttft == nil else { return }
        current.ttft = Date().timeIntervalSince(requestStartedAt)
    }

    /// First audio of the answer: the turn is complete.
    func markFirstAudio() {
        guard isTurnOpen, let keyUpAt else { return }
        current.firstAudio = Date().timeIntervalSince(keyUpAt)
        finishTurn()
    }

    /// The question ended without audio (error, cancelled): keep what we have.
    func markTurnAbandoned() {
        guard isTurnOpen else { return }
        finishTurn()
    }

    private func finishTurn() {
        isTurnOpen = false
        trace.record(current)
        lastTurn = current
        print("⏱️ \(current.hudLine) · \(current.provider ?? "")")
    }

    /// Text for "Copy debug log": app version, provider, latencies. Never keys.
    func debugLogText() -> String {
        var lines = ["Pip \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?") · macOS \(ProcessInfo.processInfo.operatingSystemVersionString)"]
        lines.append("Latency (last \(trace.turns.count) questions):")
        lines.append(trace.summary)
        for turn in trace.turns.suffix(10) {
            lines.append("  \(turn.hudLine) · \(turn.provider ?? "")")
        }
        return lines.joined(separator: "\n")
    }
}
