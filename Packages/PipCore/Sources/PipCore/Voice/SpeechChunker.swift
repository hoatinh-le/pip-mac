//
//  SpeechChunker.swift
//  PipCore
//
//  Splits a reply into pieces for on-device speech: the first sentence on
//  its own (so the first words play quickly), then the rest packed into
//  pieces of whole sentences. Rendering the next piece while the previous
//  one plays keeps the voice continuous.
//

public enum SpeechChunker {
    /// Longest piece after the first, in characters (whole sentences are never cut).
    public static let maximumPackedLength = 280

    public static func chunks(of text: String) -> [String] {
        let sentences = splitIntoSentences(text)
        guard let firstSentence = sentences.first else { return [] }
        var pieces = [firstSentence]
        var current = ""
        for sentence in sentences.dropFirst() {
            if current.isEmpty {
                current = sentence
            } else if current.count + 1 + sentence.count <= maximumPackedLength {
                current += " " + sentence
            } else {
                pieces.append(current)
                current = sentence
            }
        }
        if !current.isEmpty { pieces.append(current) }
        return pieces
    }

    /// Sentences end at . ! ? or a line break. A period between digits
    /// ("3.5") or after a single capital letter ("U.S.") does not end one.
    public static func splitIntoSentences(_ text: String) -> [String] {
        let characters = Array(text)
        var sentences: [String] = []
        var current = ""
        for index in characters.indices {
            let character = characters[index]
            current.append(character)
            let next: Character? = index + 1 < characters.count ? characters[index + 1] : nil
            var endsSentence = false
            if character == "\n" {
                endsSentence = true
            } else if character == "!" || character == "?" {
                endsSentence = next == nil || next!.isWhitespace
            } else if character == "." {
                let previous: Character? = index > 0 ? characters[index - 1] : nil
                let isDecimal = (previous?.isNumber ?? false) && (next?.isNumber ?? false)
                let isInitial = (previous?.isUppercase ?? false)
                    && (index < 2 || !characters[index - 2].isLetter)
                endsSentence = !isDecimal && !isInitial && (next == nil || next!.isWhitespace)
            }
            if endsSentence {
                let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { sentences.append(trimmed) }
                current = ""
            }
        }
        let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { sentences.append(trimmed) }
        return sentences
    }
}
