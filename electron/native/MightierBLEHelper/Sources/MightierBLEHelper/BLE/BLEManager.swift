import Foundation
import MightierCore

final class BLEManager {
    private(set) var state: BLEManagerState
    private(set) var scanResults: [BLEDeviceScanResult] = []
    private(set) var lastError: BLEManagerError?

    var onStateChange: ((BLEManagerState) -> Void)?
    var onScanResult: ((BLEDeviceScanResult) -> Void)?
    var onError: ((BLEManagerError) -> Void)?
    var onMIDIInbound: ((UUID, [UInt8]) -> Void)?
    var onDeviceProfile: ((UUID, ConnectedDeviceProfile) -> Void)?

    private let central: CentralManaging
    private let scheduler: BLEScheduler
    private let detectionService: DeviceDetectionService
    private let midiClock: MIDIWriteClock
    private let queueCapacity: Int
    private var scanTimeoutTask: BLEScheduledTask?
    private var connectionTimeoutTask: BLEScheduledTask?
    private var scannedPeripherals: [UUID: PeripheralRepresenting] = [:]
    private var scanOrder: [UUID] = []
    private var activePeripheral: PeripheralRepresenting?
    private var activeDevice: BLEDeviceScanResult?
    private var connectedCharacteristic: CharacteristicRepresenting?
    private var pendingNotificationCharacteristic: CharacteristicRepresenting?
    private var midiManager: MIDIManager?

    init(
        central: CentralManaging,
        scheduler: BLEScheduler = DispatchBLEScheduler(),
        midiClock: MIDIWriteClock = SystemMIDIWriteClock(),
        detectionService: DeviceDetectionService = DeviceDetectionService(profileStore: ConnectedDeviceProfileStore()),
        queueCapacity: Int = 128
    ) {
        self.central = central
        self.scheduler = scheduler
        self.midiClock = midiClock
        self.detectionService = detectionService
        self.queueCapacity = queueCapacity
        self.state = BLEManager.state(for: central.state)
        self.central.delegate = self
    }

    func startScan(timeout: TimeInterval = 5, allowDuplicates: Bool = true) {
        guard case .poweredOn = state, central.state == .poweredOn else {
            fail(availabilityError() ?? .scanRequiresPoweredOn, nextState: state)
            return
        }

        scanTimeoutTask?.cancel()
        scannedPeripherals.removeAll()
        scanOrder.removeAll()
        scanResults = []
        clearConnectionHandles(cancelQueue: false)
        setState(.scanning(message: "Scanning for Mighty MIDI devices...", devices: []))
        central.scanForPeripherals(withServices: [MightierBLEConstants.midiServiceUUID], allowDuplicates: allowDuplicates)
        scanTimeoutTask = scheduler.schedule(after: timeout) { [weak self] in
            self?.handleScanTimeout()
        }
    }

    func stopScan() {
        scanTimeoutTask?.cancel()
        scanTimeoutTask = nil
        central.stopScan()
        if case .scanning = state {
            setState(.poweredOn(message: "Scan stopped."))
        }
    }

    func connect(to id: UUID, timeout: TimeInterval = 10) {
        guard central.state == .poweredOn else {
            fail(availabilityError() ?? .scanRequiresPoweredOn, nextState: BLEManager.state(for: central.state))
            return
        }
        guard let peripheral = scannedPeripherals[id], let device = scanResults.first(where: { $0.id == id }) else {
            fail(.unknownPeripheral(id), nextState: .disconnected(message: BLEManagerError.unknownPeripheral(id).message))
            return
        }

        scanTimeoutTask?.cancel()
        scanTimeoutTask = nil
        central.stopScan()
        activePeripheral = peripheral
        activeDevice = device
        connectedCharacteristic = nil
        pendingNotificationCharacteristic = nil
        midiManager = nil
        setState(.connecting(message: "Connecting to \(device.name)...", device: device))
        connectionTimeoutTask?.cancel()
        connectionTimeoutTask = scheduler.schedule(after: timeout) { [weak self] in
            self?.handleConnectionTimeout(for: id)
        }
        central.connect(peripheral)
    }

