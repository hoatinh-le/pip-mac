//
//  SentenceSplitter.swift
//  PipCore
//
//  Speaks while the answer is still streaming in (M2.5): feed it the text so
//  far, get back each sentence as soon as it is complete. A sentence is
//  complete once its . ! ? is followed by a space (or at a line break), so
//  "3." of "3.5" and "U." of "U.S." are never cut. Anything from a "[" on is
//  held back: it may be the start of the [POINT:...] tag, which is not said.
//

public struct SentenceSplitter: Sendable {
    /// The speakable prefix already handed out.
    public private(set) var emittedText = ""

    public init() {}

    /// New complete sentences in textSoFar (the full answer so far).
    public mutating func newSentences(in textSoFar: String) -> [String] {
        let speakable = Self.speakablePrefix(of: textSoFar)
        guard speakable.count > emittedText.count, speakable.hasPrefix(emittedText) else { return [] }
        let pending = Array(speakable.dropFirst(emittedText.count))

        var sentences: [String] = []
        var sentenceStart = 0
        for index in pending.indices {
            let character = pending[index]
            guard index + 1 < pending.count || character == "\n" else { break }
            let next: Character? = index + 1 < pending.count ? pending[index + 1] : nil
            var endsSentence = false
            if character == "\n" {
                endsSentence = true
            } else if character == "!" || character == "?" {
                endsSentence = next?.isWhitespace ?? false
            } else if character == "." {
                let previous: Character? = index > 0 ? pending[index - 1] : emittedText.last
                let beforePrevious: Character? = index > 1 ? pending[index - 2] : nil
                let isInitial = (previous?.isUppercase ?? false) && !(beforePrevious?.isLetter ?? false)
                endsSentence = !isInitial && (next?.isWhitespace ?? false)
            }
            if endsSentence {
                let sentence = String(pending[sentenceStart...index]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !sentence.isEmpty { sentences.append(sentence) }
                sentenceStart = index + 1
            }
        }
        emittedText += String(pending[0..<sentenceStart])
        return sentences
    }

    /// What is left to say once the answer is complete. finalSpokenText is
    /// the answer with the [POINT] tag removed.
    public mutating func remainder(of finalSpokenText: String) -> String {
        let alreadySaid = emittedText.trimmingCharacters(in: .whitespacesAndNewlines)
        let final = finalSpokenText.trimmingCharacters(in: .whitespacesAndNewlines)
        emittedText = finalSpokenText
        guard !alreadySaid.isEmpty else { return final }
        guard final.hasPrefix(alreadySaid) else {
            // The final text differs from what streamed (unexpected): say only what is new by length.
            return final.count > alreadySaid.count ? String(final.dropFirst(alreadySaid.count)).trimmingCharacters(in: .whitespacesAndNewlines) : ""
        }
        return String(final.dropFirst(alreadySaid.count)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Text before the first "[" (a possible [POINT:...] tag).
    public static func speakablePrefix(of text: String) -> String {
        guard let bracket = text.firstIndex(of: "[") else { return text }
        return String(text[..<bracket])
    }
}
