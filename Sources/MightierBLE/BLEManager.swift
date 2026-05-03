import Foundation

public final class BLEManager: BLEScanning, BLEConnectionManaging {
    public private(set) var state: BLEManagerState
    public private(set) var scanResults: [BLEDeviceScanResult] = []
    public private(set) var lastError: BLEManagerError?
    public var onStateChange: ((BLEManagerState) -> Void)?
    public var onError: ((BLEManagerError) -> Void)?

    private let central: CentralManaging
    private let scheduler: BLEScheduler
    private var scanTimeoutTask: BLEScheduledTask?
    private var connectionTimeoutTask: BLEScheduledTask?
    private var scannedPeripherals: [UUID: PeripheralRepresenting] = [:]
    private var scanOrder: [UUID] = []
    private var activePeripheral: PeripheralRepresenting?
    private var activeDevice: BLEDeviceScanResult?
    private var connectedCharacteristic: CharacteristicRepresenting?
    private var pendingNotificationCharacteristic: CharacteristicRepresenting?

    public init(central: CentralManaging, scheduler: BLEScheduler = DispatchBLEScheduler()) {
        self.central = central
        self.scheduler = scheduler
        self.state = BLEManager.state(for: central.state)
        self.central.delegate = self
    }

    public func startScan(timeout: TimeInterval = 5) {
        guard case .poweredOn = state, central.state == .poweredOn else {
            fail(.scanRequiresPoweredOn, nextState: state)
            return
        }

        scanTimeoutTask?.cancel()
        scannedPeripherals.removeAll()
        scanOrder.removeAll()
        scanResults = []
        connectedCharacteristic = nil
        pendingNotificationCharacteristic = nil
        activePeripheral = nil
        activeDevice = nil
        setState(.scanning(message: "Scanning for Mighty MIDI devices...", devices: []))
        central.scanForPeripherals(withServices: [MightierBLEConstants.midiServiceUUID], allowDuplicates: true)
        scanTimeoutTask = scheduler.schedule(after: timeout) { [weak self] in
            self?.handleScanTimeout()
        }
    }

    public func stopScan() {
        scanTimeoutTask?.cancel()
        scanTimeoutTask = nil
        central.stopScan()
        if case .scanning = state {
            setState(.poweredOn(message: "Scan stopped."))
        }
    }

    public func connect(to id: UUID, timeout: TimeInterval = 10) {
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
        setState(.connecting(message: "Connecting to \(device.name)...", device: device))
        connectionTimeoutTask?.cancel()
        connectionTimeoutTask = scheduler.schedule(after: timeout) { [weak self] in
            self?.handleConnectionTimeout(for: id)
        }
        central.connect(peripheral)
    }

    public func disconnect() {
        scanTimeoutTask?.cancel()
        connectionTimeoutTask?.cancel()
        scanTimeoutTask = nil
        connectionTimeoutTask = nil
        central.stopScan()

        if let activePeripheral {
            central.cancelPeripheralConnection(activePeripheral)
        }

        activePeripheral = nil
        activeDevice = nil
        connectedCharacteristic = nil
        pendingNotificationCharacteristic = nil
        setState(.disconnected(message: "Disconnected. Ready to reconnect."))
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
        fail(.connectionTimedOut(id), nextState: .disconnected(message: BLEManagerError.connectionTimedOut(id).message))
        self.activePeripheral = nil
        activeDevice = nil
        connectedCharacteristic = nil
        pendingNotificationCharacteristic = nil
    }

