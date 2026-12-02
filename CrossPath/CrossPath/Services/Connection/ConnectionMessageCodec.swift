//
//  ConnectionMessageCodec.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-02.
//

import Foundation

nonisolated struct ConnectionMessageCodec: Sendable {

    static let maximumPayloadSize =
        ConnectionPolicy.maximumMessageSize

    // MARK: - Encoding

    func encode(
        _ message: ConnectionMessage
    ) throws -> Data {

        try validate(message)

        let data: Data

        do {

            data = try JSONEncoder().encode(message)

        } catch {

            throw ConnectionTransportError.encodingFailed
        }

        try validateSize(data)

        return data
    }

    // MARK: - Decoding

    func decode(
        _ data: Data
    ) throws -> ConnectionMessage {

        try validateSize(data)

        let decoder = JSONDecoder()

        let header: VersionHeader

        do {

            header = try decoder.decode(
                VersionHeader.self,
                from: data
            )

        } catch {

            throw ConnectionTransportError.decodingFailed
        }

        guard header.version ==
                ConnectionMessage.currentVersion else {

            throw ConnectionTransportError.unsupportedVersion(
                header.version
            )
        }

        let message: ConnectionMessage

        do {

            message = try decoder.decode(
                ConnectionMessage.self,
                from: data
            )

        } catch {

            throw ConnectionTransportError.decodingFailed
        }

        try validate(message)

        return message
    }

    // MARK: - Validation

    private func validate(
        _ message: ConnectionMessage
    ) throws {

        guard message.version ==
                ConnectionMessage.currentVersion else {

            throw ConnectionTransportError.unsupportedVersion(
                message.version
            )
        }

        guard message.isValid else {

            throw ConnectionTransportError.invalidMessage
        }
    }

    private func validateSize(
        _ data: Data
    ) throws {

        guard !data.isEmpty else {

            throw ConnectionTransportError.invalidMessage
        }

        guard data.count <= Self.maximumPayloadSize else {

            throw ConnectionTransportError.payloadTooLarge(
                actual: data.count,
                maximum: Self.maximumPayloadSize
            )
        }
    }

    // MARK: - Version Header

    private struct VersionHeader: Decodable, Sendable {

        let version: Int

        enum CodingKeys: String, CodingKey {

            case version = "v"
        }
    }
}
