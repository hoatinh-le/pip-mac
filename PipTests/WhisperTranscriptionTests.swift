//
//  WhisperTranscriptionTests.swift
//  PipTests
//
//  Opt-in end-to-end Whisper check on Fixtures/hello.wav (M2.4). Needs the
//  base model already in ~/Library/Application Support/Pip/WhisperModels
//  (Settings › Voice › Download), so CI skips it:
//
//      TEST_RUNNER_PIP_WHISPER_E2E=1 xcodebuild test -scheme Pip \
//          -only-testing:PipTests/WhisperTranscriptionTests
//

import Foundation
import Testing
@testable import Pip

struct WhisperTranscriptionTests {

    @Test @MainActor func transcribesHelloFixture() async throws {
        guard ProcessInfo.processInfo.environment["PIP_WHISPER_E2E"] != nil else { return }
        let fixture = try #require(Bundle(for: FixtureBundleToken.self).url(forResource: "hello", withExtension: "wav"))
        let settings = SpeechRecognitionSettings.shared
        #expect(settings.isModelInstalled)
        let start = Date()
        let transcript = try await settings.transcribeFile(at: fixture).lowercased()
        print("WHISPER", Date().timeIntervalSince(start), transcript)
        #expect(transcript.contains("hello"))
        #expect(transcript.contains("what app is this"))
    }

    @Test func pcm16BecomesFloatSamples() {
        var data = Data()
        for value: Int16 in [0, 16384, -32768] {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        #expect(WhisperKitTranscriptionProvider.floatSamples(fromPCM16: data) == [0, 0.5, -1])
    }
}

private final class FixtureBundleToken {}
