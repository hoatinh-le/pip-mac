//
//  PointScheduler.swift
//  PipCore
//
//  When the buddy flies to each target (M3.3): a point is released when the
//  sentence it belongs to starts playing, so the arrow moves as Pip says
//  "this button". With several points the buddy hops between them and holds
//  each for at least minimumHold. Time is passed in, so tests use a fake clock.
//

import Foundation

public struct PointScheduler<Point: Sendable>: Sendable {
    /// A target stays at least this long before the buddy hops to the next.
    public static var minimumHold: TimeInterval { 1.5 }

    private struct Pending: Sendable {
        let point: Point
        let sentenceIndex: Int
    }

    private var pending: [Pending] = []
    private var ready: [Point] = []
    private var lastShownAt: Date?
    private var startedSentenceCount = 0

    public init() {}

    public var hasPendingPoints: Bool { !pending.isEmpty || !ready.isEmpty }

    /// A point from the reply, tied to the sentence it was written in (0-based).
    /// If that sentence is already playing, it is ready at once.
    public mutating func add(_ point: Point, sentenceIndex: Int) {
        if sentenceIndex < startedSentenceCount {
            ready.append(point)
        } else {
            pending.append(Pending(point: point, sentenceIndex: sentenceIndex))
        }
    }

    /// Sentence number `index` started playing: its points (and earlier ones) are ready.
    public mutating func sentenceStarted(_ index: Int) {
        startedSentenceCount = max(startedSentenceCount, index + 1)
        releasePending { $0.sentenceIndex <= index }
    }

    /// Speech ended or failed: show whatever is left, in order.
    public mutating func releaseAll() {
        releasePending { _ in true }
    }

    /// The next point to fly to now, if one is ready and the hold has passed.
    public mutating func nextPoint(now: Date) -> Point? {
        guard !ready.isEmpty else { return nil }
        if let lastShownAt, now.timeIntervalSince(lastShownAt) < Self.minimumHold { return nil }
        lastShownAt = now
        return ready.removeFirst()
    }

    /// When nextPoint could next return something (for the caller's timer).
    public func nextCheckTime() -> Date? {
        guard !ready.isEmpty else { return nil }
        return lastShownAt.map { $0.addingTimeInterval(Self.minimumHold) } ?? .distantPast
    }

    private mutating func releasePending(_ shouldRelease: (Pending) -> Bool) {
        var stillPending: [Pending] = []
        for item in pending {
            if shouldRelease(item) { ready.append(item.point) } else { stillPending.append(item) }
        }
        pending = stillPending
    }
}

/// Groups a reply's TagStreamEvents into numbered sentences, so each point
/// knows which sentence it belongs to. A tag written right after a sentence
/// ended (before any new words) belongs to that sentence.
public struct SpokenSentenceCollector: Sendable {
    public private(set) var completedSentences: [String] = []
    private var currentSentence = ""

    public init() {}

    public struct CollectedPoint: Sendable {
        public let tag: PointTag
        public let sentenceIndex: Int
    }

    public struct Output: Sendable {
        public var sentences: [String] = []
        public var points: [CollectedPoint] = []
    }

    public mutating func collect(_ events: [TagStreamEvent]) -> Output {
        var output = Output()
        for event in events {
            switch event {
            case .speech(let text):
                currentSentence += text
            case .sentenceEnd:
                // Collapse spaces left where a tag was cut out ("File [POINT:..]." -> "File.").
                var sentence = currentSentence.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
                for mark in [".", ",", "!", "?", ";", ":"] {
                    sentence = sentence.replacingOccurrences(of: " " + mark, with: mark)
                }
                currentSentence = ""
                if !sentence.isEmpty {
                    completedSentences.append(sentence)
                    output.sentences.append(sentence)
                }
            case .point(let tag):
                let hasNewWords = currentSentence.contains { !$0.isWhitespace }
                let index = hasNewWords || completedSentences.isEmpty ? completedSentences.count : completedSentences.count - 1
                output.points.append(CollectedPoint(tag: tag, sentenceIndex: index))
            }
        }
        return output
    }

    /// Everything said, joined (for the conversation history).
    public var spokenText: String { completedSentences.joined(separator: " ") }
}
