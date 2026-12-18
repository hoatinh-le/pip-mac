//
//  TagStreamParser.swift
//  PipCore
//
//  Reads a reply while it streams in and separates what is said from where
//  to point (M3.1, plan §4.3). Unlike PointTagParser (one tag at the very
//  end), tags may appear anywhere, so the buddy can point at "File" and then
//  at "Export" while Pip is still talking. Emits:
//  - .speech(text): words to say (never any part of a tag);
//  - .point(tag): a complete [POINT:...] tag;
//  - .sentenceEnd: the sentence spoken so far is complete.
//  Chunks may split anywhere, even inside a tag. A "[" that does not start a
//  [POINT: tag is ordinary speech; an unclosed or malformed POINT tag is
//  dropped, never spoken.
//

public struct PointTag: Equatable, Sendable {
    public enum Target: Equatable, Sendable {
        /// [POINT:none]: nothing to point at.
        case none
        /// [POINT:x,y]: model coordinates (see CoordinateConvention).
        case coordinate(x: Double, y: Double)
        /// [POINT:#17]: a numbered set-of-marks element (M3.5).
        case mark(Int)
    }

    public let target: Target
    public let label: String?
    /// 1-based screen from ":screenN", nil for the cursor's screen.
    public let screenNumber: Int?

    public init(target: Target, label: String? = nil, screenNumber: Int? = nil) {
        self.target = target
        self.label = label
        self.screenNumber = screenNumber
    }

    /// Parses the inside of [POINT:...] ("none", "#17:label", "x,y:label:screen2").
    public static func parse(body: String) -> PointTag? {
        var parts = body.split(separator: ":", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        guard let head = parts.first, !head.isEmpty else { return nil }
        parts.removeFirst()

        var screenNumber: Int?
        if let last = parts.last, last.lowercased().hasPrefix("screen"), let number = Int(last.dropFirst("screen".count)), number >= 1 {
            screenNumber = number
            parts.removeLast()
        }
        let labelText = parts.joined(separator: ":").trimmingCharacters(in: .whitespaces)
        let label = labelText.isEmpty ? nil : labelText

        if head.lowercased() == "none" {
            return PointTag(target: .none)
        }
        if head.hasPrefix("#") {
            guard let mark = Int(head.dropFirst()), mark >= 0 else { return nil }
            return PointTag(target: .mark(mark), label: label, screenNumber: screenNumber)
        }
        let numbers = head.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard numbers.count == 2, let x = Double(numbers[0]), let y = Double(numbers[1]),
              x.isFinite, y.isFinite else { return nil }
        return PointTag(target: .coordinate(x: x, y: y), label: label, screenNumber: screenNumber)
    }
}

public enum TagStreamEvent: Equatable, Sendable {
    case speech(String)
    case point(PointTag)
    case sentenceEnd
}

public struct TagStreamParser: Sendable {
    /// Longer than any real tag; beyond this a "[POINT:" candidate is junk.
    public static let maximumTagLength = 160
    private static let tagPrefix = Array("[point:")

    private var candidate = ""          // text from "[" while it may still be a tag
    private var isInCandidate = false
    /// After an overlong "[POINT:..." the rest of that junk word is skipped.
    private var isSkippingMalformedTag = false
    private var pendingSentenceEnd = false
    private var hasSpeechInSentence = false
    private var previousCharacter: Character?
    private var characterBeforePrevious: Character?

    public init() {}

    /// Feed the next chunk of the reply.
    public mutating func consume(_ chunk: String) -> [TagStreamEvent] {
        var events: [TagStreamEvent] = []
        for character in chunk {
            process(character, into: &events)
        }
        return Self.coalesced(events)
    }

