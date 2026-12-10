/// Intensity bars exposed by the official app for the Noisy and Commuting scenes.
public enum NoiseLevel: Int, CaseIterable, Equatable {
    case one = 1
    case two = 2
    case three = 3

    package var wireValue: UInt8 { UInt8(rawValue - 1) }
    package init?(wireValue: UInt8) {
        guard wireValue <= 2 else { return nil }
        self.init(rawValue: Int(wireValue) + 1)
    }
}

/// Only app-observed configurations are representable as outgoing settings.
public enum NoiseConfiguration: Equatable, CaseIterable {
    case normal
    case transparency
    case adaptive
    case noisy(NoiseLevel)
    case commuting(NoiseLevel)

    public static var allCases: [NoiseConfiguration] {
        [.normal, .transparency, .adaptive,
         .noisy(.one), .noisy(.two), .noisy(.three),
         .commuting(.one), .commuting(.two), .commuting(.three)]
    }

    package var value: [UInt8] {
        switch self {
        case .normal: return [0x02, 0x00, 0x00]
        case .transparency: return [0x03, 0x01, 0x04]
        case .adaptive: return [0x01, 0x05, 0x00]
        case .noisy(let level): return [0x01, 0x01, level.wireValue]
        case .commuting(let level): return [0x01, 0x02, level.wireValue]
        }
    }

    public var description: String {
        switch self {
        case .normal: return "Normal"
        case .transparency: return "Transparency"
        case .adaptive: return "ANC Adaptive"
        case .noisy(let level): return "ANC Noisy level \(level.rawValue)"
        case .commuting(let level): return "ANC Commuting level \(level.rawValue)"
        }
    }

    package static func reported(_ value: [UInt8]) -> NoiseDeviceState {
        guard value.count == 3 else { return .unknown(value) }
        if value[0] == 0x01, value[1] == 0x01 {
            return NoiseLevel(wireValue: value[2]).map { .known(.noisy($0)) } ?? .unknown(value)
        }
        if value[0] == 0x01, value[1] == 0x02 {
            return NoiseLevel(wireValue: value[2]).map { .known(.commuting($0)) } ?? .unknown(value)
        }
        switch value {
        case [0x02, 0x00, 0x00]: return .known(.normal)
        case [0x03, 0x01, 0x04]: return .known(.transparency)
        case [0x01, 0x05, 0x00]: return .known(.adaptive)
        default: return .unknown(value)
        }
    }
}

public enum NoiseDeviceState: Equatable {
    case known(NoiseConfiguration)
    case unknown([UInt8])
}

package struct AdvancedNoiseTransaction {
    package enum Event: Equatable {
        case unrelated, unexpected, acknowledged, confirmed
        case current(NoiseDeviceState), differentState(NoiseDeviceState), rejected(UInt8)
    }

    package let desired: NoiseConfiguration?
    package private(set) var acknowledged = false
    private let request: Packet

    package init(desired: NoiseConfiguration?, sequence: UInt8) {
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
            return .current(NoiseConfiguration.reported(value))
        case .command(wantsReply: false):
            guard packet.payload.first == 0x17 else { return .unrelated }
            guard let value = Self.stateValue(packet) else { return .unexpected }
            let reported = NoiseConfiguration.reported(value)
            guard let desired else { return .unrelated }
            guard acknowledged else { return .unexpected }
            return reported == .known(desired) ? .confirmed : .differentState(reported)
        case .command(wantsReply: true): return .unrelated
        }
    }

    private static func stateValue(_ packet: Packet) -> [UInt8]? {
        guard packet.payload.count == 5, packet.payload.starts(with: [0x17, 3]) else { return nil }
        return Array(packet.payload.dropFirst(2))
    }
}
