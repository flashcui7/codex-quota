import Foundation
import Testing
@testable import CodexQuotaCore

@Suite("App-server response envelope")
struct AppServerEnvelopeTests {
    @Test("Ignores notifications until the matching response")
    func ignoresNotificationsUntilMatchingResponse() throws {
        let decoder = AppServerResponseDecoder(expectedID: 2)

        #expect(try decoder.consume(#"{"method":"remoteControl/status/changed","params":{}}"#) == nil)
        #expect(try decoder.consume(#"{"id":1,"result":{}}"#) == nil)

        let result = try decoder.consume(
            #"{"id":2,"result":{"rateLimits":{"limitId":"codex","primary":null,"secondary":null},"rateLimitsByLimitId":{},"rateLimitResetCredits":{"availableCount":0,"credits":[]}}}"#
        )
        #expect(result?.rateLimits.limitId == "codex")
    }

    @Test("Accepts a null reset-credit list from the official schema")
    func acceptsNullResetCreditList() throws {
        let decoder = AppServerResponseDecoder(expectedID: 2)

        let result = try decoder.consume(
            #"{"id":2,"result":{"rateLimits":{"limitId":"codex","primary":null,"secondary":null},"rateLimitsByLimitId":{},"rateLimitResetCredits":{"availableCount":2,"credits":null}}}"#
        )

        #expect(result?.rateLimitResetCredits?.availableCount == 2)
        #expect(result?.rateLimitResetCredits?.credits == nil)
    }

    @Test("Maps protocol errors to a sanitized category")
    func sanitizesProtocolErrors() {
        let decoder = AppServerResponseDecoder(expectedID: 2)

        #expect(throws: AppServerProtocolError.remoteFailure) {
            _ = try decoder.consume(#"{"id":2,"error":{"code":-32000,"message":"secret raw message"}}"#)
        }
    }

    @Test("Rejects a malformed result for the matching response")
    func rejectsMalformedMatchingResult() {
        let decoder = AppServerResponseDecoder(expectedID: 2)

        #expect(throws: AppServerProtocolError.malformedResponse) {
            _ = try decoder.consume(#"{"id":2,"result":{}}"#)
        }
    }
}