    private func handleDiscoveryFailure(_ error: BLEManagerError) {
        if let activePeripheral {
            central.cancelPeripheralConnection(activePeripheral)
        }
        activePeripheral = nil
        activeDevice = nil
        connectedCharacteristic = nil
        pendingNotificationCharacteristic = nil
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

    private static func state(for centralState: BLECentralState) -> BLEManagerState {
        switch centralState {
        case .unknown:
            .disconnected(message: "Bluetooth state is unknown.")
        case .resetting:
            .resetting(message: "Bluetooth is resetting.")
        case .unsupported:
            .unsupported(message: "Bluetooth LE is not supported on this Mac.")
        case .unauthorized:
            .unauthorized(message: "Bluetooth permission is required to connect to the amplifier.")
        case .poweredOff:
            .poweredOff(message: "Bluetooth is powered off.")
        case .poweredOn:
            .poweredOn(message: "Bluetooth is powered on.")
        }
    }
}

extension BLEManager: CentralManagerEventing {
    public func centralManagerDidUpdateState(_ central: CentralManaging) {
        scanTimeoutTask?.cancel()
        connectionTimeoutTask?.cancel()
        scanTimeoutTask = nil
        connectionTimeoutTask = nil
        if central.state != .poweredOn {
            central.stopScan()
            if let activePeripheral {
                central.cancelPeripheralConnection(activePeripheral)
            }
            activePeripheral = nil
            activeDevice = nil
            connectedCharacteristic = nil
            pendingNotificationCharacteristic = nil
        }
        setState(BLEManager.state(for: central.state))
    }

    public func centralManager(
        _ central: CentralManaging,
        didDiscover peripheral: PeripheralRepresenting,
        advertisementName: String?,
        rssi: Int
    ) {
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
        setState(.scanning(message: "Found \(scanResults.count) Mighty MIDI device(s).", devices: scanResults))
    }

    public func centralManager(_ central: CentralManaging, didConnect peripheral: PeripheralRepresenting) {
        guard let activeDevice, peripheral.identifier == activeDevice.id else { return }
        connectionTimeoutTask?.cancel()
        connectionTimeoutTask = nil
        activePeripheral = peripheral
        peripheral.delegate = self
        setState(.discovering(message: "Discovering Mighty MIDI service...", device: activeDevice))
        peripheral.discoverServices([MightierBLEConstants.midiServiceUUID])
    }

    public func centralManager(_ central: CentralManaging, didFailToConnect peripheral: PeripheralRepresenting, error: Error?) {
        connectionTimeoutTask?.cancel()
        connectionTimeoutTask = nil
        let reason = error?.localizedDescription ?? "Unknown error"
        let managerError = BLEManagerError.connectionFailed(peripheral.identifier, reason)
        activePeripheral = nil
        activeDevice = nil
        pendingNotificationCharacteristic = nil
        fail(managerError, nextState: .disconnected(message: managerError.message))
    }

    public func centralManager(_ central: CentralManaging, didDisconnectPeripheral peripheral: PeripheralRepresenting, error: Error?) {
        guard activePeripheral?.identifier == peripheral.identifier || activeDevice?.id == peripheral.identifier else { return }
        connectionTimeoutTask?.cancel()
        connectionTimeoutTask = nil
        let reason = error?.localizedDescription ?? "Peripheral disconnected"
        let managerError = BLEManagerError.disconnected(peripheral.identifier, reason)
        activePeripheral = nil
        activeDevice = nil
        connectedCharacteristic = nil
        pendingNotificationCharacteristic = nil
        fail(managerError, nextState: .disconnected(message: managerError.message))
    }
}

extension BLEManager: PeripheralEventing {
    public func peripheral(_ peripheral: PeripheralRepresenting, didDiscoverServices error: Error?) {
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

    public func peripheral(
        _ peripheral: PeripheralRepresenting,
        didDiscoverCharacteristicsFor service: ServiceRepresenting,
        error: Error?
    ) {
        guard peripheral.identifier == activePeripheral?.identifier, let activeDevice else { return }

        if let error {
            handleDiscoveryFailure(.discoveryFailed(peripheral.identifier, error.localizedDescription))
            return
        }

        guard service.uuidString.lowercased() == MightierBLEConstants.midiServiceUUID else { return }
        guard let midiCharacteristic = service.characteristics.first(where: {
            $0.uuidString.lowercased() == MightierBLEConstants.midiCharacteristicUUID
        }) else {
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

    public func peripheral(
        _ peripheral: PeripheralRepresenting,
        didUpdateNotificationStateFor characteristic: CharacteristicRepresenting,
        error: Error?
    ) {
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
        setState(.connected(message: "Connected to \(activeDevice.name).", device: activeDevice))
    }
}
