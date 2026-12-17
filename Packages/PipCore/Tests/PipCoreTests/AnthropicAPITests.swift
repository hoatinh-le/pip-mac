import Foundation
import Testing
@testable import PipCore

struct AnthropicAPITests {
    // A dummy key, never a real one.
    private let dummyKey = "sk-ant-api03-DUMMYDUMMYDUMMYDUMMY-test"

    @Test func messagesRequestGoesDirectlyToAnthropicWithTheKeyHeader() throws {
        let pngBytes = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A])
        let request = try AnthropicAPI.makeMessagesRequest(
            apiKey: dummyKey,
            model: "claude-sonnet-4-6",
            systemPrompt: "you're pip",
            history: [ConversationTurn(userText: "hi", assistantText: "hey")],
            images: [LabeledImage(data: pngBytes, label: "screen 1")],
            userText: "what app is this?"
        )
        #expect(request.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "x-api-key") == dummyKey)
        #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")

        let bodyData = try #require(request.httpBody)
        let body = try #require(try JSONSerialization.jsonObject(with: bodyData) as? [String: Any])
        #expect(body["stream"] as? Bool == true)
        #expect(body["model"] as? String == "claude-sonnet-4-6")
        #expect(body["system"] as? String == "you're pip")
        let messages = try #require(body["messages"] as? [[String: Any]])
        #expect(messages.count == 3)
        let lastContent = try #require(messages.last?["content"] as? [[String: Any]])
        let imageSource = try #require(lastContent.first?["source"] as? [String: Any])
        #expect(imageSource["media_type"] as? String == "image/png")
        #expect((lastContent.last?["text"] as? String) == "what app is this?")
    }

    @Test func jpegIsTheDefaultMediaType() {
        #expect(AnthropicAPI.imageMediaType(for: Data([0xFF, 0xD8, 0xFF])) == "image/jpeg")
    }

    @Test func modelListDecodingAndDefaultPick() throws {
        let json = #"{"data":[{"type":"model","id":"claude-opus-9","display_name":"Claude Opus 9","created_at":"2026-11-01T00:00:00Z"},{"type":"model","id":"claude-sonnet-9","display_name":"Claude Sonnet 9","created_at":"2026-10-01T00:00:00Z"},{"type":"model","id":"claude-sonnet-8","display_name":"Claude Sonnet 8","created_at":"2026-01-01T00:00:00Z"}],"has_more":false}"#
        let models = try AnthropicAPI.decodeModels(Data(json.utf8))
        #expect(models.map(\.id) == ["claude-opus-9", "claude-sonnet-9", "claude-sonnet-8"])
        #expect(models.first?.displayName == "Claude Opus 9")
        #expect(AnthropicAPI.preferredDefaultModelID(from: models) == "claude-sonnet-9")
        #expect(AnthropicAPI.preferredDefaultModelID(from: []) == nil)
    }

    @Test func modelsRequestCarriesTheKey() {
        let request = AnthropicAPI.makeModelsRequest(apiKey: dummyKey)
        #expect(request.url?.host == "api.anthropic.com")
        #expect(request.value(forHTTPHeaderField: "x-api-key") == dummyKey)
    }
}
