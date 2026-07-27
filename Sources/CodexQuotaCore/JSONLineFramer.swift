import Foundation

public enum JSONLineFramerError: Error, Equatable, Sendable {
    case responseTooLarge
}

public struct JSONLineFramer: Sendable {
    public static let defaultMaxLineBytes = 1_048_576

    private var buffer = Data()
    private let maxLineBytes: Int

    public init(maxLineBytes: Int = defaultMaxLineBytes) {
        precondition(maxLineBytes > 0)
        self.maxLineBytes = maxLineBytes
    }

    public mutating func append(_ data: Data) throws -> [Data] {
        var lines: [Data] = []

        for byte in data {
            if byte == 0x0A {
                var line = buffer
                buffer.removeAll(keepingCapacity: true)
                if line.last == 0x0D {
                    line.removeLast()
                }
                if !line.isEmpty {
                    lines.append(line)
                }
            } else {
                guard buffer.count < maxLineBytes else {
                    throw JSONLineFramerError.responseTooLarge
                }
                buffer.append(byte)
            }
        }
        return lines
    }
}

public enum AppServerProtocolError: Error, Equatable, Sendable {
    case malformedResponse
    case remoteFailure
}

public struct AppServerResponseDecoder: Sendable {
    private let expectedID: Int

    public init(expectedID: Int) {
        self.expectedID = expectedID
    }

    public func consume(_ line: String) throws -> GetAccountRateLimitsResponse? {
        let data = Data(line.utf8)
        let identity: ResponseIdentity
        do {
            identity = try JSONDecoder().decode(ResponseIdentity.self, from: data)
        } catch {
            throw AppServerProtocolError.malformedResponse
        }

        guard identity.id == expectedID else { return nil }

        let envelope: ResponseEnvelope
        do {
            envelope = try JSONDecoder().decode(ResponseEnvelope.self, from: data)
        } catch {
            throw AppServerProtocolError.malformedResponse
        }

        if envelope.error != nil {
            throw AppServerProtocolError.remoteFailure
        }
        guard let result = envelope.result else {
            throw AppServerProtocolError.malformedResponse
        }
        return result
    }
}

private struct ResponseIdentity: Decodable {
    let id: Int?
}

private struct ResponseEnvelope: Decodable {
    let id: Int?
    let result: GetAccountRateLimitsResponse?
    let error: ErrorMarker?
}

private struct ErrorMarker: Decodable {}
