public struct CCMessage: MIDIMessage {
    public let controlNumber: UInt8
    public let value: UInt8

    public var bytes: [UInt8] {
        [0x80, 0x80, MIDIMessageValues.controlChange, controlNumber, value]
    }

    public init(controlNumber: Int, value: Int) throws {
        self.controlNumber = try MIDIValueValidator.validateSevenBit(controlNumber, name: "controlNumber")
        self.value = try MIDIValueValidator.validateSevenBit(value, name: "value")
    }

    public static func ui(controlNumber: Int, value: Int) throws -> CCMessage {
        try CCMessage(controlNumber: controlNumber, value: Int(MIDIValueValidator.clampedSevenBit(value)))
    }

    public static func ui(controlNumber: Int, value: Double, sourceRange: ClosedRange<Double>) throws -> CCMessage {
        let midiValue = MIDIValueValidator.clampedSevenBit(value, sourceRange: sourceRange)
        return try CCMessage(controlNumber: controlNumber, value: Int(midiValue))
    }
}
