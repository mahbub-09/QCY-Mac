import CoreBluetooth
import Darwin
import Foundation
import RCSP
import QCYKit

private func hex(_ bytes: [UInt8]) -> String {
    bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
}

private func describe(_ properties: CBCharacteristicProperties) -> String {
    let labels: [(CBCharacteristicProperties, String)] = [
        (.broadcast, "broadcast"), (.read, "read"), (.writeWithoutResponse, "write without response"),
        (.write, "write"), (.notify, "notify"), (.indicate, "indicate"),
        (.authenticatedSignedWrites, "signed writes"), (.extendedProperties, "extended properties"),
        (.notifyEncryptionRequired, "encrypted notify"), (.indicateEncryptionRequired, "encrypted indicate")
    ]
    return String(format: "0x%04lx", properties.rawValue) + " " +
        labels.filter { properties.contains($0.0) }.map(\.1).joined(separator: ", ")
}

private final class Discovery {
    enum Phase { case starting, scanning, selecting, connecting, services, characteristics, consent, subscribing, listening, waitingToWrite, awaitingBattery, awaitingNoise, choosingNoise, closing }
    enum Mode: String { case status, scan, battery, noise, inspect }
    private let mode: Mode
    private let link = BluetoothLink()
    private var hasService = false
    private var transaction: BatteryTransaction?
    private var usesProtocol: Bool { mode == .battery || mode == .noise || mode == .inspect }
    private var noise: AdvancedNoiseTransaction?
    private var nextSequence = UInt8.random(in: .min ... .max)
    private var sentAt: TimeInterval = 0
    private var ackAt: TimeInterval?
    private var lastReportedState: NoiseDeviceState?
    private var phase = Phase.starting
    private var timer: Timer?
    private var signals: [DispatchSourceSignal] = []
    private var candidates: [EarbudCandidate] = []
    private var result: Int32 = 0
    private let startedAt = ProcessInfo.processInfo.systemUptime
    private var selectedIdentifier: UUID?
    private var connectedAt: TimeInterval?
    private func elapsed() -> String {
        String(format: "session %.1f s; BLE %.1f s", ProcessInfo.processInfo.systemUptime - startedAt,
               connectedAt.map { ProcessInfo.processInfo.systemUptime - $0 } ?? 0)
    }

    init(mode: Mode) { self.mode = mode }

