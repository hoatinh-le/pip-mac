import Foundation
import Testing
@testable import PipCore

struct ModelCatalogTests {

    @Test func bundledCatalogLoadsAndEveryModelHasAPrice() {
        let catalog = ModelCatalog.bundled
        #expect(catalog.entries.count >= 5)
        for entry in catalog.entries {
            #expect(entry.inputUSDPerMTok >= 0 && entry.outputUSDPerMTok >= 0, "\(entry.family) has no price")
            #expect(!entry.family.isEmpty)
        }
        // Every cloud model costs something; every local one is free.
        #expect(catalog.entries.filter { $0.provider == .anthropic }.allSatisfy { !$0.isFree })
        #expect(catalog.entries.filter { $0.provider == .openAICompatible }.allSatisfy { $0.isFree })
    }

    @Test func longestMatchWins() throws {
        let catalog = ModelCatalog.bundled
        #expect(catalog.capabilities(provider: .anthropic, modelID: "claude-sonnet-4-6")?.family == "Claude Sonnet")
        #expect(catalog.capabilities(provider: .anthropic, modelID: "claude-opus-4-7")?.family == "Claude Opus")
        #expect(catalog.capabilities(provider: .anthropic, modelID: "claude-something-new")?.family == "Claude")
        #expect(catalog.capabilities(provider: .openAICompatible, modelID: "qwen3-vl:8b")?.coordinateConvention == .normalized1000)
        let unknownLocal = try #require(catalog.capabilities(provider: .openAICompatible, modelID: "my-own-model"))
        #expect(unknownLocal.isFree && unknownLocal.coordinateConvention == .screenshotPixels)
    }

    @Test func costEstimate() throws {
        let sonnet = try #require(ModelCatalog.bundled.capabilities(provider: .anthropic, modelID: "claude-sonnet-4-6"))
        // A screenshot question: ~2,000 tokens in, ~100 out ≈ 0.75¢.
        #expect(abs(sonnet.estimatedCents(inputTokens: 2_000, outputTokens: 100) - 0.75) < 0.001)
    }

    @Test func normalizedCoordinatesBecomePixels() {
        let point = CoordinateConvention.normalized1000.screenshotPixelPoint(x: 500, y: 250, imageWidth: 1280, imageHeight: 800)
        #expect(point.x == 640 && point.y == 200)
        let same = CoordinateConvention.screenshotPixels.screenshotPixelPoint(x: 12, y: 34, imageWidth: 1280, imageHeight: 800)
        #expect(same.x == 12 && same.y == 34)
    }
}
