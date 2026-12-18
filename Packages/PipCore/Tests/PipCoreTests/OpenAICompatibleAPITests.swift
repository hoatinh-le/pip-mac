import Foundation
import Testing
@testable import PipCore

struct OpenAICompatibleAPITests {

    private func fixture(_ name: String) throws -> String {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "txt", subdirectory: "Fixtures"))
        return try String(contentsOf: url, encoding: .utf8)
    }

    @Test func parsesARecordedOllamaStream() throws {
        let events = OpenAIStreamParser.parse(try fixture("openai-stream"))
        #expect(events == [.textDelta("That's "), .textDelta("Xcode."), .done])
    }

    @Test func errorChunks() {
        var parser = OpenAIStreamParser()
        #expect(parser.consume(line: #"data: {"error":{"message":"model 'x' not found"}}"#) == .error(.localModelMissing))
        #expect(parser.consume(line: ": keep-alive") == nil)
    }

    @Test func endpointsAndPresets() {
        #expect(OpenAICompatibleAPI.endpoint(baseURL: "http://localhost:11434/v1/", path: "models")?.absoluteString == "http://localhost:11434/v1/models")
        #expect(OpenAICompatibleAPI.endpoint(baseURL: "  ", path: "models") == nil)
        #expect(OpenAICompatibleAPI.endpoint(baseURL: "ftp://x", path: "models") == nil)
        #expect(OpenAICompatibleAPI.isOnThisMac(baseURL: OpenAICompatibleAPI.ollama.baseURL))
        #expect(OpenAICompatibleAPI.isOnThisMac(baseURL: "http://127.0.0.1:1234/v1"))
        #expect(!OpenAICompatibleAPI.isOnThisMac(baseURL: "https://openrouter.ai/api/v1"))
    }

    @Test func chatRequestCarriesImageAndHistory() throws {
        let request = VisionChatRequest(
            model: "qwen3-vl:8b", systemPrompt: "be brief",
            history: [ConversationTurn(userText: "hi", assistantText: "hello")],
            images: [LabeledImage(data: Data([0xFF, 0xD8, 0xFF]), label: "screen 1")],
            userText: "what app is this?")
        let urlRequest = try OpenAICompatibleAPI.makeChatRequest(baseURL: "http://localhost:11434/v1", apiKey: nil, request: request)
        #expect(urlRequest.url?.absoluteString == "http://localhost:11434/v1/chat/completions")
        #expect(urlRequest.value(forHTTPHeaderField: "authorization") == nil)
        let httpBody = try #require(urlRequest.httpBody)
        let body = try #require(try JSONSerialization.jsonObject(with: httpBody) as? [String: Any])
        #expect(body["stream"] as? Bool == true)
        let messages = try #require(body["messages"] as? [[String: Any]])
        #expect(messages.map { $0["role"] as? String } == ["system", "user", "assistant", "user"])
        let content = try #require(messages.last?["content"] as? [[String: Any]])
        let imageURL = try #require((content.first?["image_url"] as? [String: Any])?["url"] as? String)
        #expect(imageURL.hasPrefix("data:image/jpeg;base64,"))
        #expect(content.last?["text"] as? String == "what app is this?")

        let withKey = try OpenAICompatibleAPI.makeChatRequest(baseURL: "https://example.com/v1", apiKey: "dummy-key", request: request)
        #expect(withKey.value(forHTTPHeaderField: "authorization") == "Bearer dummy-key")
    }

    @Test func modelsAndDefaultPrefersVision() throws {
        let data = Data(#"{"object":"list","data":[{"id":"llama3.2:3b"},{"id":"qwen3-vl:8b"}]}"#.utf8)
        let models = try OpenAICompatibleAPI.decodeModels(data)
        #expect(models.map(\.id) == ["llama3.2:3b", "qwen3-vl:8b"])
        #expect(OpenAICompatibleAPI.preferredDefaultModelID(from: models) == "qwen3-vl:8b")
        let withInstruct = models + [ProviderModel(id: "qwen3-vl:8b-instruct", displayName: "qwen3-vl:8b-instruct")]
        #expect(OpenAICompatibleAPI.preferredDefaultModelID(from: withInstruct) == "qwen3-vl:8b-instruct")
    }

    @Test func ollamaPreloadOnlyForOllama() {
        let request = OpenAICompatibleAPI.makeOllamaPreloadRequest(baseURL: "http://localhost:11434/v1", modelID: "qwen3-vl:8b-instruct")
        #expect(request?.url?.absoluteString == "http://localhost:11434/api/generate")
        #expect(OpenAICompatibleAPI.makeOllamaPreloadRequest(baseURL: "http://localhost:1234/v1", modelID: "x") == nil)
        #expect(OpenAICompatibleAPI.makeOllamaPreloadRequest(baseURL: "http://localhost:11434/v1", modelID: "") == nil)
    }

    @Test func thinkingIsNeverSpoken() {
        #expect(ThinkingFilter.visibleText("<think>hmm</think>That's Xcode.") == "That's Xcode.")
        #expect(ThinkingFilter.visibleText("<think>still thinking") == "")
        #expect(ThinkingFilter.visibleText("plain") == "plain")
    }

    @Test func localErrorLines() {
        #expect(PipError.localServerUnreachable.userFacingLine == "can't reach your local ai. is it running?")
        #expect(PipError.localModelMissing.userFacingLine == "that model isn't on this mac, check settings")
    }
}
