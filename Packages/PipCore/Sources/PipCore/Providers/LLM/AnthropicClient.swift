//
//  AnthropicClient.swift
//  PipCore
//
//  Networking for AnthropicAPI: streaming replies, model list, key test.
//  macOS only (it uses URLSession's async byte stream).
//

#if canImport(Darwin)
import Foundation

public final class AnthropicClient: Sendable {
    /// One long-lived session so TLS session tickets are reused between questions.
    /// timeoutIntervalForRequest is the idle timeout: 20 s without any data -> "that took too long".
    public static let sharedSession: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 180
        configuration.waitsForConnectivity = false
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        return URLSession(configuration: configuration)
    }()

    private let apiKey: String
    private let session: URLSession

    public init(apiKey: String, session: URLSession = AnthropicClient.sharedSession) {
        self.apiKey = apiKey
        self.session = session
    }

    /// Opens the TLS connection to api.anthropic.com early (e.g. when the
    /// push-to-talk key goes down) so the real request starts faster. No key is sent.
    public static func warmUpConnection(session: URLSession = AnthropicClient.sharedSession) {
        var warmupRequest = URLRequest(url: AnthropicAPI.baseURL)
        warmupRequest.httpMethod = "HEAD"
        warmupRequest.timeoutInterval = 10
        session.dataTask(with: warmupRequest) { _, _, _ in }.resume()
    }

    /// Lists the models this key can use. Also serves as the key test.
    public func listAnthropicModels() async throws -> [AnthropicModel] {
        do {
            let (responseData, response) = try await session.data(for: AnthropicAPI.makeModelsRequest(apiKey: apiKey))
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            if let statusError = PipError.fromHTTPStatus(statusCode) { throw statusError }
            return try AnthropicAPI.decodeModels(responseData)
        } catch {
            throw Self.mapError(error)
        }
    }

    /// Streams a reply. Calls onTextChunk with the text so far; returns the full text.
    public func streamMessage(
        model: String,
        systemPrompt: String,
        history: [ConversationTurn],
        images: [LabeledImage],
        userText: String,
        onTextChunk: @Sendable (String) async -> Void
    ) async throws -> String {
        do {
            let request = try AnthropicAPI.makeMessagesRequest(
                apiKey: apiKey,
                model: model,
                systemPrompt: systemPrompt,
                history: history,
                images: images,
                userText: userText
            )
            let (byteStream, response) = try await session.bytes(for: request)
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            if let statusError = PipError.fromHTTPStatus(statusCode) { throw statusError }

            var parser = SSEParser()
            var accumulatedText = ""
            for try await line in byteStream.lines {
                try Task.checkCancellation()
                guard let event = parser.consume(line: line) else { continue }
                switch event {
                case .textDelta(let textChunk):
                    accumulatedText += textChunk
                    await onTextChunk(accumulatedText)
                case .messageStop:
                    return accumulatedText
                case .error(let streamError):
                    throw streamError
                }
            }
            return accumulatedText
        } catch {
            throw Self.mapError(error)
        }
    }

    /// Keeps cancellation as cancellation; everything else becomes a PipError.
    private static func mapError(_ error: Error) -> Error {
        if error is CancellationError { return error }
        if let urlError = error as? URLError, urlError.code == .cancelled { return CancellationError() }
        return PipError.from(error)
    }
}
#endif
