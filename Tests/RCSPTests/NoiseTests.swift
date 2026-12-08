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
}
