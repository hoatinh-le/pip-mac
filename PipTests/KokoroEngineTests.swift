//
//  KokoroEngineTests.swift
//  PipTests
//
//  End-to-end check of the Kokoro engine with the real model (muted). Needs
//  the model downloaded (Settings › Voice › Download), so it only runs when
//  PIP_KOKORO_E2E is set:
//
//      TEST_RUNNER_PIP_KOKORO_E2E=1 xcodebuild test -scheme Pip \
//          -only-testing:PipTests/KokoroEngineTests
//

import Foundation
import PipCore
import Testing
@testable import Pip

@MainActor
struct KokoroEngineTests {

    @Test func speaksWithTheDownloadedModel() async throws {
        guard ProcessInfo.processInfo.environment["PIP_KOKORO_E2E"] != nil else { return }
        let installer = KokoroModelInstaller()
        #expect(installer.isInstalled)

        let loadStart = Date()
        _ = try await installer.loadedManagerLoadingIfNeeded()
        print("KOKORO load+warm-up seconds:", Date().timeIntervalSince(loadStart))

        let engine = KokoroSpeechEngine(installer: installer, isMuted: true)
        let speakStart = Date()
        try await engine.speak("That's Xcode, Apple's app for building Mac apps. The run button is at the top left.")
        print("KOKORO first audio after seconds:", Date().timeIntervalSince(speakStart))
        #expect(engine.isPlaying)
        engine.stop()
        #expect(!engine.isPlaying)
    }

    /// M2.5: sentences queued while earlier ones play are spoken back to
    /// back, and stop() clears everything at once (barge-in).
    @Test func queuedSentencesPlayBackToBack() async throws {
        guard ProcessInfo.processInfo.environment["PIP_KOKORO_E2E"] != nil else { return }
        let installer = KokoroModelInstaller()
        _ = try await installer.loadedManagerLoadingIfNeeded()
        let engine = KokoroSpeechEngine(installer: installer, isMuted: true)

        var splitter = SentenceSplitter()
        let answer = "That's Xcode. The run button is at the top left. Press it to build and run. [POINT:40,30:run button]"
        var sentences: [String] = []
        for end in stride(from: 4, through: answer.count, by: 4) {
            sentences += splitter.newSentences(in: String(answer.prefix(end)))
        }
        sentences.append(splitter.remainder(of: "That's Xcode. The run button is at the top left. Press it to build and run."))
        #expect(sentences.filter { !$0.isEmpty } == ["That's Xcode.", "The run button is at the top left.", "Press it to build and run."])

        let start = Date()
        var startedSentences: [Int] = []
        try await engine.enqueue(sentences[0], onStart: { startedSentences.append(0) })
        print("KOKORO first sentence ready after seconds:", Date().timeIntervalSince(start))
        for (offset, sentence) in sentences.dropFirst().enumerated() where !sentence.isEmpty {
            try await engine.enqueue(sentence, onStart: { startedSentences.append(offset + 1) })
            #expect(engine.isPlaying)
        }
        print("KOKORO all sentences queued after seconds:", Date().timeIntervalSince(start))
        // M3.3: the first sentence starts at once; the others when it has played.
        #expect(startedSentences.first == 0)
        try await Task.sleep(nanoseconds: 6_000_000_000)
        #expect(startedSentences == [0, 1, 2])
        print("KOKORO sentence starts:", startedSentences)
        // (all three sentences have played by now)
        engine.stop()
        #expect(!engine.isPlaying)
    }
}