    func disconnect(reason: String = "Disconnected. Ready to reconnect.") {
        scanTimeoutTask?.cancel()
        connectionTimeoutTask?.cancel()
        scanTimeoutTask = nil
        connectionTimeoutTask = nil
        central.stopScan()
        if let activePeripheral {
            central.cancelPeripheralConnection(activePeripheral)
        }
        clearConnectionHandles(cancelQueue: true)
        setState(.disconnected(message: reason))
    }

    @discardableResult
    func send(parameter payload: ParameterCommitPayload) -> Bool {
        guard let midiManager else {
            fail(.writeFailed("No connected MIDI characteristic."), nextState: state)
            return false
        }
        guard let controlNumber = controlNumber(from: payload.parameter) else {
            fail(.writeFailed("Parameter '\(payload.parameter)' does not map to a MIDI CC number."), nextState: state)
            return false
        }
        do {
            return midiManager.send(try CCMessage.ui(controlNumber: controlNumber, value: payload.value, sourceRange: 0...1))
        } catch {
            fail(.writeFailed(error.localizedDescription), nextState: state)
            return false
        }
    }

    @discardableResult
    func select(channel: ChannelID) -> Bool {
        guard let midiManager else {
            fail(.writeFailed("No connected MIDI characteristic."), nextState: state)
            return false
        }
        let value: Int
        switch channel {
        case .a: value = 0
        case .b: value = 1
        case .c: value = 2
        case .d: value = 3
        }
        do {
            return midiManager.send(try CCMessage(controlNumber: MightyAirProfile.channelChangeCCConstant, value: value))
        } catch {
            fail(.writeFailed(error.localizedDescription), nextState: state)
            return false
        }
    }

    func shutdown() {
        disconnect(reason: "Helper shutting down.")
    }

    private func handleScanTimeout() {
        guard case .scanning = state else { return }
        scanTimeoutTask = nil
        central.stopScan()
        if scanResults.isEmpty {
            fail(.scanTimedOut, nextState: .disconnected(message: BLEManagerError.scanTimedOut.message))
        } else {
            setState(.poweredOn(message: "Scan finished with \(scanResults.count) device(s)."))
        }
    }

    private func handleConnectionTimeout(for id: UUID) {
        guard let activePeripheral, activePeripheral.identifier == id else { return }
        connectionTimeoutTask = nil
        central.cancelPeripheralConnection(activePeripheral)
        clearConnectionHandles(cancelQueue: true)
        fail(.connectionTimedOut(id), nextState: .disconnected(message: BLEManagerError.connectionTimedOut(id).message))
    }

    private func handleDiscoveryFailure(_ error: BLEManagerError) {
        if let activePeripheral {
            central.cancelPeripheralConnection(activePeripheral)
        }
        clearConnectionHandles(cancelQueue: true)
        fail(error, nextState: .disconnected(message: error.message))
    }

    private func setState(_ newState: BLEManagerState) {
        state = newState
        onStateChange?(newState)
    }

    private func fail(_ error: BLEManagerError, nextState: BLEManagerState) {
        lastError = error
        onError?(error)
        setState(nextState)
    }

    private func clearConnectionHandles(cancelQueue: Bool) {
        if cancelQueue {
            midiManager?.cancelPendingWritesOnDisconnect()
        }
        activePeripheral = nil
        activeDevice = nil
        connectedCharacteristic = nil
        pendingNotificationCharacteristic = nil
        midiManager = nil
    }

    private func availabilityError() -> BLEManagerError? {
        switch central.state {
        case .poweredOn, .unknown: nil
        case .resetting, .unsupported, .unauthorized, .poweredOff: .bluetoothUnavailable(central.state)
        }
    }

    private func startDetectionHandshake() {
        guard let midiManager else { return }
        do {
            for operation in try detectionService.connectionOperations() {
                _ = midiManager.send(operation)
            }
        } catch {
            fail(.writeFailed(error.localizedDescription), nextState: state)
        }
    }

    private func controlNumber(from parameter: String) -> Int? {
        if let exact = Int(parameter), (0...127).contains(exact) { return exact }
        let digits = parameter.reversed().prefix(while: { $0.isNumber }).reversed()
        guard let value = Int(String(digits)), (0...127).contains(value) else { return nil }
        return value
    }

