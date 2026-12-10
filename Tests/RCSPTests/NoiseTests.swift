import XCTest
@testable import RCSP

final class NoiseTests: XCTestCase {
    func bytes(_ hex: String) -> [UInt8] {
        hex.split(separator: " ").map { UInt8($0, radix: 16)! }
    }

    func testCapturedWritesAndIndependentReports() throws {
        // EXP-003 frames 2711/2725/2731, 3183/3198/3200, 3487/3502/3517.
        for (mode, seq, report, value) in [(NoiseMode.anc, "C1", "34", "01 05 00"),
                                           (.transparency, "C8", "35", "03 01 04"),
                                           (.normal, "CB", "36", "02 00 00")] {
            var t = NoiseTransaction(desired: mode, sequence: UInt8(seq, radix: 16)!)
            XCTAssertEqual(try t.requestBytes(), bytes("FE DC BA C0 FF 00 06 \(seq) 17 03 \(value) EF"))
            let state = bytes("FE DC BA 80 FF 00 06 \(report) 17 03 \(value) EF")
            XCTAssertEqual(try t.receive(state), .unexpected)
            XCTAssertEqual(try t.receive(bytes("FE DC BA 00 FF 00 02 00 \(seq) EF")), .acknowledged)
            XCTAssertEqual(try t.receive(state), .confirmed)
        }
    }

    func testRead() throws {
        var t = NoiseTransaction(desired: nil, sequence: 0x9B)
        XCTAssertEqual(try t.requestBytes(), bytes("FE DC BA C0 FF 00 04 9B FE 01 17 EF"))
        XCTAssertEqual(try t.receive(bytes("FE DC BA 00 FF 00 07 00 9B 17 03 02 05 00 EF")), .current([2,5,0]))
        XCTAssertEqual(NoiseMode.reported([2,5,0]), .normal)
        XCTAssertNil(NoiseMode.reported([9,5,0]))
    }

    func testRejectUnrelatedAndMalformed() throws {
        var t = NoiseTransaction(desired: .anc, sequence: 0xC1)
        XCTAssertEqual(try t.receive(bytes("FE DC BA 00 FF 00 02 00 C0 EF")), .unrelated)
        XCTAssertEqual(try t.receive(bytes("FE DC BA 00 FF 00 02 05 C1 EF")), .rejected(5))
        XCTAssertFalse(t.acknowledged)
        XCTAssertEqual(try t.receive(bytes("FE DC BA 00 FF 00 02 00 C1 EF")), .acknowledged)
        XCTAssertEqual(try t.receive(bytes("FE DC BA 80 FF 00 06 34 17 03 FF 01 01 EF")), .differentState([255,1,1]))
        XCTAssertEqual(try t.receive(bytes("FE DC BA 80 FF 00 06 34 17 02 01 05 00 EF")), .unexpected)
        XCTAssertEqual(try t.receive(bytes("FE DC BA 80 FF 00 06 34 2F 03 46 46 00 EF")), .unrelated)
        XCTAssertThrowsError(try t.receive(bytes("FE DC BA 80 FF 00 06 34 17 03")))
    }

    func testAllNineObservedConfigurationsEncodeAndDecode() throws {
        let expected: [[UInt8]] = [
            [0x02, 0x00, 0x00], [0x03, 0x01, 0x04], [0x01, 0x05, 0x00],
            [0x01, 0x01, 0x00], [0x01, 0x01, 0x01], [0x01, 0x01, 0x02],
            [0x01, 0x02, 0x00], [0x01, 0x02, 0x01], [0x01, 0x02, 0x02]
        ]
        XCTAssertEqual(NoiseConfiguration.allCases.count, 9)
        for (index, config) in NoiseConfiguration.allCases.enumerated() {
            XCTAssertEqual(NoiseConfiguration.reported(config.value), .known(config))
            var tx = AdvancedNoiseTransaction(desired: config, sequence: UInt8(index))
            let frame = try tx.requestBytes()
            XCTAssertEqual(Array(frame[10..<13]), expected[index])
            XCTAssertEqual(try AdvancedNoiseTransaction(desired: nil, sequence: 0).requestBytes(),
                           bytes("FE DC BA C0 FF 00 04 00 FE 01 17 EF"))
            let ack = bytes("FE DC BA 00 FF 00 02 00 \(String(format: "%02X", index)) EF")
            XCTAssertEqual(try tx.receive(ack), .acknowledged)
            let report = [UInt8]([0xFE,0xDC,0xBA,0x80,0xFF,0,6,0x40,0x17,3] + expected[index] + [0xEF])
            XCTAssertEqual(try tx.receive(report), .confirmed)
        }
    }

    func testLevelConversionRejectsUnsupportedOutgoingAndPreservesUnknownIncoming() {
        XCTAssertEqual(NoiseLevel.allCases.map(\.wireValue), [0, 1, 2])
        XCTAssertNil(NoiseLevel(wireValue: 3))
        XCTAssertEqual(NoiseConfiguration.reported([1, 1, 1]), .known(.noisy(.two)))
        XCTAssertEqual(NoiseConfiguration.reported([1, 2, 2]), .known(.commuting(.three)))
        XCTAssertEqual(NoiseConfiguration.reported([1, 1, 3]), .unknown([1, 1, 3]))
        XCTAssertEqual(NoiseConfiguration.reported([1, 9, 9]), .unknown([1, 9, 9]))
        XCTAssertEqual(NoiseConfiguration.reported([1, 1]), .unknown([1, 1]))
    }

    func testAdvancedTransactionRequiresAckThenMatchingStateAndRejectsMismatch() throws {
        var tx = AdvancedNoiseTransaction(desired: .commuting(.two), sequence: 0x91)
        XCTAssertEqual(try tx.requestBytes(), bytes("FE DC BA C0 FF 00 06 91 17 03 01 02 01 EF"))
        let wanted = bytes("FE DC BA 80 FF 00 06 20 17 03 01 02 01 EF")
        XCTAssertEqual(try tx.receive(wanted), .unexpected)
        XCTAssertEqual(try tx.receive(bytes("FE DC BA 00 FF 00 02 00 90 EF")), .unrelated)
        XCTAssertEqual(try tx.receive(bytes("FE DC BA 00 FF 00 02 03 91 EF")), .rejected(3))
        XCTAssertEqual(try tx.receive(bytes("FE DC BA 00 FF 00 02 00 91 EF")), .acknowledged)
        XCTAssertEqual(try tx.receive(bytes("FE DC BA 80 FF 00 06 21 17 03 01 02 00 EF")),
                       .differentState(.known(.commuting(.one))))
        XCTAssertEqual(try tx.receive(wanted), .confirmed)
        XCTAssertThrowsError(try tx.receive(bytes("FE DC BA 80 FF 00 06 20 17 03")))
    }

    func testAdvancedReadReturnsUnknownRawState() throws {
        var tx = AdvancedNoiseTransaction(desired: nil, sequence: 0x31)
        XCTAssertEqual(try tx.requestBytes(), bytes("FE DC BA C0 FF 00 04 31 FE 01 17 EF"))
        let response = bytes("FE DC BA 00 FF 00 07 00 31 17 03 01 05 02 EF")
        XCTAssertEqual(try tx.receive(response), .current(.unknown([1, 5, 2])))
        XCTAssertThrowsError(try tx.receive(bytes("FE DC BA 00 FF 00 06 00 31 17 02 01 EF")))
    }
}
