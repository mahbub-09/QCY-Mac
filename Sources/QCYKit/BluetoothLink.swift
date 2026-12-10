import CoreBluetooth
import Foundation

public struct EarbudCandidate: Identifiable, Equatable {
    public let id: UUID
    public let name: String
    public let signal: Int
    package let matchesModel: Bool
    package let advertisesService: Bool
    package var retrieved = false
}

package struct CharacteristicInfo {
    package let uuid: String
    package let properties: CBCharacteristicProperties
}

package enum LinkEvent {
    case adapter(CBManagerState, CBManagerAuthorization)
    case candidates([EarbudCandidate])
    case connected
    case service(String, [CharacteristicInfo])
    case inventory(canWrite: Bool, canNotify: Bool)
    case subscribed
    case writable
    case value([UInt8])
    case disconnected
    case failure(String)
}

// All methods and events run on the main queue. One instance owns one connection attempt.
package protocol ControlLink: AnyObject {
    var event: ((LinkEvent) -> Void)? { get set }
    func start()
    func scan()
    func retrieve()
    func stopScan()
    func connect(_ id: UUID, profileOnly: Bool)
    func subscribe()
    func send(_ bytes: [UInt8]) throws -> Bool
    func disconnect()
}

package final class BluetoothLink: NSObject, ControlLink, CBCentralManagerDelegate, CBPeripheralDelegate {
    private static let service = CBUUID(string: "A002")
    private static let command = CBUUID(string: "0001")
    private static let notifications = CBUUID(string: "0002")
    private var central: CBCentralManager?
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var candidates: [EarbudCandidate] = []
    private var target: CBPeripheral?
    private var profileOnly = true
    private var pending: Set<ObjectIdentifier> = []
    private var command: CBCharacteristic?
    private var notifications: CBCharacteristic?
    private var closing = false
    package var event: ((LinkEvent) -> Void)?
    package override init() { super.init() }

    package func start() { central = CBCentralManager(delegate: self, queue: .main) }
    package func scan() {
        guard central?.state == .poweredOn else { return }
        central?.scanForPeripherals(withServices: nil)
    }
    package func retrieve() { _ = retrieve(knownIdentifiers: []) }
    // Retrieval does not depend on fresh advertisements and does not establish a local link.
    @discardableResult
    package func retrieve(knownIdentifiers: [UUID] = []) -> (connected: Int, known: Int) {
        guard let central, central.state == .poweredOn else { return (0, 0) }
        let connected = central.retrieveConnectedPeripherals(withServices: [Self.service])
        let known = central.retrievePeripherals(withIdentifiers: knownIdentifiers)
        let found = connected + known
        for peripheral in found where peripherals[peripheral.identifier] == nil {
            peripherals[peripheral.identifier] = peripheral
            candidates.append(EarbudCandidate(id: peripheral.identifier,
                name: peripheral.name ?? "Unnamed retrieved peripheral", signal: 0,
                matchesModel: false, advertisesService: false, retrieved: true))
        }
        event?(.candidates(candidates))
        return (connected.count, known.count)
    }

    package func stopScan() { if central?.isScanning == true { central?.stopScan() } }

    package func connect(_ id: UUID, profileOnly: Bool) {
        stopScan()
        guard let p = peripherals[id] ?? central?.retrievePeripherals(withIdentifiers: [id]).first, central?.state == .poweredOn else {
            event?(.failure("The selected device is unavailable.")); return
        }
        self.profileOnly = profileOnly
        target = p
        p.delegate = self
        central?.connect(p)
    }

    package func subscribe() {
        guard let notifications, notifications.properties.contains(.notify) else {
            event?(.failure("A002/0002 does not support notifications.")); return
        }
        target?.setNotifyValue(true, for: notifications)
    }

    package func send(_ bytes: [UInt8]) throws -> Bool {
        guard let p = target, p.state == .connected, notifications?.isNotifying == true,
              let command, command.properties.contains(.writeWithoutResponse),
              bytes.count <= p.maximumWriteValueLength(for: .withoutResponse) else {
            throw NSError(domain: "QCYKit", code: 1, userInfo: [NSLocalizedDescriptionKey: "The control channel is unavailable for this write."])
        }
        guard p.canSendWriteWithoutResponse else { return false }
        p.writeValue(Data(bytes), for: command, type: .withoutResponse)
        return true
    }

    package func disconnect() {
        closing = true
        stopScan()
        if let target, central?.state == .poweredOn, target.state != .disconnected {
            central?.cancelPeripheralConnection(target)
        } else { event?(.disconnected) }
    }

    package func centralManagerDidUpdateState(_ central: CBCentralManager) {
        event?(.adapter(central.state, CBManager.authorization))
    }

    package func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                               advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard central.isScanning, !closing else { return }
        let id = peripheral.identifier
        let index = candidates.firstIndex { $0.id == id }
        let old = index.map { candidates[$0] }
        let manufacturer = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data
        let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name ?? old?.name ?? "Unnamed"
        let match = manufacturer?.starts(with: [0x1C, 0x52, 0x80, 0x79]) == true
        let candidate = EarbudCandidate(id: id, name: name.components(separatedBy: .controlCharacters).joined(separator: " "),
                                        signal: RSSI.intValue, matchesModel: match || old?.matchesModel == true,
                                        advertisesService: services.contains(Self.service) || old?.advertisesService == true,
                                        retrieved: old?.retrieved == true)
        if let index { candidates[index] = candidate } else { candidates.append(candidate) }
        peripherals[id] = peripheral
        event?(.candidates(candidates))
    }

    package func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        guard !closing, p === target else { return }
        event?(.connected)
        p.discoverServices(profileOnly ? [Self.service] : nil)
    }
    package func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        guard p === target else { return }
        event?(closing ? .disconnected : .failure(error?.localizedDescription ?? "Connection failed."))
    }
    package func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        guard p === target else { return }
        if closing {
            event?(.disconnected)
        } else if let error {
            let details = error as NSError
            event?(.failure("Bluetooth control link disconnected (CoreBluetooth \(details.domain) error \(details.code))."))
        } else {
            event?(.disconnected)
        }
    }
    package func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        guard !closing, p === target else { return }
        if let error { event?(.failure(error.localizedDescription)); return }
        let services = p.services ?? []
        pending = Set(services.map(ObjectIdentifier.init))
        if services.isEmpty { event?(.inventory(canWrite: false, canNotify: false)) }
        for service in services { p.discoverCharacteristics(nil, for: service) }
    }
    package func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard !closing, p === target, pending.remove(ObjectIdentifier(service)) != nil else { return }
        if let error { event?(.failure(error.localizedDescription)); return }
        let chars = service.characteristics ?? []
        if service.uuid == Self.service {
            let write = chars.first { $0.uuid == Self.command }
            let notify = chars.first { $0.uuid == Self.notifications }
            if notifications == nil || (write?.properties.contains(.writeWithoutResponse) == true && notify?.properties.contains(.notify) == true) {
                command = write
                notifications = notify
            }
        }
        event?(.service(service.uuid.uuidString, chars.map { CharacteristicInfo(uuid: $0.uuid.uuidString, properties: $0.properties) }))
        if pending.isEmpty {
            event?(.inventory(canWrite: command?.properties.contains(.writeWithoutResponse) == true,
                              canNotify: notifications?.properties.contains(.notify) == true))
        }
    }
    package func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor c: CBCharacteristic, error: Error?) {
        guard !closing, p === target, c === notifications else { return }
        if let error { event?(.failure(error.localizedDescription)) }
        else if c.isNotifying { event?(.subscribed) }
        else { event?(.failure("Notification subscription became inactive.")) }
    }
    package func peripheralIsReady(toSendWriteWithoutResponse p: CBPeripheral) {
        if !closing, p === target { event?(.writable) }
    }
    package func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        guard !closing, p === target, c === notifications else { return }
        if let error { event?(.failure(error.localizedDescription)) }
        else if let data = c.value { event?(.value(Array(data))) }
    }
}
