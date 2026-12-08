// EXP-003 fixtures constrain the writable values. Reads can report other trailing bytes.
public enum NoiseMode: String, CaseIterable {
    case anc, normal, transparency

    package var value: [UInt8] {
        switch self {
        case .anc: return [1, 5, 0]
        case .normal: return [2, 0, 0]
        case .transparency: return [3, 1, 4]
        }
    }

    package static func reported(_ value: [UInt8]) -> NoiseMode? {
        guard value.count == 3 else { return nil }
        return allCases.first { $0.value.first == value.first }
    }
}

package struct NoiseTransaction {
    package enum Event: Equatable {
        case unrelated, unexpected, acknowledged, confirmed
        case current([UInt8]), differentState([UInt8]), rejected(UInt8)
    }
    package let desired: NoiseMode?
    package private(set) var acknowledged = false
    private let request: Packet

    package init(desired: NoiseMode?, sequence: UInt8) {
        self.desired = desired
        let payload: [UInt8] = desired.map { [0x17, 3] + $0.value } ?? [0xFE, 1, 0x17]
        request = Packet(kind: .command(wantsReply: true), opcode: 0xFF, sequence: sequence, payload: payload)
    }

    package func requestBytes() throws -> [UInt8] { try request.encoded() }

    package mutating func receive(_ bytes: [UInt8]) throws -> Event {
        let packet = try Packet.decode(bytes)
        guard packet.opcode == request.opcode else { return .unrelated }
        switch packet.kind {
        case .response(let status):
            guard packet.isReply(to: request) else { return .unrelated }
            guard status == 0 else { return .rejected(status) }
            if desired != nil {
                guard packet.payload.isEmpty else { return .unexpected }
                guard !acknowledged else { return .unrelated }
                acknowledged = true
                return .acknowledged
            }
            guard let value = Self.stateValue(packet) else { return .unexpected }
            return .current(value)
        case .command(wantsReply: false):
            guard let desired, packet.payload.first == 0x17 else { return .unrelated }
            guard let value = Self.stateValue(packet), acknowledged else { return .unexpected }
            return value == desired.value ? .confirmed : .differentState(value)
        case .command(wantsReply: true):
            return .unrelated
        }
    }

    package static func unsolicitedValue(_ bytes: [UInt8]) throws -> [UInt8]? {
        let packet = try Packet.decode(bytes)
        guard packet.kind == .command(wantsReply: false), packet.opcode == 0xFF else { return nil }
        return stateValue(packet)
    }

    private static func stateValue(_ packet: Packet) -> [UInt8]? {
        guard packet.payload.count == 5, packet.payload.starts(with: [0x17, 3]) else { return nil }
        return Array(packet.payload.dropFirst(2))
    }
}
