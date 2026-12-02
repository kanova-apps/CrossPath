import Foundation

@MainActor
final class BluetoothMessageAssembler {
    private struct Key: Hashable {
        let peerID: UUID
        let transferID: UInt16
    }
    private struct Assembly {
        let count: Int
        let startedAt: ContinuousClock.Instant
        var fragments: [Int: Data] = [:]
        var byteCount = 0
    }
    private var assemblies: [Key: Assembly] = [:]
    private let timeout: Duration = .seconds(15)
    private let maximumTransfers = 32
    private let maximumTransfersPerPeer = 2
    private let clock = ContinuousClock()

    var pendingCount: Int { assemblies.count }

    func receive(_ data: Data, from peerID: UUID) throws -> Data? {
        prune()
        let frame = try BluetoothMessageFrame(data: data)
        let key = Key(peerID: peerID, transferID: frame.transferID)
        if assemblies[key] == nil {
            guard assemblies.count < maximumTransfers,
                  assemblies.keys.filter({ $0.peerID == peerID }).count < maximumTransfersPerPeer else {
                throw ConnectionTransportError.invalidFrame
            }
        }
        var assembly = assemblies[key] ?? Assembly(count: frame.count, startedAt: clock.now)
        guard assembly.count == frame.count else {
            assemblies.removeValue(forKey: key)
            throw ConnectionTransportError.invalidFrame
        }
        if let existing = assembly.fragments[frame.index] {
            guard existing == frame.payload else {
                assemblies.removeValue(forKey: key)
                throw ConnectionTransportError.invalidFrame
            }
            return nil
        }
        let size = assembly.byteCount + frame.payload.count
        guard size <= BluetoothMessageFrame.maximumPayloadSize else {
            assemblies.removeValue(forKey: key)
            throw ConnectionTransportError.payloadTooLarge(actual: size, maximum: BluetoothMessageFrame.maximumPayloadSize)
        }
        assembly.fragments[frame.index] = frame.payload
        assembly.byteCount = size
        guard assembly.fragments.count == assembly.count else {
            assemblies[key] = assembly
            return nil
        }
        assemblies.removeValue(forKey: key)
        var result = Data()
        for index in 0..<assembly.count {
            guard let fragment = assembly.fragments[index] else {
                throw ConnectionTransportError.invalidFrame
            }
            result.append(fragment)
        }
        return result
    }

    func prune() {
        let now = clock.now
        assemblies = assemblies.filter { $0.value.startedAt.duration(to: now) < timeout }
    }

    func removePeer(_ peerID: UUID) {
        assemblies = assemblies.filter { $0.key.peerID != peerID }
    }

    func reset() { assemblies.removeAll() }
}
