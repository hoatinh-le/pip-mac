//
//  OpenAICompatibleAPI.swift
//  PipCore
//
//  Requests and stream parsing for servers that speak OpenAI's Chat
//  Completions API: Ollama and LM Studio on this Mac (tested), and in
//  principle OpenAI or OpenRouter with a key (untested). M2.3.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum OpenAICompatibleAPI {
    public struct ServerPreset: Equatable, Sendable, Identifiable {
        public let name: String
        public let baseURL: String
        public var id: String { name }
    }

    public static let ollama = ServerPreset(name: "Ollama", baseURL: "http://localhost:11434/v1")
    public static let lmStudio = ServerPreset(name: "LM Studio", baseURL: "http://localhost:1234/v1")
    public static let presets = [ollama, lmStudio]

    /// "http://localhost:11434/v1/" + "chat/completions", tolerating a missing /v1 or trailing slash.
    public static func endpoint(baseURL: String, path: String) -> URL? {
        var base = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        guard !base.isEmpty, let url = URL(string: base + "/" + path),
              let scheme = url.scheme, scheme == "http" || scheme == "https", url.host != nil else { return nil }
        return url
    }

    /// True for servers on this Mac (nothing leaves the machine).
    public static func isOnThisMac(baseURL: String) -> Bool {
        guard let host = URL(string: baseURL.trimmingCharacters(in: .whitespaces))?.host?.lowercased() else { return false }
        return host == "localhost" || host == "127.0.0.1" || host == "::1" || host == "[::1]"
    }

    public static func makeChatRequest(
        baseURL: String,
        apiKey: String?,
        request: VisionChatRequest
    ) throws -> URLRequest {
        guard let url = endpoint(baseURL: baseURL, path: "chat/completions") else {
            throw PipError.localServerUnreachable
        }
        var messages: [[String: Any]] = [["role": "system", "content": request.systemPrompt]]
        for turn in request.history {
            messages.append(["role": "user", "content": turn.userText])
            messages.append(["role": "assistant", "content": turn.assistantText])
        }
        var content: [[String: Any]] = []
        for image in request.images {
            let mediaType = AnthropicAPI.imageMediaType(for: image.data)
            content.append([
                "type": "image_url",
                "image_url": ["url": "data:\(mediaType);base64,\(image.data.base64EncodedString())"],
            ])
            content.append(["type": "text", "text": image.label])
        }
        content.append(["type": "text", "text": request.userText])
        messages.append(["role": "user", "content": content])

        let body: [String: Any] = [
            "model": request.model,
            "stream": true,
            "max_tokens": request.maxTokens,
            "messages": messages,
        ]
        var urlRequest = authorizedRequest(url: url, apiKey: apiKey)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "content-type")
        urlRequest.httpBody = try JSONSerialization.data(withJSONObject: body)
        return urlRequest
    }

    /// Ollama's native preload: POST /api/generate with just the model name.
    /// Only for an Ollama-looking server (port 11434); nil otherwise.
    public static func makeOllamaPreloadRequest(baseURL: String, modelID: String) -> URLRequest? {
        guard !modelID.isEmpty,
              var components = URLComponents(string: baseURL.trimmingCharacters(in: .whitespacesAndNewlines)),
              components.port == 11434 else { return nil }
        components.path = "/api/generate"
        guard let url = components.url,
              let body = try? JSONSerialization.data(withJSONObject: ["model": modelID, "keep_alive": "30m"]) else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = body
        return request
    }

    public static func makeModelsRequest(baseURL: String, apiKey: String?) throws -> URLRequest {
        guard let url = endpoint(baseURL: baseURL, path: "models") else { throw PipError.localServerUnreachable }
        var urlRequest = authorizedRequest(url: url, apiKey: apiKey)
        urlRequest.httpMethod = "GET"
        urlRequest.timeoutInterval = 5
        return urlRequest
    }

    private static func authorizedRequest(url: URL, apiKey: String?) -> URLRequest {
        var urlRequest = URLRequest(url: url)
        if let apiKey, !apiKey.isEmpty {
            urlRequest.setValue("Bearer " + apiKey.trimmingCharacters(in: .whitespacesAndNewlines), forHTTPHeaderField: "authorization")
        }
        return urlRequest
    }

    public static func decodeModels(_ data: Data) throws -> [ProviderModel] {
        struct ModelList: Decodable {
            struct Entry: Decodable { let id: String }
            let data: [Entry]
        }
        return try JSONDecoder().decode(ModelList.self, from: data).data
            .map { ProviderModel(id: $0.id, displayName: $0.id) }
    }

    /// Prefers a model that can see (Pip always sends a screenshot), and among
    /// those an "instruct" one: thinking variants (e.g. plain qwen3-vl:8b in
    /// Ollama) think for 30-60 s before answering, which is too slow to talk.
    public static func preferredDefaultModelID(from models: [ProviderModel]) -> String? {
        let visionFamilies = ["qwen3-vl", "qwen2.5vl", "qwen2.5-vl", "gemma3", "llava", "vision", "-vl"]
        let visionModels = models.filter { model in visionFamilies.contains { model.id.lowercased().contains($0) } }
        return visionModels.first(where: { $0.id.lowercased().contains("instruct") })?.id
            ?? visionModels.first?.id
            ?? models.first?.id
    }
}

/// Events from an OpenAI-style "data: {...}" stream.
public enum OpenAIStreamEvent: Equatable, Sendable {
    case textDelta(String)
    case done
    case error(PipError)
}

public struct OpenAIStreamParser: Sendable {
    public init() {}

    public mutating func consume(line rawLine: String) -> OpenAIStreamEvent? {
        var line = Substring(rawLine)
        if line.hasSuffix("\r") { line = line.dropLast() }
        guard line.hasPrefix("data:") else { return nil }
        var payload = line.dropFirst("data:".count)
        if payload.first == " " { payload = payload.dropFirst() }
        if payload == "[DONE]" { return .done }

        guard let payloadData = String(payload).data(using: .utf8),
              let chunk = try? JSONDecoder().decode(RawChunk.self, from: payloadData) else {
            return nil
        }
        if let errorBody = chunk.error {
            return .error(errorBody.message?.lowercased().contains("not found") == true ? .localModelMissing : .unexpected(statusCode: nil))
        }
        guard let text = chunk.choices?.first?.delta?.content, !text.isEmpty else { return nil }
        return .textDelta(text)
    }

    public static func parse(_ streamText: String) -> [OpenAIStreamEvent] {
        var parser = OpenAIStreamParser()
        return streamText
            .split(separator: "\n", omittingEmptySubsequences: false)
            .compactMap { parser.consume(line: String($0)) }
    }

    private struct RawChunk: Decodable {
        struct Choice: Decodable {
            struct Delta: Decodable { let content: String? }
            let delta: Delta?
        }
        struct ErrorBody: Decodable { let message: String? }
        let choices: [Choice]?
        let error: ErrorBody?
    }
}

/// Strips a reasoning model's <think>…</think> block so it is never spoken.
public enum ThinkingFilter {
    public static func visibleText(_ text: String) -> String {
        guard let openRange = text.range(of: "<think>") else { return text }
        guard let closeRange = text.range(of: "</think>", range: openRange.upperBound..<text.endIndex) else {
            return String(text[..<openRange.lowerBound])
        }
        let remainder = String(text[closeRange.upperBound...])
        return (String(text[..<openRange.lowerBound]) + visibleText(remainder)).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
