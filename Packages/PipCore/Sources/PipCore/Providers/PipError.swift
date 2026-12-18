//
//  PipError.swift
//  PipCore
//
//  Every failure Pip can tell the user about, with the short line it shows in
//  a bubble and speaks. Never mentions anyone's credits: it's the user's key.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum PipError: Error, Equatable, Sendable {
    /// No Anthropic key saved yet.
    case missingKey
    /// Anthropic rejected the key (HTTP 401/403).
    case keyRejected
    /// Anthropic is overloaded or rate-limiting (HTTP 429/529/5xx).
    case providerBusy
    /// The Mac is offline or api.anthropic.com can't be reached.
    case offline
    /// No data arrived for 20 seconds.
    case timedOut
    /// The local AI server (Ollama / LM Studio) is not running or not reachable.
    case localServerUnreachable
    /// The chosen local model is not installed on the server.
    case localModelMissing
    /// Anything else (e.g. HTTP 400).
    case unexpected(statusCode: Int?)

    /// The line shown in the bubble and spoken aloud.
    public var userFacingLine: String {
        switch self {
        case .missingKey: return "add a key in settings first!"
        case .keyRejected: return "that key was rejected, check settings"
        case .providerBusy: return "anthropic is busy, try again"
        case .offline: return "no internet?"
        case .timedOut: return "that took too long"
        case .localServerUnreachable: return "can't reach your local ai. is it running?"
        case .localModelMissing: return "that model isn't on this mac, check settings"
        case .unexpected: return "something went wrong, try again"
        }
    }

    /// Real failures get the red bubble; the missing-key hint is a normal one.
    public var isShownAsError: Bool {
        self != .missingKey
    }

    /// Maps an HTTP status code. Returns nil for success (2xx).
    public static func fromHTTPStatus(_ statusCode: Int) -> PipError? {
        switch statusCode {
        case 200..<300: return nil
        case 401, 403: return .keyRejected
        case 408: return .timedOut
        case 429, 500...599: return .providerBusy
        default: return .unexpected(statusCode: statusCode)
        }
    }

    /// Maps the "type" of an error event inside a streamed reply.
    public static func fromAnthropicErrorType(_ errorType: String?) -> PipError {
        switch errorType {
        case "authentication_error", "permission_error": return .keyRejected
        case "overloaded_error", "rate_limit_error", "api_error": return .providerBusy
        case "timeout_error": return .timedOut
        default: return .unexpected(statusCode: nil)
        }
    }

    /// Maps a networking error.
    public static func fromURLErrorCode(_ code: URLError.Code) -> PipError {
        switch code {
        case .timedOut:
            return .timedOut
        case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost,
             .dnsLookupFailed, .dataNotAllowed, .internationalRoamingOff, .secureConnectionFailed:
            return .offline
        default:
            return .unexpected(statusCode: nil)
        }
    }

    /// Best-effort mapping of any error thrown while asking the provider.
    public static func from(_ error: Error) -> PipError {
        if let pipError = error as? PipError { return pipError }
        if let urlError = error as? URLError { return fromURLErrorCode(urlError.code) }
        return .unexpected(statusCode: nil)
    }
}