    /// The reply is complete: flush what is left.
    public mutating func finish() -> [TagStreamEvent] {
        var events: [TagStreamEvent] = []
        if isInCandidate {
            // An unclosed "[POINT:..." is dropped; any other "[..." was speech.
            if candidate.count < 2 || !isPointPrefix(candidate) {
                appendSpeech(candidate, into: &events)
            }
            candidate = ""
            isInCandidate = false
        }
        if hasSpeechInSentence {
            events.append(.sentenceEnd)
            hasSpeechInSentence = false
        }
        pendingSentenceEnd = false
        isSkippingMalformedTag = false
        return Self.coalesced(events)
    }

    /// Convenience for tests and non-streaming callers.
    public static func parse(_ text: String) -> [TagStreamEvent] {
        var parser = TagStreamParser()
        return coalesced(parser.consume(text) + parser.finish())
    }

    // MARK: - State machine

    private mutating func process(_ character: Character, into events: inout [TagStreamEvent]) {
        if isSkippingMalformedTag {
            if character == "]" { isSkippingMalformedTag = false; return }
            guard character.isWhitespace else { return }
            isSkippingMalformedTag = false
        }
        if isInCandidate {
            candidate.append(character)
            if character == "]" {
                closeCandidate(into: &events)
            } else if !isPointPrefix(candidate) {
                // Not a POINT tag after all ("[1]", "[sic"): it was speech.
                let text = candidate
                candidate = ""
                isInCandidate = false
                // Re-run the characters after "[" so a "[" inside starts a new candidate.
                appendSpeech("[", into: &events)
                for later in text.dropFirst() { process(later, into: &events) }
            } else if candidate.count > Self.maximumTagLength {
                candidate = ""
                isInCandidate = false
                isSkippingMalformedTag = true
            }
            return
        }

        if character == "[" {
            isInCandidate = true
            candidate = "["
            return
        }

        if pendingSentenceEnd {
            pendingSentenceEnd = false
            if character.isWhitespace {
                emitSentenceEnd(into: &events)
            }
        }

        if character == "\n" {
            emitSentenceEnd(into: &events)
            remember(character)
            return
        }

        let previous = previousCharacter, beforePrevious = characterBeforePrevious
        appendSpeech(String(character), into: &events)

        switch character {
        case "!", "?":
            pendingSentenceEnd = true
        case ".":
            // "U.S.": a period after a lone capital letter is an initial.
            let isInitial = (beforePrevious.map { !$0.isLetter } ?? true) && (previous?.isUppercase ?? false)
            if !isInitial { pendingSentenceEnd = true }
        default:
            break
        }
    }

    private mutating func closeCandidate(into events: inout [TagStreamEvent]) {
        let text = candidate
        candidate = ""
        isInCandidate = false
        let body = String(text.dropFirst(Self.tagPrefix.count).dropLast())
        if let tag = PointTag.parse(body: body) {
            events.append(.point(tag))
        }
        // A malformed [POINT:...] is dropped silently.
    }

    private func isPointPrefix(_ text: String) -> Bool {
        let lowered = Array(text.lowercased())
        let compared = min(lowered.count, Self.tagPrefix.count)
        return Array(lowered.prefix(compared)) == Array(Self.tagPrefix.prefix(compared))
    }

    private mutating func appendSpeech(_ text: String, into events: inout [TagStreamEvent]) {
        guard !text.isEmpty else { return }
        events.append(.speech(text))
        if text.contains(where: { !$0.isWhitespace }) { hasSpeechInSentence = true }
        for character in text { remember(character) }
    }

    private mutating func emitSentenceEnd(into events: inout [TagStreamEvent]) {
        guard hasSpeechInSentence else { return }
        events.append(.sentenceEnd)
        hasSpeechInSentence = false
    }

    private mutating func remember(_ character: Character) {
        characterBeforePrevious = previousCharacter
        previousCharacter = character
    }

    /// Joins neighbouring speech events so results don't depend on chunking.
    static func coalesced(_ events: [TagStreamEvent]) -> [TagStreamEvent] {
        var result: [TagStreamEvent] = []
        for event in events {
            if case .speech(let text) = event, case .speech(let previous)? = result.last {
                result[result.count - 1] = .speech(previous + text)
            } else {
                result.append(event)
            }
        }
        return result
    }
}
