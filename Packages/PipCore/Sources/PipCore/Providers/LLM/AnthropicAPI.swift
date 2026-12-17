//
//  AnthropicAPI.swift
//  PipCore
//
//  Direct calls to Anthropic with the user's own key (BYOK). Replaces the
//  upstream Cloudflare Worker's /chat route (M1.3). The key goes only into the
//  x-api-key header of requests to api.anthropic.com and is never logged.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct LabeledImage: Sendable {
    public let data: Data
    public let label: String

    public init(data: Data, label: String) {
        self.data = data
        self.label = label
    }
}

public struct ConversationTurn: Sendable, Equatable {
    public let userText: String
    public let assistantText: String

    public init(userText: String, assistantText: String) {
        self.userText = userText
        self.assistantText = assistantText
    }
}

public struct AnthropicModel: Equatable, Sendable, Decodable, Identifiable {
    public let id: String
    public let displayName: String

    public init(id: String, displayName: String) {
        self.id = id
        self.displayName = displayName
    }

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
    }
}

public enum AnthropicAPI {
    public static let baseURL = URL(string: "https://api.anthropic.com")!
    public static let messagesURL = URL(string: "https://api.anthropic.com/v1/messages")!
    public static let modelsURL = URL(string: "https://api.anthropic.com/v1/models?limit=100")!
    public static let apiVersion = "2023-06-01"
    /// Used until the model list has been loaded with the user's key.
    public static let fallbackModelID = "claude-sonnet-4-6"

    public static func makeMessagesRequest(
        apiKey: String,
        model: String,
        systemPrompt: String,
        history: [ConversationTurn],
        images: [LabeledImage],
        userText: String,
        maxTokens: Int = 1024
    ) throws -> URLRequest {
        var messages: [[String: Any]] = []
        for turn in history {
            messages.append(["role": "user", "content": turn.userText])
            messages.append(["role": "assistant", "content": turn.assistantText])
        }

        var contentBlocks: [[String: Any]] = []
        for image in images {
            contentBlocks.append([
                "type": "image",
                "source": [
                    "type": "base64",
                    "media_type": imageMediaType(for: image.data),
                    "data": image.data.base64EncodedString(),
                ] as [String: Any],
            ])
            contentBlocks.append(["type": "text", "text": image.label])
        }
        contentBlocks.append(["type": "text", "text": userText])
        messages.append(["role": "user", "content": contentBlocks])

        let body: [String: Any] = [
            "model": model,
            "max_tokens": maxTokens,
            "stream": true,
            "system": systemPrompt,
            "messages": messages,
        ]

        var request = makeAuthorizedRequest(url: messagesURL, apiKey: apiKey)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    public static func makeModelsRequest(apiKey: String) -> URLRequest {
        var request = makeAuthorizedRequest(url: modelsURL, apiKey: apiKey)
        request.httpMethod = "GET"
        return request
    }

    private static func makeAuthorizedRequest(url: URL, apiKey: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.setValue(apiKey.trimmingCharacters(in: .whitespacesAndNewlines), forHTTPHeaderField: "x-api-key")
        request.setValue(apiVersion, forHTTPHeaderField: "anthropic-version")
        return request
    }

    public static func decodeModels(_ responseData: Data) throws -> [AnthropicModel] {
        struct ModelList: Decodable { let data: [AnthropicModel] }
        return try JSONDecoder().decode(ModelList.self, from: responseData).data
    }

    /// The API lists the newest models first; pick the newest Sonnet.
    public static func preferredDefaultModelID(from models: [AnthropicModel]) -> String? {
        models.first(where: { $0.id.contains("sonnet") })?.id ?? models.first?.id
    }

    /// Screenshots are JPEG; pasted images may be PNG. The API rejects a wrong media_type.
    public static func imageMediaType(for imageData: Data) -> String {
        let pngSignature: [UInt8] = [0x89, 0x50, 0x4E, 0x47]
        return imageData.prefix(4).elementsEqual(pngSignature) ? "image/png" : "image/jpeg"
    }
}
