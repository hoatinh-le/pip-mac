//
//  VisionChatProvider.swift
//  PipCore
//
//  One interface for every "screenshot + question -> streamed answer" vendor
//  (M2.1, plan §2.2). Anthropic and OpenAI-compatible servers (Ollama,
//  LM Studio, OpenRouter...) implement it; CompanionManager only talks to
//  this protocol. Speech in/out have their own seams in the app
//  (BuddyTranscriptionProvider, SpeechEngine).
//

import Foundation

/// Which family of API a provider speaks.
public enum ProviderKind: String, Codable, CaseIterable, Sendable {
    case anthropic
    case openAICompatible
}

/// Everything a provider needs for one answer.
public struct VisionChatRequest: Sendable {
    public var model: String
    public var systemPrompt: String
    public var history: [ConversationTurn]
    public var images: [LabeledImage]
    public var userText: String
    public var maxTokens: Int

    public init(
        model: String,
        systemPrompt: String,
        history: [ConversationTurn],
        images: [LabeledImage],
        userText: String,
        maxTokens: Int = 1024
    ) {
        self.model = model
        self.systemPrompt = systemPrompt
        self.history = history
        self.images = images
        self.userText = userText
        self.maxTokens = maxTokens
    }
}

/// A model a provider offers, as listed by its /models endpoint.
public struct ProviderModel: Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let displayName: String

    public init(id: String, displayName: String) {
        self.id = id
        self.displayName = displayName
    }
}

public protocol VisionChatProvider: Sendable {
    var kind: ProviderKind { get }

    /// Streams the answer. onTextChunk gets the text so far; returns the full text.
    /// Errors are PipError (or CancellationError).
    func streamReply(
        _ request: VisionChatRequest,
        onTextChunk: @Sendable (String) async -> Void
    ) async throws -> String

    /// The models this provider can use. Doubles as the connection/key test.
    func listModels() async throws -> [ProviderModel]
}

#if canImport(Darwin)
extension AnthropicClient: VisionChatProvider {
    public var kind: ProviderKind { .anthropic }

    public func streamReply(
        _ request: VisionChatRequest,
        onTextChunk: @Sendable (String) async -> Void
    ) async throws -> String {
        try await streamMessage(
            model: request.model,
            systemPrompt: request.systemPrompt,
            history: request.history,
            images: request.images,
            userText: request.userText,
            onTextChunk: onTextChunk
        )
    }

    public func listModels() async throws -> [ProviderModel] {
        try await listAnthropicModels().map { ProviderModel(id: $0.id, displayName: $0.displayName) }
    }
}
#endif
