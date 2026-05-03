public struct MightyAirProfile: DeviceProfile, Equatable, Sendable {
    public static let midiServiceUUIDConstant = "03b80e5a-ede8-4b33-a751-6ce34ec4c700"
    public static let midiCharacteristicUUIDConstant = "7772e5db-3868-4112-a1a9-f2669d106bf3"
    public static let qrPrefixConstant = "nux://MightyAmp:"
    public static let primaryQRDeviceIDConstant = 11
    public static let alternateQRDeviceIDConstant = 6
    public static let vendorIDConstant = 8721
    public static let productVIDConstant = 48
    public static let channelChangeCCConstant = 49

    public let identity = DeviceIdentity(
        productName: "NUX Mighty Plug/Air",
        productNameShort: "Mighty Plug/Air",
        productStringID: "mighty_plug_air",
        vendorID: MightyAirProfile.vendorIDConstant,
        productVID: MightyAirProfile.productVIDConstant,
        productBLENames: ["NUX MIGHTY PLUG", "NUX MIGHTY AIR", "NUX NGA-10W"]
    )

    public let channelsCount = 7
    public let effectsChainLength = 7
    public let amplifierSlotIndex = 2
    public let cabinetSlotIndex = 3
    public let channelChangeCC = MightyAirProfile.channelChangeCCConstant
    public let primaryQRDeviceID = MightyAirProfile.primaryQRDeviceIDConstant
    public let alternateQRDeviceIDs = [MightyAirProfile.alternateQRDeviceIDConstant]
    public let qrPrefix = MightyAirProfile.qrPrefixConstant
    public let bleServiceUUID = MightyAirProfile.midiServiceUUIDConstant
    public let bleMIDICharacteristicUUID = MightyAirProfile.midiCharacteristicUUIDConstant

    public let effectsChain: [EffectSlot] = [
        EffectSlot(id: 0, kind: .gate, keyName: "gate", isSwitchable: true),
        EffectSlot(id: 1, kind: .efx, keyName: "efx", isSwitchable: true),
        EffectSlot(id: 2, kind: .amp, keyName: "amp", isSwitchable: false),
        EffectSlot(id: 3, kind: .cabinet, keyName: "cab", isSwitchable: false),
        EffectSlot(id: 4, kind: .modulation, keyName: "mod", isSwitchable: true),
        EffectSlot(id: 5, kind: .delay, keyName: "delay", isSwitchable: true),
        EffectSlot(id: 6, kind: .reverb, keyName: "reverb", isSwitchable: true)
    ]

    public let effectDefinitionsBySlot: [Int: [EffectDefinition]]

    public init() {
        self.effectDefinitionsBySlot = MightyAirProfile.defaultEffectDefinitionsBySlot
    }

    public func validateEffectsChain() throws {
        guard effectsChain.count == effectsChainLength else {
            throw ValidationError.invalidEffectSlot(id: effectsChain.count)
        }

        for expectedID in 0..<effectsChainLength {
            guard effectsChain[expectedID].id == expectedID else {
                throw ValidationError.invalidEffectSlot(id: effectsChain[expectedID].id)
            }
        }
    }
}

public extension MightyAirProfile {
    static let defaultEffectDefinitionsBySlot: [Int: [EffectDefinition]] = [
        0: [EffectDefinition(id: 0, slotID: 0, name: "Noise Gate", parameters: [.threshold, .decay])],
        1: [
            EffectDefinition(id: 0, slotID: 1, name: "Touch Wah"),
            EffectDefinition(id: 1, slotID: 1, name: "Uni-Vibe"),
            EffectDefinition(id: 13, slotID: 1, name: "Rose Comp")
        ],
        2: [
            EffectDefinition(id: 0, slotID: 2, name: "Jazz Clean", parameters: [.gain, .master]),
            EffectDefinition(id: 1, slotID: 2, name: "Deluxe Reverb", parameters: [.gain, .master])
        ],
        3: [EffectDefinition(id: 0, slotID: 3, name: "V1960", parameters: [.level])],
        4: [EffectDefinition(id: 0, slotID: 4, name: "PH100")],
        5: [EffectDefinition(id: 0, slotID: 5, name: "Analog Delay")],
        6: [EffectDefinition(id: 0, slotID: 6, name: "Room Reverb")]
    ]
}

private extension EffectParameter {
    static let threshold = EffectParameter(handle: "threshold", displayName: "Threshold", midiCC: 23)
    static let decay = EffectParameter(handle: "decay", displayName: "Decay", midiCC: 24)
    static let gain = EffectParameter(handle: "gain", displayName: "Gain", midiCC: 79)
    static let master = EffectParameter(handle: "master", displayName: "Master", midiCC: 81, isMasterVolume: true)
    static let level = EffectParameter(handle: "level", displayName: "Level")
}
