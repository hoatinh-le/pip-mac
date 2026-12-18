//
//  ModelCatalog.swift
//  PipCore
//
//  What Pip knows about each model family (M2.1): price for the cost
//  estimate, whether it sees images, and how it writes [POINT:x,y]
//  coordinates. Data lives in Resources/catalog/models.json so prices can be
//  updated in a one-line PR.
//

import Foundation

/// How a model writes pointing coordinates.
public enum CoordinateConvention: String, Codable, Sendable {
    /// Pixels of the screenshot it was sent (Claude).
    case screenshotPixels
    /// 0...1000 relative to the image, whatever its size (Qwen3-VL).
    case normalized1000

    /// Converts a model coordinate into screenshot pixels.
    public func screenshotPixelPoint(x: Double, y: Double, imageWidth: Double, imageHeight: Double) -> (x: Double, y: Double) {
        switch self {
        case .screenshotPixels:
            return (x, y)
        case .normalized1000:
            return (x / 1000 * imageWidth, y / 1000 * imageHeight)
        }
    }
}

public struct ModelCapabilities: Codable, Equatable, Sendable {
    public let match: String
    public let provider: ProviderKind
    public let family: String
    public let inputUSDPerMTok: Double
    public let outputUSDPerMTok: Double
    public let vision: Bool
    public let coordinateConvention: CoordinateConvention

    public var isFree: Bool { inputUSDPerMTok == 0 && outputUSDPerMTok == 0 }

    /// Estimated cost of one answer in US cents.
    public func estimatedCents(inputTokens: Int, outputTokens: Int) -> Double {
        (Double(inputTokens) * inputUSDPerMTok + Double(outputTokens) * outputUSDPerMTok) / 1_000_000 * 100
    }
}

public struct ModelCatalog: Sendable {
    public let entries: [ModelCapabilities]

    public init(entries: [ModelCapabilities]) {
        self.entries = entries
    }

    /// The catalog shipped inside PipCore.
    public static let bundled: ModelCatalog = {
        guard let url = Bundle.module.url(forResource: "models", withExtension: "json", subdirectory: "catalog"),
              let data = try? Data(contentsOf: url),
              let catalog = try? ModelCatalog.decode(data) else {
            return ModelCatalog(entries: [])
        }
        return catalog
    }()

    public static func decode(_ data: Data) throws -> ModelCatalog {
        struct File: Decodable { let models: [ModelCapabilities] }
        return ModelCatalog(entries: try JSONDecoder().decode(File.self, from: data).models)
    }

    /// The entry with the longest 'match' contained in the model id, for this provider.
    public func capabilities(provider: ProviderKind, modelID: String) -> ModelCapabilities? {
        let lowercasedID = modelID.lowercased()
        return entries
            .filter { $0.provider == provider && (lowercasedID.contains($0.match.lowercased()) || $0.match.isEmpty) }
            .max { $0.match.count < $1.match.count }
    }
}