    func start() {
        for number in [SIGINT, SIGTERM] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { [weak self] in self?.finish("Interrupted.", code: 128 + number) }
            source.resume()
            signals.append(source)
        }
        link.event = { [weak self] event in self?.handle(event) }
        link.start()
        timeout(30, "Waiting for Bluetooth authorization or availability timed out.")
    }

    private func after(_ seconds: Double, _ action: @escaping () -> Void) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { _ in action() }
    }

    private func timeout(_ seconds: Double, _ message: String) {
        after(seconds) { self.finish(message, code: 1) }
    }

    private func finish(_ message: String, code: Int32 = 0) {
        guard phase != .closing else { return }
        print(message)
        phase = .closing
        result = code
        timer?.invalidate()
        after(5) {
            print("Timed out waiting for disconnection confirmation.")
            exit(code == 0 ? 1 : code)
        }
        print("Local cancellation requested · \(elapsed())")
        link.disconnect()
    }

    private func adapter(_ state: CBManagerState, authorization: CBManagerAuthorization) {
        let auth: String
        switch authorization {
        case .allowedAlways: auth = "allowed"
        case .denied: auth = "denied"
        case .restricted: auth = "restricted"
        case .notDetermined: auth = "undetermined"
        @unknown default: auth = "unknown"
        }
        print("Authorization: \(auth)")
        guard phase != .closing else { return }
        switch state {
        case .poweredOn:
            guard phase == .starting else { return }
            print("Bluetooth is powered on.")
            guard mode != .status else { finish("Status check complete."); return }
            phase = .scanning
            print("Scanning for 10 seconds…")
            link.scan()
            if mode == .inspect || mode == .noise {
                link.retrieve()
                print("Included system-connected A002 peripherals; retrieval alone does not verify the model.")
            }
            after(10) { self.chooseTarget() }
        case .unknown, .resetting:
            if phase == .starting { print("Waiting for Bluetooth state…") }
            else { finish("Bluetooth state changed during the session.", code: 1) }
        case .poweredOff: finish("Bluetooth is powered off.", code: 1)
        case .unauthorized: finish("Bluetooth access is unavailable. Check Privacy & Security → Bluetooth.", code: 1)
        case .unsupported: finish("Bluetooth LE is unsupported.", code: 1)
        @unknown default: finish("Unrecognized Bluetooth state.", code: 1)
        }
    }

    private func prompt(_ message: String, phase expected: Phase, reply: @escaping (String) -> Void) {
        phase = expected
        print(message)
        timeout(expected == .choosingNoise ? 300 : 60, "Selection timed out.")
        DispatchQueue.global().async {
            let line = readLine()?.trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async {
                guard self.phase == expected else { return }
                guard let line, !line.isEmpty else { self.finish("Session ended."); return }
                reply(line)
            }
        }
    }

    private func chooseTarget() {
        link.stopScan()
        guard !candidates.isEmpty else { finish("No peripherals found."); return }
        if usesProtocol && mode != .inspect && mode != .noise {
            candidates = candidates.filter(\.matchesModel)
            guard !candidates.isEmpty else { finish("No N20 Pro model advertisement found.", code: 1); return }
            print(mode == .noise ? "Select your N20 Pro to read its current mode." : "Select your N20 Pro for one battery query.")
        }
        if mode == .inspect || mode == .noise {
            candidates = candidates.filter { $0.matchesModel || $0.retrieved }
            guard !candidates.isEmpty else { finish("No model advertisement or retrieved A002 peripheral available.", code: 1); return }
            print("Choose only the N20 Pro you recognize. Retrieval is not model verification.")
        }
        for (i, candidate) in candidates.enumerated() {
            let name = candidate.name
            let possible = candidate.advertisesService || ["qcy", "melobuds", "n20"].contains { name.lowercased().contains($0) }
            let hint = candidate.retrieved ? " (retrieved from CoreBluetooth, model not verified)" : candidate.matchesModel ? " (QCY N20 Pro product ID 8079)" : (possible ? " (possible QCY)" : "")
            print("\(i + 1). \(name)\(hint)")
        }
        prompt("Enter one device number to connect, or press Return to quit.", phase: .selecting) { input in
            guard let index = Int(input), (1...self.candidates.count).contains(index) else {
                self.finish("Invalid selection.", code: 1)
                return
            }
            self.phase = .connecting
            self.timeout(15, "Connection timed out.")
            self.selectedIdentifier = self.candidates[index - 1].id
            self.link.connect(self.candidates[index - 1].id, profileOnly: self.usesProtocol)
        }
    }

    private func handle(_ event: LinkEvent) {
        switch event {
        case .disconnected:
            print("Disconnected · \(elapsed()) · local cancellation: \(phase == .closing)")
            exit(phase == .closing ? result : 1)
        default: guard phase != .closing else { return }
        }
        switch event {
        case .adapter(let state, let authorization): adapter(state, authorization: authorization)
        case .candidates(let devices): candidates = devices
        case .connected:
            connectedAt = ProcessInfo.processInfo.systemUptime
            print("BLE connected · \(elapsed())")
            phase = .services
            timeout(20, "Discovery timed out.")
        case .service(let uuid, let chars):
            print("Service \(uuid)")
            if uuid == "A002" { hasService = true }
            for c in chars { print("  \(c.uuid)  \(describe(c.properties))") }
        case .inventory(let write, let notify):
            print("A002 service: \(hasService ? "present" : "absent")")
            print("0001 write without response: \(write), 0002 notify: \(notify)")
            if usesProtocol {
                guard write && notify else { finish("Required A002 characteristics or properties missing.", code: 1); return }
                subscribe()
            } else if notify {
                prompt("Type subscribe to observe A002/0002 for 10 seconds, or press Return to disconnect.", phase: .consent) { input in
                    if input == "subscribe" { self.subscribe() } else { self.finish("Discovery complete.") }
                }
            } else { finish("Discovery complete.") }
        case .subscribed:
            if usesProtocol {
                print("Subscribed to A002/0002.")
                if mode == .inspect { prepareInspectBattery() }
                else { prepareWrite(desired: nil) }
            } else {
                phase = .listening
                print("Subscribed. Observing for 10 seconds.")
                after(10) { self.finish("Observation complete.") }
            }
        case .writable: sendWhenReady()
        case .value(let bytes): receive(bytes)
        case .failure(let message): finish(message, code: 1)
        case .disconnected: break
        }
    }

    private func subscribe() {
        phase = .subscribing
        timeout(10, "Notification subscription timed out.")
        link.subscribe()
    }

    private func prepareWrite(desired: NoiseConfiguration?) {
        if mode == .noise {
            noise = AdvancedNoiseTransaction(desired: desired, sequence: nextSequence)
            nextSequence &+= 1
        }
        phase = .waitingToWrite
        timeout(10, "Write capacity timed out before transmission.")
        sendWhenReady()
    }

    private func prepareInspectBattery() {
        noise = nil
        phase = .waitingToWrite
        timeout(10, "Write capacity timed out.")
        sendWhenReady()
    }

    private func chooseInspect() {
        noise = nil
        transaction = nil
        prompt("Read-only: battery | read | retrieve | observe (60 seconds, no writes). Return disconnects. · \(elapsed())", phase: .choosingNoise) { input in
            switch input {
            case "battery": self.prepareInspectBattery()
            case "read":
                self.noise = AdvancedNoiseTransaction(desired: nil, sequence: self.nextSequence)
                self.nextSequence &+= 1
                self.phase = .waitingToWrite
                self.timeout(10, "Write capacity timed out.")
                self.sendWhenReady()
            case "retrieve":
                let result = self.link.retrieve(knownIdentifiers: self.selectedIdentifier.map { [$0] } ?? [])
                print("Retrieval: system A002 connected \(result.connected); selected known identifier matches \(result.known) · \(self.elapsed())")
                self.chooseInspect()
            case "observe":
                self.phase = .listening
                self.after(60) { print("Observation complete · \(self.elapsed())"); self.chooseInspect() }
            default: self.chooseInspect()
            }
        }
    }

    private func chooseNoise() {
        prompt("Noise control: battery | read | normal | transparency | adaptive | noisy 1|2|3 | commuting 1|2|3. Return disconnects.", phase: .choosingNoise) { input in
            if input == "battery" { self.prepareInspectBattery(); return }
            let words = input.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
            let desired: NoiseConfiguration?
            if words == ["read"] { desired = nil }
            else if words == ["normal"] { desired = .normal }
            else if words == ["transparency"] { desired = .transparency }
            else if words == ["adaptive"] || words == ["anc"] { desired = .adaptive }
            else if words.count == 2, words[0] == "noisy" || words[0] == "commuting" {
                let scene = words[0]
                let level = words[1]
                guard let number = Int(level), let intensity = NoiseLevel(rawValue: number) else {
                    print("Level must be 1, 2 or 3.")
                    self.chooseNoise()
                    return
                }
                desired = scene == "noisy" ? .noisy(intensity) : .commuting(intensity)
            } else {
                print("Unknown selection.")
                self.chooseNoise()
                return
            }
            self.prepareWrite(desired: desired)
        }
    }

    private func sendWhenReady() {
        guard phase == .waitingToWrite else { return }
        do {
            let bytes: [UInt8]
            if let noise {
                bytes = try noise.requestBytes()
            } else {
                let request = BatteryTransaction()
                transaction = request
                bytes = try request.requestBytes()
            }
            guard try link.send(bytes) else { return }
            if let noise {
                phase = .awaitingNoise
                ackAt = nil
                timeout(10, noise.desired == nil ? "State read timed out." : "Command acknowledgement timed out.")
            } else {
                phase = .awaitingBattery
                timeout(10, "Timed out waiting for a valid matching battery reply.")
            }
            sentAt = ProcessInfo.processInfo.systemUptime
            if let configuration = noise?.desired {
                print("Requested: \(configuration.description) · previous reported state: \(lastReportedState.map(describeState) ?? "unknown")")
            }
            print("Timing · \(elapsed())")
            print(String(format: "TX A002/0001 · sequence %02X · %@", bytes[7], hex(bytes)))
        } catch {
            finish("Could not send the request: \(error)", code: 1)
        }
    }

    private func receive(_ bytes: [UInt8]) {
        if phase == .awaitingNoise {
            receiveNoise(bytes)
            return
        }
        if phase == .awaitingBattery, let transaction {
            do {
                switch try transaction.receive(bytes) {
                case .unrelated: print("Ignored unrelated notification.")
                case .rejected(let status): finish("Battery request returned status \(status).", code: 1)
                case .battery(let fields):
                    print("RX A002/0002  \(hex(bytes))")
                    print("Battery bytes: \(hex(fields)) (decimal \(fields.map(String.init).joined(separator: ", ")))")
                    if mode == .inspect { chooseInspect() }
                    else if mode == .noise { chooseNoise() }
                    else { finish("Matched battery response.") }
                }
            } catch {
                print("Ignored malformed notification: \(error)")
            }
            return
        }
        if phase == .listening { print("Notification received (\(bytes.count) bytes).") }
    }
    private func receiveNoise(_ bytes: [UInt8]) {
        let ms = (ProcessInfo.processInfo.systemUptime - sentAt) * 1000
        let evidence = String(format: "+%.1f ms  ", ms) + hex(bytes)
        do {
            switch try noise?.receive(bytes) {
            case .current(let state):
                lastReportedState = state
                print("Current configuration: \(describeState(state))  \(evidence)")
                if mode == .inspect { chooseInspect() } else { chooseNoise() }
            case .acknowledged:
                let timestamp = ProcessInfo.processInfo.systemUptime
                ackAt = timestamp
                let latency = (timestamp - sentAt) * 1000
                print(String(format: "ACK status 00 · ACK latency %.1f ms  RX A002/0002 %@", latency, hex(bytes)))
                timeout(10, "State confirmation timed out after acknowledgement.")
            case .confirmed:
                if let desired = noise?.desired { lastReportedState = .known(desired) }
                let stateLatency = (ProcessInfo.processInfo.systemUptime - sentAt) * 1000
                let ackLatency = ((ackAt ?? sentAt) - sentAt) * 1000
                print(String(format: "State notification confirmed %@ · ACK %.1f ms · state %.1f ms · RX A002/0002 %@", noise?.desired?.description ?? "configuration", ackLatency, stateLatency, hex(bytes)))
                chooseNoise()
            case .differentState(let value):
                finish("State mismatch. Requested \(noise?.desired?.description ?? "configuration"), device reported \(describeState(value)) [\(hex(bytes))].", code: 1)
            case .rejected(let status):
                finish("Command rejected (status \(status))  \(evidence)", code: 1)
            case .unexpected:
                print("Unexpected response  \(evidence)")
            case .unrelated, nil:
                print("Ignored unrelated notification.")
            }
        } catch {
            print("Malformed notification: \(error)")
        }
    }

    private func describeState(_ state: NoiseDeviceState) -> String {
        switch state {
        case .known(let configuration): return configuration.description + " [\(hex(configuration.value))]"
        case .unknown(let value): return "Unknown [\(hex(value))]"
        }
    }

}

let arguments = Array(CommandLine.arguments.dropFirst())
private let selectedMode = arguments.first.flatMap(Discovery.Mode.init(rawValue:))
guard arguments.count == 1, selectedMode != nil else {
    print("Usage: qcy-discovery status | scan | battery | noise | inspect\ninspect retrieves system-connected A002 peripherals, requires explicit selection, and allows only battery/current-state reads and idle observation.\nnoise connects to the selected N20 Pro, reads its full item 17 state, then accepts: read, normal, transparency, adaptive, noisy 1|2|3, commuting 1|2|3. Each setting requires a success ACK and matching independent state notification. 'anc' remains an alias for Adaptive. battery sends one query after selection; status checks Bluetooth; scan lists devices.")
    exit(arguments.isEmpty || arguments == ["--help"] ? 0 : 2)
}
private let discovery = Discovery(mode: selectedMode!)
discovery.start()
RunLoop.main.run()
