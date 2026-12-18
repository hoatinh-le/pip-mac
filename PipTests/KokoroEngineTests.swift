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
}
