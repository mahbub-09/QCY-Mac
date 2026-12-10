import Combine
import CoreBluetooth
import Foundation
import RCSP

public enum ConnectionState: String {
    case idle = "Disconnected", starting = "Checking Bluetooth", scanning = "Looking for earbuds"
    case selecting = "Choose earbuds", connecting = "Connecting", subscribing = "Subscribing"
    case ready = "Connected", backoff = "Waiting to reconnect", unavailable = "Bluetooth unavailable"
    case asleep = "Sleeping"
}

// Owned by the menu bar app for its whole lifetime. The link and timers deliver on the main thread.
public final class EarbudSession: ObservableObject {
    @Published public private(set) var state = ConnectionState.idle
    @Published public private(set) var candidates: [EarbudCandidate] = []
    @Published public private(set) var confirmed: NoiseMode?
    @Published public private(set) var confirmedConfiguration: NoiseDeviceState?
    @Published public private(set) var battery: [UInt8]?
    @Published public private(set) var batteryUpdatedAt: Date?
    @Published public private(set) var pending: NoiseMode?
    @Published public private(set) var pendingConfiguration: NoiseConfiguration?
    @Published public private(set) var acknowledged = false
    @Published public private(set) var busy = false
    @Published public private(set) var message: String?
    public private(set) var lastConfirmedANC: NoiseConfiguration?
    public private(set) var lastConfirmedNoisyLevel: NoiseLevel?
    public private(set) var lastConfirmedCommutingLevel: NoiseLevel?

    private let retryDelays: [TimeInterval]
    private let batteryPollingInterval: TimeInterval
    private let makeLink: () -> ControlLink
    private var link: ControlLink?
    private var selected: UUID?
    private var tries = 0
    private var wantsConnection = false
    private var sleeping = false
    private var deadline: Timer?
    private var polling: Timer?
    private var noise: NoiseTransaction?
    private var advancedNoise: AdvancedNoiseTransaction?
    private var batteryRead: BatteryTransaction?
    private var queuedWrite: [UInt8]?
    private var needsBattery = false
    private var nextSequence = UInt8.random(in: .min ... .max)

    public convenience init() { self.init(makeLink: { BluetoothLink() }) }
    init(retryDelays: [TimeInterval] = [2, 5, 15], batteryPollingInterval: TimeInterval = 30, makeLink: @escaping () -> ControlLink) {
        self.retryDelays = retryDelays
        self.batteryPollingInterval = batteryPollingInterval
        self.makeLink = makeLink
    }

    public func connect() {
        clearLink()
        wantsConnection = true
        selected = nil
        tries = 0
        message = nil
        beginAttempt()
    }

    private func beginAttempt() {
        guard wantsConnection, !sleeping else { return }
        state = .starting
        let newLink = makeLink()
        link = newLink
        newLink.event = { [weak self, weak newLink] event in
            guard let self, let newLink, self.link === newLink else { return }
            self.handle(event)
        }
        later(30) { self.failed("Bluetooth did not become ready.") }
        newLink.start()
    }

    public func select(_ candidate: EarbudCandidate) {
        guard state == .selecting, candidates.contains(where: { $0.id == candidate.id }) else { return }
        selected = candidate.id
        connectSelected(candidate.id)
    }

    private func connectSelected(_ id: UUID) {
        state = .connecting
        later(20) { self.failed("Earbud connection or discovery timed out.") }
        link?.connect(id, profileOnly: true)
    }

    public func disconnect() {
        wantsConnection = false
        selected = nil
        clearLink()
        message = nil
        state = .idle
    }

    public func sleep() {
        sleeping = true
        clearLink()
        state = .asleep
    }

    public func wake() {
        guard sleeping else { return }
        sleeping = false
        state = .idle
        if wantsConnection { beginAttempt() }
    }

    private func clearLink() {
        deadline?.invalidate()
        polling?.invalidate()
        polling = nil
        link?.event = nil
        link?.disconnect()
        link = nil
        candidates = []
        confirmed = nil
        confirmedConfiguration = nil
        battery = nil
        batteryUpdatedAt = nil
        resetCommand()
        needsBattery = false
    }

    private func failed(_ reason: String) {
        clearLink()
        message = reason
        guard wantsConnection, selected != nil, !sleeping, tries < retryDelays.count else {
            state = .idle
            wantsConnection = false
            return
        }
        let delay = retryDelays[tries]
        tries += 1
        state = .backoff
        later(delay) { self.beginAttempt() }
    }

    private func later(_ seconds: TimeInterval, _ action: @escaping () -> Void) {
        deadline?.invalidate()
        deadline = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { _ in action() }
    }

