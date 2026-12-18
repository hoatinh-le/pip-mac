//
//  LocalProviderSettings.swift
//  Pip
//
//  The local AI server (Ollama / LM Studio, OpenAI-compatible) and whether
//  Pip answers with it instead of Anthropic (M2.3). No key is needed for a
//  server on this Mac. Presets (M2.7) will set useLocalProvider for the user.
//

import Combine
import Foundation
import PipCore

@MainActor
final class LocalProviderSettings: ObservableObject {
    static let shared = LocalProviderSettings()

    enum ConnectionState: Equatable {
        case notTested
        case testing
        case works(modelCount: Int)
        case failed(String)
    }

    private static let baseURLKey = "localProvider.baseURL"
    private static let modelKey = "localProvider.modelID"
    private static let useLocalKey = "localProvider.isActive"

    @Published var baseURL: String {
        didSet {
            userDefaults.set(baseURL, forKey: Self.baseURLKey)
            if oldValue != baseURL { connectionState = .notTested; availableModels = [] }
        }
    }
    @Published var selectedModelID: String {
        didSet { userDefaults.set(selectedModelID, forKey: Self.modelKey) }
    }
    /// True: answers come from the local server. False: Anthropic.
    @Published var useLocalProvider: Bool {
        didSet { userDefaults.set(useLocalProvider, forKey: Self.useLocalKey) }
    }
    @Published private(set) var availableModels: [ProviderModel] = []
    @Published private(set) var connectionState: ConnectionState = .notTested

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.baseURL = userDefaults.string(forKey: Self.baseURLKey) ?? OpenAICompatibleAPI.ollama.baseURL
        self.selectedModelID = userDefaults.string(forKey: Self.modelKey) ?? ""
        self.useLocalProvider = userDefaults.bool(forKey: Self.useLocalKey)
    }

    /// Ready to answer: a server URL and a model are set.
    var isConfigured: Bool {
        OpenAICompatibleAPI.endpoint(baseURL: baseURL, path: "models") != nil && !selectedModelID.isEmpty
    }

    var isOnThisMac: Bool { OpenAICompatibleAPI.isOnThisMac(baseURL: baseURL) }

    func makeClient() -> OpenAICompatibleClient {
        OpenAICompatibleClient(baseURL: baseURL)
    }

    /// GET /models: checks the server is running and fills the model picker.
    func testConnection() async {
        connectionState = .testing
        do {
            let models = try await makeClient().listModels()
            availableModels = models
            connectionState = .works(modelCount: models.count)
            if !models.contains(where: { $0.id == selectedModelID }),
               let preferred = OpenAICompatibleAPI.preferredDefaultModelID(from: models) {
                selectedModelID = preferred
            }
        } catch {
            connectionState = .failed(Self.message(for: PipError.from(error)))
        }
    }

    private static func message(for error: PipError) -> String {
        switch error {
        case .localServerUnreachable: return "Can't reach the server. Is Ollama or LM Studio running?"
        case .keyRejected: return "The server wants a key."
        case .timedOut: return "The server didn't answer in time."
        default: return "Didn't work (\(error.userFacingLine))."
        }
    }
}
