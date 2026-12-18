//
//  OpenAICompatibleClient.swift
//  PipCore
//
//  Networking for OpenAICompatibleAPI (macOS only, like AnthropicClient).
//  Local models can take a while to load the first time, so the idle
//  timeout is longer than for the cloud.
//

#if canImport(Darwin)
import Foundation

public final class OpenAICompatibleClient: VisionChatProvider {
    public static let sharedSession: URLSession = {
        let configuration = URLSessionConfiguration.default
        // A cold local model may need ~30 s before the first token.
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 300
        configuration.waitsForConnectivity = false
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        return URLSession(configuration: configuration)
    }()

    public let kind: ProviderKind = .openAICompatible
    private let baseURL: String
    private let apiKey: String?
    private let session: URLSession

    public init(baseURL: String, apiKey: String? = nil, session: URLSession = OpenAICompatibleClient.sharedSession) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.session = session
    }

    /// Asks Ollama to load the model now (it takes ~15 s from cold), while the
    /// user is still talking, and keep it loaded for 30 minutes. Other servers
    /// ignore this; it never throws.
    public func warmUp(modelID: String) {
        guard let request = OpenAICompatibleAPI.makeOllamaPreloadRequest(baseURL: baseURL, modelID: modelID) else { return }
        session.dataTask(with: request) { _, _, _ in }.resume()
    }

    public func listModels() async throws -> [ProviderModel] {
        do {
            let (data, response) = try await session.data(for: OpenAICompatibleAPI.makeModelsRequest(baseURL: baseURL, apiKey: apiKey))
            try Self.check(response)
            return try OpenAICompatibleAPI.decodeModels(data)
        } catch {
            throw Self.mapError(error)
        }
    }

    public func streamReply(
        _ request: VisionChatRequest,
        onTextChunk: @Sendable (String) async -> Void
    ) async throws -> String {
        do {
            let urlRequest = try OpenAICompatibleAPI.makeChatRequest(baseURL: baseURL, apiKey: apiKey, request: request)
            let (byteStream, response) = try await session.bytes(for: urlRequest)
            try Self.check(response)
            var parser = OpenAIStreamParser()
            var accumulatedText = ""
            for try await line in byteStream.lines {
                try Task.checkCancellation()
                guard let event = parser.consume(line: line) else { continue }
                switch event {
                case .textDelta(let chunk):
                    accumulatedText += chunk
                    await onTextChunk(ThinkingFilter.visibleText(accumulatedText))
                case .done:
                    return ThinkingFilter.visibleText(accumulatedText)
                case .error(let streamError):
                    throw streamError
                }
            }
            return ThinkingFilter.visibleText(accumulatedText)
        } catch {
            throw Self.mapError(error)
        }
    }

    private static func check(_ response: URLResponse) throws {
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
        if statusCode == 404 { throw PipError.localModelMissing }
        if let statusError = PipError.fromHTTPStatus(statusCode) { throw statusError }
    }

    /// A refused connection to a local server means "not running", not "no internet".
    private static func mapError(_ error: Error) -> Error {
        if error is CancellationError { return error }
        if let pipError = error as? PipError { return pipError }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .cancelled: return CancellationError()
            case .cannotConnectToHost, .cannotFindHost, .networkConnectionLost, .badURL, .unsupportedURL:
                return PipError.localServerUnreachable
            default: break
            }
        }
        return PipError.from(error)
    }
}
#endif