    private func handle(_ event: LinkEvent) {
        switch event {
        case .adapter(let adapter, _):
            if adapter == .poweredOn {
                if state == .unavailable {
                    clearLink()
                    beginAttempt()
                    return
                }
                guard state == .starting else { return }
                state = .scanning
                link?.retrieve()
                link?.scan()
                later(10) { self.endScan() }
            } else if adapter != .unknown || state != .starting {
                // Keep the central alive to receive the next powered-on callback.
                deadline?.invalidate()
                polling?.invalidate()
                resetCommand()
                confirmed = nil
                confirmedConfiguration = nil
                battery = nil
                batteryUpdatedAt = nil
                needsBattery = false
                candidates = []
                message = adapter == .unauthorized ? "Allow Bluetooth access in System Settings → Privacy & Security." : "Bluetooth is unavailable."
                state = .unavailable
            }
        case .candidates(let devices):
            guard state == .scanning else { return }
            candidates = devices.filter { $0.matchesModel || $0.name.lowercased().contains("n20") }
        case .connected, .service: break
        case .inventory(let write, let notify):
            guard state == .connecting else { return }
            guard write && notify else { failed("Required A002 characteristics are missing."); return }
            state = .subscribing
            later(10) { self.failed("Notification subscription timed out.") }
            link?.subscribe()
        case .subscribed:
            guard state == .subscribing else { return }
            state = .ready
            message = nil
            needsBattery = true
            polling = Timer.scheduledTimer(withTimeInterval: batteryPollingInterval, repeats: true) { [weak self] _ in
                self?.pollBattery()
            }
            readNoiseConfiguration()
        case .value(let bytes):
            if state == .ready { receive(bytes) }
        case .writable: flush()
        case .disconnected:
            if state != .unavailable { failed("Earbuds disconnected.") }
        case .failure(let msg):
            if state != .unavailable { failed(msg) }
        }
    }

    func endScan() {
        guard state == .scanning else { return }
        link?.stopScan()
        if let selected {
            guard candidates.contains(where: { $0.id == selected }) else { failed("Selected earbuds were not found."); return }
            connectSelected(selected)
        } else if candidates.isEmpty { failed("No matching earbuds found.") }
        else { state = .selecting; message = nil }
    }

    public func setMode(_ mode: NoiseMode) {
        guard state == .ready, !busy, confirmed != mode else { return }
        message = nil
        readNoise(mode)
    }

    /// Shared transport entry point for the experimentally observed advanced settings.
    /// The graphical application intentionally does not expose this in v0.1.0.
    public func setNoiseConfiguration(_ configuration: NoiseConfiguration) {
        guard state == .ready, !busy, confirmedConfiguration != .known(configuration) else { return }
        message = nil
        runAdvancedNoise(configuration)
    }

    public func activateANC() {
        setNoiseConfiguration(lastConfirmedANC ?? .adaptive)
    }

    public func readNoiseConfiguration() {
        guard state == .ready, !busy else { return }
        runAdvancedNoise(nil)
    }

    private func runAdvancedNoise(_ desired: NoiseConfiguration?) {
        let transaction = AdvancedNoiseTransaction(desired: desired, sequence: sequence())
        advancedNoise = transaction
        pendingConfiguration = desired
        enqueue { try transaction.requestBytes() }
    }

    private func sequence() -> UInt8 {
        defer { nextSequence &+= 1 }
        return nextSequence
    }

    private func readNoise(_ desired: NoiseMode?) {
        let transaction = NoiseTransaction(desired: desired, sequence: sequence())
        noise = transaction
        pending = desired
        enqueue { try transaction.requestBytes() }
    }

    public func refreshBattery() { pollBattery() }

    /// Called once for each visible menu panel presentation. A manually disconnected session stays disconnected.
    public func menuPanelDidOpen() { pollBattery() }

    func pollBattery() {
        guard state == .ready else { return }
        guard !busy else {
            if batteryRead == nil { needsBattery = true }
            return
        }
        needsBattery = false
        let transaction = BatteryTransaction(sequence: sequence())
        batteryRead = transaction
        enqueue { try transaction.requestBytes() }
    }

    private func enqueue(_ encode: () throws -> [UInt8]) {
        busy = true
        do {
            queuedWrite = try encode()
            later(10) { self.commandExpired() }
            flush()
        } catch { commandFailed(error.localizedDescription) }
    }

    private func flush() {
        guard state == .ready, let bytes = queuedWrite, let link else { return }
        do {
            if try link.send(bytes) {
                queuedWrite = nil
                later(10) { self.commandExpired() }
            }
        } catch { failed(error.localizedDescription) }
    }