    private static func state(for centralState: BLECentralState) -> BLEManagerState {
        switch centralState {
        case .unknown: .disconnected(message: "Bluetooth state is unknown.")
        case .resetting: .resetting(message: "Bluetooth is resetting.")
        case .unsupported: .unsupported(message: "Bluetooth LE is not supported on this Mac.")
        case .unauthorized: .unauthorized(message: "Bluetooth permission is required to connect to the amplifier.")
        case .poweredOff: .poweredOff(message: "Bluetooth is powered off.")
        case .poweredOn: .poweredOn(message: "Bluetooth is powered on.")
        }
    }
}

extension BLEManager: CentralManagerEventing {
    func centralManagerDidUpdateState(_ central: CentralManaging) {
        scanTimeoutTask?.cancel()
        connectionTimeoutTask?.cancel()
        scanTimeoutTask = nil
        connectionTimeoutTask = nil
        if central.state != .poweredOn {
            central.stopScan()
            if let activePeripheral {
                central.cancelPeripheralConnection(activePeripheral)
            }
            clearConnectionHandles(cancelQueue: true)
        }
        setState(BLEManager.state(for: central.state))
    }

    func centralManager(_ central: CentralManaging, didDiscover peripheral: PeripheralRepresenting, advertisementName: String?, rssi: Int) {
        guard case .scanning = state else { return }
        let name = advertisementName ?? peripheral.name ?? "Unknown Mighty Device"
        scannedPeripherals[peripheral.identifier] = peripheral
        if !scanOrder.contains(peripheral.identifier) {
            scanOrder.append(peripheral.identifier)
        }
        scanResults = scanOrder.compactMap { id in
            guard let scannedPeripheral = scannedPeripherals[id] else { return nil }
            let previous = scanResults.first(where: { $0.id == id })
            let resultName = id == peripheral.identifier ? name : (previous?.name ?? scannedPeripheral.name ?? "Unknown Mighty Device")
            let resultRSSI = id == peripheral.identifier ? rssi : (previous?.rssi ?? 0)
            return BLEDeviceScanResult(name: resultName, id: id, rssi: resultRSSI)
        }
        if let result = scanResults.first(where: { $0.id == peripheral.identifier }) {
            onScanResult?(result)
        }
        setState(.scanning(message: "Found \(scanResults.count) Mighty MIDI device(s).", devices: scanResults))
    }

    func centralManager(_ central: CentralManaging, didConnect peripheral: PeripheralRepresenting) {
        guard let activeDevice, peripheral.identifier == activeDevice.id else { return }
        connectionTimeoutTask?.cancel()
        connectionTimeoutTask = nil
        activePeripheral = peripheral
        peripheral.delegate = self
        setState(.discovering(message: "Discovering Mighty MIDI service...", device: activeDevice))
        peripheral.discoverServices([MightierBLEConstants.midiServiceUUID])
    }

    func centralManager(_ central: CentralManaging, didFailToConnect peripheral: PeripheralRepresenting, error: Error?) {
        connectionTimeoutTask?.cancel()
        connectionTimeoutTask = nil
        let reason = error?.localizedDescription ?? "Unknown error"
        let managerError = BLEManagerError.connectionFailed(peripheral.identifier, reason)
        clearConnectionHandles(cancelQueue: true)
        fail(managerError, nextState: .disconnected(message: managerError.message))
    }

    func centralManager(_ central: CentralManaging, didDisconnectPeripheral peripheral: PeripheralRepresenting, error: Error?) {
        guard activePeripheral?.identifier == peripheral.identifier || activeDevice?.id == peripheral.identifier else { return }
        connectionTimeoutTask?.cancel()
        connectionTimeoutTask = nil
        let reason = error?.localizedDescription ?? "Peripheral disconnected"
        let managerError = BLEManagerError.disconnected(peripheral.identifier, reason)
        clearConnectionHandles(cancelQueue: true)
        fail(managerError, nextState: .disconnected(message: managerError.message))
    }
}

