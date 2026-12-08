import CoreBluetooth
import XCTest
@testable import QCYKit
import RCSP

private final class MockLink: ControlLink {
    var event: ((LinkEvent) -> Void)?
    var requests: [[UInt8]] = []
    var writable = true
    var selected: UUID?
    var subscriptions = 0
    var scans = 0
    var disconnected = false
    func start() { event?(.adapter(.poweredOn, .allowedAlways)) }
    func scan() { scans += 1 }
    func stopScan() {}
    func connect(_ id: UUID, profileOnly: Bool) { selected = id }
    func subscribe() { subscriptions += 1 }
    func send(_ bytes: [UInt8]) throws -> Bool {
        if writable { requests.append(bytes) }
        return writable
    }
    func disconnect() { disconnected = true }
    func response(_ payload: [UInt8], status: UInt8 = 0) {
        let sequence = requests.last![7]
        event?(.value([0xFE,0xDC,0xBA,0,0xFF,0,UInt8(payload.count + 2),status,sequence] + payload + [0xEF]))
    }
    func report(_ value: [UInt8]) {
        event?(.value([0xFE,0xDC,0xBA,0x80,0xFF,0,6,0x55,0x17,3] + value + [0xEF]))
    }
}

final class EarbudSessionTests: XCTestCase {
    private var links: [MockLink] = []
    private var session: EarbudSession!
    private let choice = EarbudCandidate(id: UUID(), name: "Earbuds", signal: -58, matchesModel: true, advertisesService: false)
    override func setUp() {
        session = EarbudSession(retryDelays: [0.001, 0.001, 0.001]) { [unowned self] in
            let link = MockLink()
            links.append(link)
            return link
        }
    }
    override func tearDown() { session.disconnect(); session = nil; links = [] }

    @discardableResult private func discover() -> MockLink {
        session.connect()
        let link = links.last!
        let other = EarbudCandidate(id: UUID(), name: "Other pair", signal: -61, matchesModel: true, advertisesService: false)
        let unrelated = EarbudCandidate(id: UUID(), name: "QCY", signal: -55, matchesModel: false, advertisesService: true)
        link.event?(.candidates([other, unrelated, choice]))
        session.endScan()
        XCTAssertEqual(session.state, .selecting)
        XCTAssertEqual(session.candidates.count, 2)
        XCTAssertNil(link.selected)
        session.select(unrelated)
        XCTAssertNil(link.selected)
        session.select(choice)
        XCTAssertEqual(link.selected, choice.id)
        return link
    }

    @discardableResult private func sync() -> MockLink {
        let link = discover()
        link.event?(.inventory(canWrite: true, canNotify: true))
        XCTAssertEqual(link.subscriptions, 1)
        XCTAssertTrue(link.requests.isEmpty)
        link.event?(.subscribed)
        XCTAssertEqual(Array(link.requests[0][8...10]), [0xFE,1,0x17])
        link.response([0x17,3,2,0,0])
        XCTAssertEqual(session.confirmed, .normal)
        XCTAssertEqual(Array(link.requests[1][8...10]), [0xFE,1,0x2F])
        link.response([0x2F,3,70,70,0])
        XCTAssertEqual(session.battery, [70,70,0])
        XCTAssertFalse(session.busy)
        return link
    }

    func testAcknowledgementAndConfirmationGate() {
        let link = sync()
        session.setMode(.anc)
        session.setMode(.transparency)
        session.pollBattery()
        XCTAssertEqual(link.requests.count, 3)
        link.report([1,5,0])
        XCTAssertEqual(session.confirmed, .normal)
        link.response([])
        XCTAssertEqual(session.pending, .anc)
        XCTAssertTrue(session.acknowledged)
        XCTAssertEqual(session.confirmed, .normal)
        link.report([1,5,0])
        XCTAssertEqual(session.confirmed, .anc)
        XCTAssertNil(session.pending)
        XCTAssertEqual(link.requests.count, 4)
        link.report([3,1,4])
        XCTAssertEqual(session.confirmed, .transparency)
    }

    func testTimeoutRejectionAndUnsolicitedUpdates() {
        let link = sync()
        session.setMode(.anc)
        link.response([], status: 3)
        XCTAssertFalse(session.busy)
        XCTAssertEqual(session.confirmed, .normal)
        XCTAssertTrue(session.message!.contains("rejected"))
        session.setMode(.anc)
        link.response([])
        session.commandExpired()
        XCTAssertNil(session.pending)
        XCTAssertNil(session.confirmed)
        XCTAssertTrue(session.message!.contains("confirmation timed out"))
        link.report([3,1,4])
        XCTAssertEqual(session.confirmed, .transparency)
        link.report([0xFE,0,0])
        XCTAssertNil(session.confirmed)
    }

    func testDisconnectAndSleepDiscardStaleCallbacks() {
        let link = sync()
        session.setMode(.anc)
        let stale = link.event
        link.event?(.disconnected)
        XCTAssertEqual(session.state, .backoff)
        XCTAssertFalse(session.busy)
        XCTAssertNil(session.battery)
        XCTAssertNil(session.confirmed)
        session.sleep()
        session.wake()
        XCTAssertEqual(session.state, .scanning)
        stale?(.subscribed)
        XCTAssertEqual(session.state, .scanning)
        let newLink = links.last!
        newLink.event?(.candidates([choice]))
        session.endScan()
        XCTAssertEqual(newLink.selected, choice.id)
        session.disconnect()
        session.sleep()
        session.wake()
        XCTAssertEqual(session.state, .idle)
        XCTAssertEqual(links.count, 2)
    }

    func testMissingGattAndUnavailableAdapter() {
        let link = discover()
        link.event?(.inventory(canWrite: false, canNotify: true))
        XCTAssertEqual(session.state, .backoff)
        XCTAssertTrue(link.requests.isEmpty)
        let connected = sync()
        connected.event?(.adapter(.poweredOff, .allowedAlways))
        XCTAssertEqual(session.state, .unavailable)
        XCTAssertNil(session.confirmed)
        connected.event?(.adapter(.poweredOn, .allowedAlways))
        XCTAssertEqual(session.state, .scanning)
        XCTAssertTrue(connected.disconnected)
    }

    func testAutomaticReconnectStopsAfterThreeAttempts() {
        let link = sync()
        link.event?(.disconnected)
        for attempt in 1...3 {
            XCTAssertEqual(session.state, .backoff)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            XCTAssertEqual(links.count, attempt + 1)
            XCTAssertEqual(session.state, .scanning)
            session.endScan() // No matching advertisement in this attempt.
        }
        XCTAssertEqual(session.state, .idle)
        XCTAssertNil(session.battery)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        XCTAssertEqual(links.count, 4)
    }

    func testWriteCapacityAndManualStop() {
        let link = sync()
        link.writable = false
        session.setMode(.anc)
        XCTAssertEqual(link.requests.count, 2)
        link.writable = true
        link.event?(.writable)
        link.event?(.writable)
        XCTAssertEqual(link.requests.count, 3)
        session.disconnect()
        session.pollBattery()
        XCTAssertNil(session.pending)
        XCTAssertEqual(link.requests.count, 3)
        XCTAssertEqual(session.state, .idle)
    }
}
