//
//  LocalProviderE2ETests.swift
//  PipTests
//
//  End-to-end check of the local provider against a running Ollama with a
//  vision model (M2.3). Opt-in, since CI has no Ollama:
//
//      TEST_RUNNER_PIP_LOCAL_E2E=qwen3-vl:8b xcodebuild test -scheme Pip \
//          -only-testing:PipTests/LocalProviderE2ETests
//

import AppKit
import Foundation
import PipCore
import Testing
@testable import Pip

struct LocalProviderE2ETests {

    @Test func ollamaDescribesAnImage() async throws {
        guard let modelID = ProcessInfo.processInfo.environment["PIP_LOCAL_E2E"] else { return }
        let client = OpenAICompatibleClient(baseURL: OpenAICompatibleAPI.ollama.baseURL)
        let models = try await client.listModels()
        #expect(models.contains { $0.id == modelID })

        // A white image with a big red "STOP" so the answer is checkable.
        let image = NSImage(size: NSSize(width: 640, height: 360), flipped: false) { rect in
            NSColor.white.setFill(); rect.fill()
            ("STOP" as NSString).draw(at: NSPoint(x: 20, y: 10), withAttributes: [
                .font: NSFont.boldSystemFont(ofSize: 120), .foregroundColor: NSColor.red,
            ])
            return true
        }
        let tiff = try #require(image.tiffRepresentation)
        let jpeg = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .jpeg, properties: [.compressionFactor: 0.8]))

        let start = Date()
        let firstChunkTime = FirstChunkClock()
        let answer = try await client.streamReply(
            VisionChatRequest(
                model: modelID,
                systemPrompt: try PromptBuilder.voiceSystemPrompt(screenCount: 1),
                history: [],
                images: [LabeledImage(data: jpeg, label: "screen 1 (image dimensions: 640x360 pixels)")],
                userText: "what word is on my screen? point at it."
            ),
            onTextChunk: { _ in await firstChunkTime.mark(since: start) }
        )
        print("LOCAL first chunk s:", await firstChunkTime.seconds ?? -1, "total s:", Date().timeIntervalSince(start))
        print("LOCAL answer:", answer)
        #expect(answer.lowercased().contains("stop"))
    }
}

private actor FirstChunkClock {
    private(set) var seconds: Double?
    func mark(since start: Date) { if seconds == nil { seconds = Date().timeIntervalSince(start) } }
}
