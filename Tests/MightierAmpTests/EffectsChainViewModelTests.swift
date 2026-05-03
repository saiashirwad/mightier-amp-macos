import Testing
import Foundation
@testable import MightierAmp
@testable import MightierCore
@testable import MightierBLE

@MainActor
@Suite struct EffectsChainViewModelTests {
    
    @Test func chainExposesSevenSlotsInOrder() {
        let profile = MightyAirProfile()
        let preset = Preset(channel: 0, productID: "mighty_plug_air", version: 1, effects: [:])
        let viewModel = EffectsChainViewModel(profile: profile, initialPreset: preset)
        
        #expect(viewModel.slots.count == 7)
        #expect(viewModel.slots.map(\.slot.kind) == [.gate, .efx, .amp, .cabinet, .modulation, .delay, .reverb])
    }
    
    @Test func selectingSlotExposesParameterNamesRangesAndValues() {
        let profile = MightyAirProfile()
        var preset = Preset(channel: 0, productID: "mighty_plug_air", version: 1, effects: [:])
        preset.effects["gate"] = PresetEffect(fxType: 0, enabled: true, parameters: ["threshold": 42.0])
        
        let viewModel = EffectsChainViewModel(profile: profile, initialPreset: preset)
        let gateSlot = viewModel.slots[0]
        
        #expect(gateSlot.parameters.count == 2)
        let thresholdParam = gateSlot.parameters.first { $0.parameter.handle == "threshold" }
        #expect(thresholdParam?.value == 42.0)
        #expect(thresholdParam?.parameter.range == 0.0...100.0)
    }
    
    @Test func ParameterControlSendsOnReleaseOnly() {
        let profile = MightyAirProfile()
        var preset = Preset(channel: 0, productID: "mighty_plug_air", version: 1, effects: [:])
        preset.effects["gate"] = PresetEffect(fxType: 0, enabled: true, parameters: ["threshold": 42.0])
        
        let peripheral = FakePeripheral()
        let characteristic = FakeCharacteristic(properties: [.writeWithoutResponse, .write])
        let clock = FakeClock()
        let scheduler = FakeScheduler()
        let midiManager = MIDIManager(peripheral: peripheral, characteristic: characteristic, clock: clock, scheduler: scheduler)
        
        let viewModel = EffectsChainViewModel(profile: profile, initialPreset: preset, midiManager: midiManager)
        let gateSlot = viewModel.slots[0]
        let thresholdParam = gateSlot.parameters.first { $0.parameter.handle == "threshold" }!
        
        thresholdParam.value = 45.0
        #expect(peripheral.writes.count == 0)
        
        thresholdParam.dragEnded()
        scheduler.flush()
        
        #expect(peripheral.writes.count == 1)
        #expect(peripheral.writes[0].data.count > 0)
        #expect(peripheral.writes[0].data == Data([0x80, 0x80, 0xB0, 23, 57]))
    }
    
    @Test func NonSwitchableSlotsCannotChangeType() {
        let profile = MightyAirProfile()
        let preset = Preset(channel: 0, productID: "mighty_plug_air", version: 1, effects: [:])
        let viewModel = EffectsChainViewModel(profile: profile, initialPreset: preset)
        let ampSlot = viewModel.slots[2]
        
        #expect(!ampSlot.slot.isSwitchable)
        
        let initialDef = ampSlot.currentDefinition
        let anotherDef = ampSlot.availableDefinitions.last!
        
        #expect(throws: ValidationError.invalidEffectSlot(id: ampSlot.id)) {
            try ampSlot.switchType(to: anotherDef)
        }
        
        #expect(ampSlot.currentDefinition.id == initialDef.id)
    }
    
    @Test func typeSwitchingUpdatesDefinitionWhenAllowed() throws {
        let profile = MightyAirProfile()
        let preset = Preset(channel: 0, productID: "mighty_plug_air", version: 1, effects: [:])
        let viewModel = EffectsChainViewModel(profile: profile, initialPreset: preset)
        let efxSlot = viewModel.slots[1]
        
        #expect(efxSlot.slot.isSwitchable)
        
        let anotherDef = efxSlot.availableDefinitions.last!
        try efxSlot.switchType(to: anotherDef)
        
        #expect(efxSlot.currentDefinition.id == anotherDef.id)
    }
    
    @Test func invalidParameterValuesSurfaceValidationErrorsWithoutMIDIWrites() {
        let profile = MightyAirProfile()
        let preset = Preset(channel: 0, productID: "mighty_plug_air", version: 1, effects: [:])
        let peripheral = FakePeripheral()
        let characteristic = FakeCharacteristic(properties: [.writeWithoutResponse, .write])
        let clock = FakeClock()
        let scheduler = FakeScheduler()
        let midiManager = MIDIManager(peripheral: peripheral, characteristic: characteristic, clock: clock, scheduler: scheduler)
        
        let viewModel = EffectsChainViewModel(profile: profile, initialPreset: preset, midiManager: midiManager)
        let gateSlot = viewModel.slots[0]
        let thresholdParam = gateSlot.parameters.first { $0.parameter.handle == "threshold" }!
        
        thresholdParam.value = 150.0
        thresholdParam.dragEnded()
        
        scheduler.flush()
        
        #expect(peripheral.writes.count == 0)
    }
}

private final class FakePeripheral: PeripheralRepresenting, @unchecked Sendable {
    var identifier = UUID()
    var name: String? = "Fake"
    var services: [ServiceRepresenting] = []
    var delegate: PeripheralEventing?
    
    struct Write {
        let data: Data
        let type: BLECharacteristicWriteType
    }
    var writes: [Write] = []
    
    func discoverServices(_ serviceUUIDs: [String]) {}
    func discoverCharacteristics(_ characteristicUUIDs: [String], for service: ServiceRepresenting) {}
    func setNotifyValue(_ enabled: Bool, for characteristic: CharacteristicRepresenting) -> Bool { return true }
    func maximumWriteValueLength(for type: BLECharacteristicWriteType) -> Int { return 20 }
    
    func writeValue(_ data: Data, for characteristic: CharacteristicRepresenting, type: BLECharacteristicWriteType) {
        writes.append(Write(data: data, type: type))
    }
}

private final class FakeCharacteristic: CharacteristicRepresenting, @unchecked Sendable {
    var uuidString = "FakeChar"
    var properties: BLECharacteristicProperties
    var isNotifying = false
    
    init(properties: BLECharacteristicProperties) {
        self.properties = properties
    }
}

private final class FakeClock: MIDIWriteClock, @unchecked Sendable {
    var currentTime: TimeInterval = 0
    var now: TimeInterval { return currentTime }
    func advance(by interval: TimeInterval) {
        currentTime += interval
        onTick?()
    }
    var onTick: (() -> Void)?
}

private final class FakeTask: BLEScheduledTask {
    func cancel() {}
}

private final class FakeScheduler: BLEScheduler, @unchecked Sendable {
    var actions: [() -> Void] = []
    
    @discardableResult
    func schedule(after interval: TimeInterval, _ action: @escaping () -> Void) -> BLEScheduledTask {
        actions.append(action)
        return FakeTask()
    }
    
    func flush() {
        for action in actions {
            action()
        }
        actions.removeAll()
    }
}
