import Foundation
import Testing
@testable import CodexQuotaCore

@Suite("JSON line framing")
struct JSONLineFramerTests {
    @Test("Frames split and coalesced lines")
    func framesSplitAndCoalescedLines() throws {
        var framer = JSONLineFramer()

        #expect(try framer.append(Data("{\"id\":1".utf8)).isEmpty)
        let lines = try framer.append(Data("}\n{\"method\":\"note\"}\n".utf8))

        #expect(lines.map { String(decoding: $0, as: UTF8.self) } == [
            "{\"id\":1}",
            "{\"method\":\"note\"}",
        ])
    }

    @Test("Accepts CRLF and retains an unfinished tail")
    func acceptsCRLFAndRetainsTail() throws {
        var framer = JSONLineFramer()

        let first = try framer.append(Data("{\"id\":1}\r\n{\"id\":".utf8))
        let second = try framer.append(Data("2}\n".utf8))

        #expect(first.map { String(decoding: $0, as: UTF8.self) } == ["{\"id\":1}"])
        #expect(second.map { String(decoding: $0, as: UTF8.self) } == ["{\"id\":2}"])
    }

    @Test("Rejects an unfinished line beyond the configured limit")
    func rejectsOversizedTail() throws {
        var framer = JSONLineFramer(maxLineBytes: 4)

        #expect(try framer.append(Data("1234".utf8)).isEmpty)
        #expect(throws: JSONLineFramerError.responseTooLarge) {
            _ = try framer.append(Data("5".utf8))
        }
    }

    @Test("Rejects a complete line beyond the configured limit")
    func rejectsOversizedCompleteLine() {
        var framer = JSONLineFramer(maxLineBytes: 4)

        #expect(throws: JSONLineFramerError.responseTooLarge) {
            _ = try framer.append(Data("12345\n".utf8))
        }
    }

    @Test("Defaults to a one mebibyte line limit")
    func defaultsToOneMebibyte() {
        #expect(JSONLineFramer.defaultMaxLineBytes == 1_048_576)
    }
}
