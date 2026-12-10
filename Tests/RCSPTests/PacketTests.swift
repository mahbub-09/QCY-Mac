import XCTest
@testable import RCSP

final class PacketTests: XCTestCase {
    // Sanitized ATT values from frames 1132 and 1147, respectively.
    let query: [UInt8] = [0xFE,0xDC,0xBA,0xC0,0xFF,0,4,0x71,0xFE,1,0x2F,0xEF]
    let reply: [UInt8] = [0xFE,0xDC,0xBA,0,0xFF,0,7,0,0x71,0x2F,3,0x46,0x46,0,0xEF]

    func testCapturedExchange() throws {
        let request = try Packet.decode(query)
        let response = try Packet.decode(reply)
        XCTAssertEqual(request, .batteryQuery(sequence: 0x71))
        XCTAssertEqual(request.opcode, 0xFF)
        XCTAssertEqual(response.sequence, 0x71)
        XCTAssertEqual(try request.encoded(), query)
        XCTAssertEqual(try response.encoded(), reply)
        XCTAssertTrue(response.isReply(to: request))
        let fields = try BatteryFields(response: response, request: request)
        XCTAssertEqual([fields.firstRaw, fields.secondRaw, fields.unknownThird], [70,70,0])
    }

    func testMultiByteLengthAndOversize() throws {
        let packet = Packet(kind: .command(wantsReply: false), opcode: 3, sequence: 0,
                            payload: Array(repeating: 0xEF, count: 257))
        let bytes = try packet.encoded()
        XCTAssertEqual(Array(bytes[5...6]), [1,2])
        XCTAssertEqual(try Packet.decode(bytes), packet)
        let huge = Packet(kind: .response(status: 0), opcode: 3, sequence: 0,
                          payload: Array(repeating: 0, count: 65534))
        XCTAssertThrowsError(try huge.encoded())
    }

    func testSingleBatteryTransaction() throws {
        let transaction = BatteryTransaction(sequence: 0x71)
        XCTAssertEqual(try transaction.requestBytes(), query)
        var other = reply
        other[8] = 0x72
        XCTAssertEqual(try transaction.receive(other), .unrelated)
        other = reply
        other[7] = 2
        XCTAssertEqual(try transaction.receive(other), .rejected(status: 2))
        XCTAssertThrowsError(try transaction.receive(Array(reply.dropLast())))
        XCTAssertEqual(try transaction.receive(reply), .battery([70, 70, 0]))
    }

    func testBatteryFieldsPreserveZeroAndUnknownRawValues() throws {
        let request = Packet.batteryQuery(sequence: 0x71)
        let response = Packet(kind: .response(status: 0), opcode: 0xFF, sequence: 0x71,
                              payload: [0x2F, 3, 0, 255, 128])
        let fields = try BatteryFields(response: response, request: request)
        XCTAssertEqual([fields.firstRaw, fields.secondRaw, fields.unknownThird], [0, 255, 128])
    }

    func testInvalidFrames() {
        for length in 0..<reply.count {
            XCTAssertThrowsError(try Packet.decode(Array(reply.prefix(length))))
        }
        for index in [0,1,2,3,5,6,reply.count - 1] {
            var invalid = reply
            invalid[index] ^= 1
            XCTAssertThrowsError(try Packet.decode(invalid))
        }
        XCTAssertThrowsError(try Packet.decode(query + [0]))
        XCTAssertThrowsError(try Packet.decode(Packet.header + [0,0xFF,0,1,0,0xEF]))
    }

    func testUnrelatedResponses() throws {
        let request = try Packet.decode(query)
        XCTAssertFalse(request.isReply(to: request))
        for index in [4,8,7,9,10] { // opcode, sequence, status, item, item length
            var other = reply
            other[index] ^= 1
            let response = try Packet.decode(other)
            if index == 4 || index == 8 { XCTAssertFalse(response.isReply(to: request)) }
            XCTAssertThrowsError(try BatteryFields(response: response, request: request))
        }
        var short = reply
        short.remove(at: 13)
        short[6] -= 1
        XCTAssertThrowsError(try BatteryFields(response: Packet.decode(short), request: request))
    }
}