    private func receive(_ bytes: [UInt8]) {
        do {
            if advancedNoise != nil {
                if let reported = try NoiseTransaction.unsolicitedValue(bytes) {
                    let state = NoiseConfiguration.reported(reported)
                    let matchesPending = pendingConfiguration.map { state == .known($0) } ?? false
                    if !matchesPending {
                        confirmedConfiguration = state
                        if case .known(let configuration) = state { remember(configuration) }
                    }
                }
                guard busy, queuedWrite == nil else { return }
                switch try self.advancedNoise?.receive(bytes) {
                case .acknowledged:
                    acknowledged = true
                    later(10) { self.commandExpired() }
                case .confirmed:
                    if let pendingConfiguration {
                        confirmedConfiguration = .known(pendingConfiguration)
                        confirmed = legacyMode(for: pendingConfiguration)
                        remember(pendingConfiguration)
                    }
                    complete()
                case .current(let value):
                    confirmedConfiguration = value
                    if case .known(let configuration) = value {
                        confirmed = legacyMode(for: configuration)
                    }
                    if case .known(let configuration) = value { remember(configuration) }
                    if case .unknown = value { message = "Unrecognized noise configuration reported." }
                    complete()
                case .differentState(let value):
                    confirmedConfiguration = value
                    message = "Earbuds reported a different noise configuration."
                case .rejected(let status): commandFailed("Noise command rejected (status \(status)).")
                case .unexpected: message = "Unexpected noise response."
                default: break
                }
                return
            }
            let report = try NoiseTransaction.unsolicitedValue(bytes)
            // A requested mode can only complete through the transaction's ACK-then-report path.
            if let report {
                confirmedConfiguration = NoiseConfiguration.reported(report)
                if pending == nil || NoiseMode.reported(report) != pending {
                    confirmed = NoiseMode.reported(report)
                }
            }
            guard busy, queuedWrite == nil else { return }
            if noise != nil {
                switch try noise?.receive(bytes) {
                case .acknowledged:
                    acknowledged = true
                    later(10) { self.commandExpired() }
                case .confirmed:
                    confirmed = pending
                    complete()
                case .current(let value):
                    confirmed = NoiseMode.reported(value)
                    confirmedConfiguration = NoiseConfiguration.reported(value)
                    if case .known(let configuration) = confirmedConfiguration { remember(configuration) }
                    if confirmed == nil { message = "Unrecognized noise mode reported." }
                    complete()
                case .rejected(let status): commandFailed("Noise command rejected (status \(status)).")
                case .differentState: message = "Earbuds reported a different mode."
                case .unexpected: message = "Unexpected noise response."
                default: break
                }
            } else if let batteryRead {
                switch try batteryRead.receive(bytes) {
                case .battery(let values): battery = values; batteryUpdatedAt = Date(); complete()
                case .rejected(let status): commandFailed("Battery read rejected (status \(status)).")
                case .unrelated: break
                }
            }
        } catch { message = "Malformed Bluetooth response." }
    }

    func commandExpired() {
        guard busy else { return }
        if pending != nil || pendingConfiguration != nil {
            confirmed = nil
            if pendingConfiguration == nil { confirmedConfiguration = nil }
            commandFailed(acknowledged ? "Mode confirmation timed out." : "Mode acknowledgement timed out.")
        } else { commandFailed("Earbud read timed out.") }
    }

    private func commandFailed(_ reason: String) {
        message = reason
        if batteryRead != nil { battery = nil; batteryUpdatedAt = nil }
        complete()
    }

    private func remember(_ configuration: NoiseConfiguration) {
        switch configuration {
        case .adaptive: lastConfirmedANC = configuration
        case .noisy(let level): lastConfirmedANC = configuration; lastConfirmedNoisyLevel = level
        case .commuting(let level): lastConfirmedANC = configuration; lastConfirmedCommutingLevel = level
        case .normal, .transparency: break
        }
    }

    private func legacyMode(for configuration: NoiseConfiguration) -> NoiseMode {
        switch configuration {
        case .normal: return .normal
        case .transparency: return .transparency
        case .adaptive, .noisy, .commuting: return .anc
        }
    }
    private func resetCommand() {
        noise = nil
        advancedNoise = nil
        batteryRead = nil
        queuedWrite = nil
        busy = false
        acknowledged = false
        pending = nil
        pendingConfiguration = nil
    }
    private func complete() {
        deadline?.invalidate()
        resetCommand()
        if needsBattery { pollBattery() }
    }
}
