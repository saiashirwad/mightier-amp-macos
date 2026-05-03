public enum CherubSysExMessageID {
    public static let rollCall: UInt8 = 0
    public static let deviceSpecific: UInt8 = 7
}

public enum DeviceMessageID {
    public static let requestFirmware: UInt8 = 0
    public static let requestMIDIParameter: UInt8 = 0
    public static let getMIDIParameter: UInt8 = 1
    public static let setMIDIParameter: UInt8 = 2
    public static let requestCurrentCC: UInt8 = 3
    public static let requestCurrentNRPN: UInt8 = 4
    public static let systemControl: UInt8 = 5
    public static let requestPreset: UInt8 = 6
    public static let getPreset: UInt8 = 7
    public static let setPreset: UInt8 = 8
    public static let requestCurrentLoop: UInt8 = 9
    public static let project: UInt8 = 16
    public static let requestManufacturer: UInt8 = 22
    public static let getManufacturer: UInt8 = 23
    public static let setManufacturer: UInt8 = 24
    public static let setPresetName: UInt8 = 32
    public static let nullData: UInt8 = 80
    public static let parameterData: UInt8 = 81
    public static let cabDataSet: UInt8 = 88
    public static let cabDataGet: UInt8 = 89
    public static let crcNameGet: UInt8 = 92
    public static let cabLevelGet: UInt8 = 94
    public static let cabLowCutGet: UInt8 = 96
    public static let cabHighCutGet: UInt8 = 98
    public static let openTapLED: UInt8 = 10
    public static let padRequestCurrentCC: UInt8 = 19
    public static let hardwareTest: UInt8 = 100
    public static let dfuEnter: UInt8 = 102
    public static let systemState: UInt8 = 103
    public static let dfuDataSet: UInt8 = 104
    public static let dfuDataGet: UInt8 = 105
}

public struct SysExMessage: MIDIMessage {
    public let vendorID: UInt16
    public let productVID: UInt16
    public let sysExMessageID: UInt8
    public let deviceMessageID: UInt8
    public let payload: [UInt8]

    public var bytes: [UInt8] {
        [
            0x80,
            0x80,
            MIDIMessageValues.sysExStart,
            0,
            UInt8(vendorID & 0x00FF),
            UInt8((vendorID >> 8) & 0x00FF),
            UInt8(productVID & 0x00FF),
            UInt8((productVID >> 8) & 0x00FF),
            sysExMessageID << 4,
            deviceMessageID
        ] + payload + [0x80, MIDIMessageValues.sysExEnd]
    }

    public init(
        vendorID: Int = MightyAirProfile.vendorIDConstant,
        productVID: Int = MightyAirProfile.productVIDConstant,
        sysExMessageID: Int = Int(CherubSysExMessageID.deviceSpecific),
        deviceMessageID: Int,
        payload: [UInt8]
    ) throws {
        guard !payload.isEmpty else { throw MIDIMessageError.emptySysExPayload }
        self.vendorID = try MIDIValueValidator.validateSixteenBit(vendorID, name: "vendorID")
        self.productVID = try MIDIValueValidator.validateSixteenBit(productVID, name: "productVID")
        self.sysExMessageID = try MIDIValueValidator.validateThreeBit(sysExMessageID, name: "sysExMessageID")
        self.deviceMessageID = try MIDIValueValidator.validateSevenBit(deviceMessageID, name: "deviceMessageID")
        self.payload = try payload.enumerated().map { index, byte in
            try MIDIValueValidator.validateSevenBit(Int(byte), name: "payload[\(index)]")
        }
    }

    public init(
        vendorID: Int = MightyAirProfile.vendorIDConstant,
        productVID: Int = MightyAirProfile.productVIDConstant,
        sysExMessageID: Int = Int(CherubSysExMessageID.deviceSpecific),
        deviceMessageID: Int,
        payloadByte: Int
    ) throws {
        let byte = try MIDIValueValidator.validateSevenBit(payloadByte, name: "payloadByte")
        try self.init(
            vendorID: vendorID,
            productVID: productVID,
            sysExMessageID: sysExMessageID,
            deviceMessageID: deviceMessageID,
            payload: [byte]
        )
    }
}
