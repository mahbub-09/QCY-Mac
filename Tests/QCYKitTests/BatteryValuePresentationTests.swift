import XCTest
@testable import QCYKit

final class BatteryValuePresentationTests: XCTestCase {
    func testTileFormatsObservedPercentagesAndKeepsUnknownValuesRaw() {
        XCTAssertEqual(BatteryValuePresentation.tile(100), "100%")
        XCTAssertEqual(BatteryValuePresentation.tile(50), "50%")
        XCTAssertEqual(BatteryValuePresentation.tile(0), "0 raw")
        XCTAssertEqual(BatteryValuePresentation.tile(101), "101 raw")
        XCTAssertEqual(BatteryValuePresentation.tile(nil), "Unavailable")
    }

    func testMenuBarFormatsBothMappedFields() {
        XCTAssertEqual(BatteryValuePresentation.menuBar([100, 50, 0]), "L 100%  R 50%")
    }

    func testMenuBarDoesNotTreatZeroAsPercentage() {
        XCTAssertEqual(BatteryValuePresentation.menuBar([0, 50]), "L —  R 50%")
        XCTAssertNil(BatteryValuePresentation.menuBar(nil))
        XCTAssertNil(BatteryValuePresentation.menuBar([50]))
    }

    func testMenuBarHidesStalePercentages() {
        XCTAssertEqual(BatteryValuePresentation.menuBar([50, 70], isFresh: false), "L —  R —")
    }
}
