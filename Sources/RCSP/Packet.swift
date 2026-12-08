// Complete RCSP frames from the initial capture. Transport is handled separately.
enum PacketError: Error {
    case invalidHeader, invalidLength, invalidTerminator, unsupportedFlags, oversized
    case unexpectedBatteryResponse
}

struct Packet: Equatable {
    enum Kind: Equatable {
        case command(wantsReply: Bool)
        case response(status: UInt8)
    }

    static let header: [UInt8] = [0xFE, 0xDC, 0xBA]
    let kind: Kind
    let opcode: UInt8
    let sequence: UInt8
    let payload: [UInt8]

    func encoded() throws -> [UInt8] {
        let flags: UInt8
        var parameters: [UInt8]
        switch kind {
        case .command(let wantsReply):
            flags = wantsReply ? 0xC0 : 0x80
            parameters = [sequence]
        case .response(let status):
            flags = 0
            parameters = [status, sequence]
        }
        guard payload.count <= Int(UInt16.max) - parameters.count else { throw PacketError.oversized }
        parameters += payload
        let count = parameters.count
        return Self.header + [flags, opcode, UInt8(count >> 8), UInt8(count & 0xFF)] + parameters + [0xEF]
    }

    static func decode(_ bytes: [UInt8]) throws -> Packet {
        guard bytes.starts(with: header) else { throw PacketError.invalidHeader }
        guard bytes.count >= 8 else { throw PacketError.invalidLength }
        let length = Int(bytes[5]) * 256 + Int(bytes[6])
        guard bytes.count == 8 + length, length >= 1 else { throw PacketError.invalidLength }
        guard bytes.last == 0xEF else { throw PacketError.invalidTerminator }
        let kind: Kind
        let sequenceIndex: Int
        switch bytes[3] {
        case 0x80, 0xC0:
            kind = .command(wantsReply: bytes[3] == 0xC0)
            sequenceIndex = 7
        case 0:
            guard length >= 2 else { throw PacketError.invalidLength }
            kind = .response(status: bytes[7])
            sequenceIndex = 8
        default:
            throw PacketError.unsupportedFlags
        }
        return Packet(kind: kind, opcode: bytes[4], sequence: bytes[sequenceIndex],
                      payload: Array(bytes[(sequenceIndex + 1)..<(bytes.count - 1)]))
    }

    static func batteryQuery(sequence: UInt8) -> Packet {
        Packet(kind: .command(wantsReply: true), opcode: 0xFF, sequence: sequence, payload: [0xFE, 1, 0x2F])
    }

    func isReply(to request: Packet) -> Bool {
        guard case .response = kind, case .command(wantsReply: true) = request.kind else { return false }
        return opcode == request.opcode && sequence == request.sequence
    }
}

struct BatteryFields: Equatable {
    let firstRaw: UInt8
    let secondRaw: UInt8
    let unknownThird: UInt8

    init(response: Packet, request: Packet) throws {
        guard request == .batteryQuery(sequence: request.sequence), response.isReply(to: request),
              response.kind == .response(status: 0), response.payload.count == 5,
              response.payload.starts(with: [0x2F, 3]) else { throw PacketError.unexpectedBatteryResponse }
        firstRaw = response.payload[2]
        secondRaw = response.payload[3]
        unknownThird = response.payload[4]
    }
}

// One request per CLI session. Keep its sequence until a matching response arrives.
package struct BatteryTransaction {
    private let request: Packet

    package init(sequence: UInt8 = .random(in: .min ... .max)) {
        request = .batteryQuery(sequence: sequence)
    }

    package func requestBytes() throws -> [UInt8] {
        try request.encoded()
    }

    package enum Outcome: Equatable {
        case unrelated
        case rejected(status: UInt8)
        case battery([UInt8])
    }

    package func receive(_ bytes: [UInt8]) throws -> Outcome {
        let response = try Packet.decode(bytes)
        guard response.isReply(to: request), case .response(let status) = response.kind else { return .unrelated }
        if status != 0 { return .rejected(status: status) }
        guard response.payload.first == 0x2F else { return .unrelated }
        let fields = try BatteryFields(response: response, request: request)
        return .battery([fields.firstRaw, fields.secondRaw, fields.unknownThird])
    }
}