extension BLEManager: PeripheralEventing {
    func peripheral(_ peripheral: PeripheralRepresenting, didDiscoverServices error: Error?) {
        guard peripheral.identifier == activePeripheral?.identifier, let activeDevice else { return }
        if let error {
            handleDiscoveryFailure(.discoveryFailed(peripheral.identifier, error.localizedDescription))
            return
        }
        guard let midiService = peripheral.services.first(where: { $0.uuidString.lowercased() == MightierBLEConstants.midiServiceUUID }) else {
            handleDiscoveryFailure(.missingMIDIService(peripheral.identifier))
            return
        }
        setState(.discovering(message: "Discovering Mighty MIDI characteristic...", device: activeDevice))
        peripheral.discoverCharacteristics([MightierBLEConstants.midiCharacteristicUUID], for: midiService)
    }

    func peripheral(_ peripheral: PeripheralRepresenting, didDiscoverCharacteristicsFor service: ServiceRepresenting, error: Error?) {
        guard peripheral.identifier == activePeripheral?.identifier, let activeDevice else { return }
        if let error {
            handleDiscoveryFailure(.discoveryFailed(peripheral.identifier, error.localizedDescription))
            return
        }
        guard service.uuidString.lowercased() == MightierBLEConstants.midiServiceUUID else { return }
        guard let midiCharacteristic = service.characteristics.first(where: { $0.uuidString.lowercased() == MightierBLEConstants.midiCharacteristicUUID }) else {
            handleDiscoveryFailure(.missingMIDICharacteristic(peripheral.identifier))
            return
        }
        guard midiCharacteristic.properties.contains(.write) || midiCharacteristic.properties.contains(.writeWithoutResponse) else {
            handleDiscoveryFailure(.midiCharacteristicMissingWriteSupport(peripheral.identifier))
            return
        }
        guard peripheral.setNotifyValue(true, for: midiCharacteristic) else {
            handleDiscoveryFailure(.notificationEnablementFailed(peripheral.identifier))
            return
        }
        pendingNotificationCharacteristic = midiCharacteristic
        setState(.discovering(message: "Enabling Mighty MIDI notifications...", device: activeDevice))
    }

    func peripheral(_ peripheral: PeripheralRepresenting, didUpdateNotificationStateFor characteristic: CharacteristicRepresenting, error: Error?) {
        guard peripheral.identifier == activePeripheral?.identifier,
              let activeDevice,
              pendingNotificationCharacteristic?.uuidString.lowercased() == characteristic.uuidString.lowercased()
        else { return }
        if error != nil || !characteristic.isNotifying {
            handleDiscoveryFailure(.notificationEnablementFailed(peripheral.identifier))
            return
        }
        pendingNotificationCharacteristic = nil
        connectedCharacteristic = characteristic
        let manager = MIDIManager(
            peripheral: peripheral,
            characteristic: characteristic,
            clock: midiClock,
            scheduler: scheduler,
            queueCapacity: queueCapacity
        )
        manager.onWriteError = { [weak self] error in
            if let queueError = error as? MIDIWriteQueueError, case let .full(capacity) = queueError {
                self?.fail(.midiQueueFull(capacity), nextState: self?.state ?? .disconnected(message: "MIDI queue full."))
            } else if (error as? MIDIWriteQueueError) != .cancelled {
                self?.fail(.writeFailed(error.localizedDescription), nextState: self?.state ?? .disconnected(message: "MIDI write failed."))
            }
        }
        midiManager = manager
        setState(.connected(message: "Connected to \(activeDevice.name).", device: activeDevice))
        startDetectionHandshake()
    }

    func peripheral(_ peripheral: PeripheralRepresenting, didUpdateValueFor characteristic: CharacteristicRepresenting, data: Data?, error: Error?) {
        guard peripheral.identifier == activePeripheral?.identifier,
              connectedCharacteristic?.uuidString.lowercased() == characteristic.uuidString.lowercased(),
              error == nil,
              let data
        else { return }
        let bytes = Array(data)
        onMIDIInbound?(peripheral.identifier, bytes)
        if case let .firmwareResponse(response) = IncomingMIDIMessageParser.parse(bytes) {
            let profile = detectionService.detect(bleName: activeDevice?.name ?? peripheral.name, firmwareResponse: response)
            onDeviceProfile?(peripheral.identifier, profile)
        }
    }
}
