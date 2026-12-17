//
//  SSEParser.swift
//  PipCore
//
//  Turns the lines of Anthropic's server-sent-event stream into the few
//  events Pip cares about. Each event's JSON is on a single "data:" line, so
//  the parser works line by line (blank separator lines are not needed).
//

import Foundation

public enum AnthropicStreamEvent: Equatable, Sendable {
    /// A piece of reply text.
    case textDelta(String)
    /// The reply is complete. stopReason is e.g. "end_turn" or "max_tokens".
    case messageStop(stopReason: String?)
    /// Anthropic reported an error in the middle of the stream.
    case error(PipError)
}

public struct SSEParser: Sendable {
    private var pendingStopReason: String?

    public init() {}

    /// Feed one line; returns an event when the line completes one.
    public mutating func consume(line rawLine: String) -> AnthropicStreamEvent? {
        var line = Substring(rawLine)
        if line.hasSuffix("\r") { line = line.dropLast() }
        guard line.hasPrefix("data:") else { return nil }
        var payload = line.dropFirst("data:".count)
        if payload.first == " " { payload = payload.dropFirst() }

        guard let payloadData = String(payload).data(using: .utf8),
              let rawEvent = try? JSONDecoder().decode(RawStreamEvent.self, from: payloadData) else {
            return nil
        }

        switch rawEvent.type {
        case "content_block_delta":
            guard rawEvent.delta?.type == "text_delta", let text = rawEvent.delta?.text else { return nil }
            return .textDelta(text)
        case "message_delta":
            pendingStopReason = rawEvent.delta?.stopReason
            return nil
        case "message_stop":
            return .messageStop(stopReason: pendingStopReason)
        case "error":
            return .error(PipError.fromAnthropicErrorType(rawEvent.error?.type))
        default:
            // message_start, content_block_start/stop, ping, ...
            return nil
        }
    }

    /// Convenience for tests: parse a whole recorded stream.
    public static func parse(_ streamText: String) -> [AnthropicStreamEvent] {
        var parser = SSEParser()
        return streamText
            .split(separator: "\n", omittingEmptySubsequences: false)
            .compactMap { parser.consume(line: String($0)) }
    }
}

private struct RawStreamEvent: Decodable {
    struct Delta: Decodable {
        let type: String?
        let text: String?
        let stopReason: String?

        enum CodingKeys: String, CodingKey {
            case type
            case text
            case stopReason = "stop_reason"
        }
    }

    struct ErrorBody: Decodable {
        let type: String?
        let message: String?
    }

    let type: String
    let delta: Delta?
    let error: ErrorBody?
}
