//
//  PromptBuilder.swift
//  PipCore
//
//  Prompts live as editable Markdown files (Sources/PipCore/Resources/prompts/)
//  instead of Swift strings (M1.7). Placeholders look like {{app_name}}.
//

import Foundation

public enum PromptBuilder {
    public enum PromptError: Error, Equatable {
        case templateNotFound(String)
        case unfilledPlaceholder(String)
    }

    /// Loads prompts/<name>.md from PipCore's resources.
    public static func loadTemplate(named templateName: String) throws -> String {
        guard let templateURL = Bundle.module.url(forResource: templateName, withExtension: "md", subdirectory: "prompts"),
              let template = try? String(contentsOf: templateURL, encoding: .utf8) else {
            throw PromptError.templateNotFound(templateName)
        }
        return template.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Replaces every {{key}} with its value. Throws if a placeholder is left,
    /// so a typo in a prompt file is caught by the tests instead of reaching Claude.
    public static func fill(_ template: String, values: [String: String]) throws -> String {
        var filledText = template
        for (placeholderName, value) in values {
            filledText = filledText.replacingOccurrences(of: "{{\(placeholderName)}}", with: value)
        }
        if let leftoverRange = filledText.range(of: #"\{\{[a-zA-Z_]+\}\}"#, options: .regularExpression) {
            throw PromptError.unfilledPlaceholder(String(filledText[leftoverRange]))
        }
        return filledText
    }

    /// The system prompt for spoken answers (prompts/voice-system.md).
    /// markedScreen: the 1-based screen that has set-of-marks chips (M3.5),
    /// which adds prompts/voice-system-marks.md.
    public static func voiceSystemPrompt(appName: String = "pip", screenCount: Int, markedScreen: Int? = nil) throws -> String {
        let base = try fill(loadTemplate(named: "voice-system"), values: [
            "app_name": appName,
            "screens": screensDescription(screenCount: screenCount),
        ])
        guard let markedScreen else { return base }
        let marks = try fill(loadTemplate(named: "voice-system-marks"), values: [
            "marked_screen": screenCount > 1 ? "screen \(markedScreen)" : "the user's screen",
        ])
        return base + "\n\n" + marks
    }

    /// "their screen", "their two screens", ... (spelled out, as the prompt asks for speech).
    public static func screensDescription(screenCount: Int) -> String {
        let spelledNumbers = ["two", "three", "four", "five", "six", "seven", "eight", "nine"]
        guard screenCount > 1 else { return "their screen" }
        let spelledCount = screenCount <= 9 ? spelledNumbers[screenCount - 2] : String(screenCount)
        return "their \(spelledCount) screens"
    }
}
