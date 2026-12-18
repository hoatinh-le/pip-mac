import Testing
@testable import PipCore

struct SpeechRecognitionChoicesTests {

    @Test func whisperMarkersAreNotSpeech() {
        #expect(TranscriptCleanup.spokenText(" Hello Pip, what app is this?") == "Hello Pip, what app is this?")
        #expect(TranscriptCleanup.spokenText("[BLANK_AUDIO]") == "")
        #expect(TranscriptCleanup.spokenText("(music) okay  [ Silence ] go") == "okay go")
        #expect(TranscriptCleanup.spokenText("<|startoftranscript|> hi <|endoftext|>") == "hi")
    }

    @Test func modelChoices() {
        #expect(WhisperModelChoice.allCases.map(\.whisperKitVariant) == ["base", "small"])
        #expect(WhisperModelChoice.base.approximateSizeText == "≈145 MB")
        #expect(SpeechRecognitionEngine.onThisMac.displayName == "On this Mac (Whisper)")
    }
}
