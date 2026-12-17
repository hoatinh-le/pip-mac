import Foundation
import Testing
@testable import PipCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct ErrorMappingTests {

    @Test func httpStatusCodes() {
        #expect(PipError.fromHTTPStatus(200) == nil)
        #expect(PipError.fromHTTPStatus(401) == .keyRejected)
        #expect(PipError.fromHTTPStatus(403) == .keyRejected)
        #expect(PipError.fromHTTPStatus(429) == .providerBusy)
        #expect(PipError.fromHTTPStatus(529) == .providerBusy)
        #expect(PipError.fromHTTPStatus(503) == .providerBusy)
        #expect(PipError.fromHTTPStatus(400) == .unexpected(statusCode: 400))
    }

    @Test func streamErrorTypes() {
        #expect(PipError.fromAnthropicErrorType("overloaded_error") == .providerBusy)
        #expect(PipError.fromAnthropicErrorType("rate_limit_error") == .providerBusy)
        #expect(PipError.fromAnthropicErrorType("authentication_error") == .keyRejected)
        #expect(PipError.fromAnthropicErrorType("invalid_request_error") == .unexpected(statusCode: nil))
    }

    @Test func networkErrors() {
        #expect(PipError.fromURLErrorCode(.notConnectedToInternet) == .offline)
        #expect(PipError.fromURLErrorCode(.cannotFindHost) == .offline)
        #expect(PipError.fromURLErrorCode(.timedOut) == .timedOut)
        #expect(PipError.from(URLError(.networkConnectionLost)) == .offline)
        #expect(PipError.from(PipError.keyRejected) == .keyRejected)
    }

    @Test func spokenLinesMatchThePlan() {
        #expect(PipError.keyRejected.userFacingLine == "that key was rejected, check settings")
        #expect(PipError.providerBusy.userFacingLine == "anthropic is busy, try again")
        #expect(PipError.offline.userFacingLine == "no internet?")
        #expect(PipError.timedOut.userFacingLine == "that took too long")
        #expect(PipError.missingKey.userFacingLine == "add a key in settings first!")
        #expect(!PipError.missingKey.isShownAsError)
        #expect(PipError.offline.isShownAsError)
    }
}
