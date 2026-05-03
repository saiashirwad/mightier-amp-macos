public protocol DeviceProfile: Sendable {
    var identity: DeviceIdentity { get }
    var channelsCount: Int { get }
    var effectsChainLength: Int { get }
    var amplifierSlotIndex: Int { get }
    var cabinetSlotIndex: Int { get }
    var channelChangeCC: Int { get }
    var primaryQRDeviceID: Int { get }
    var alternateQRDeviceIDs: [Int] { get }
    var qrPrefix: String { get }
    var bleServiceUUID: String { get }
    var bleMIDICharacteristicUUID: String { get }
    var effectsChain: [EffectSlot] { get }
    var effectDefinitionsBySlot: [Int: [EffectDefinition]] { get }

    func validateQRDeviceID(_ deviceID: Int) throws
    func validateQRPrefix(_ prefix: String) throws
}

public extension DeviceProfile {
    func validateQRDeviceID(_ deviceID: Int) throws {
        guard deviceID == primaryQRDeviceID || alternateQRDeviceIDs.contains(deviceID) else {
            throw ValidationError.unsupportedQRDeviceID(deviceID)
        }
    }

    func validateQRPrefix(_ prefix: String) throws {
        guard prefix == qrPrefix else {
            throw ValidationError.unsupportedQRPrefix(prefix)
        }
    }
}
