public enum MIDIValueValidator {
    public static let sevenBitRange = 0...127
    public static let threeBitRange = 0...7
    public static let sixteenBitRange = 0...65_535

    public static func validateSevenBit(_ value: Int, name: String) throws -> UInt8 {
        try validate(value, name: name, range: sevenBitRange)
        return UInt8(value)
    }

    public static func validateThreeBit(_ value: Int, name: String) throws -> UInt8 {
        try validate(value, name: name, range: threeBitRange)
        return UInt8(value)
    }

    public static func validateSixteenBit(_ value: Int, name: String) throws -> UInt16 {
        try validate(value, name: name, range: sixteenBitRange)
        return UInt16(value)
    }

    private static func validate(_ value: Int, name: String, range: ClosedRange<Int>) throws {
        guard range.contains(value) else {
            throw MIDIMessageError.invalidByte(name: name, value: value, range: range)
        }
    }

    public static func clampedSevenBit(_ value: Int) -> UInt8 {
        UInt8(max(sevenBitRange.lowerBound, min(sevenBitRange.upperBound, value)))
    }

    public static func clampedSevenBit(_ value: Double, sourceRange: ClosedRange<Double>) -> UInt8 {
        guard sourceRange.lowerBound < sourceRange.upperBound else {
            return clampedSevenBit(Int(value.rounded()))
        }

        let clampedValue = max(sourceRange.lowerBound, min(sourceRange.upperBound, value))
        let normalized = (clampedValue - sourceRange.lowerBound) / (sourceRange.upperBound - sourceRange.lowerBound)
        return clampedSevenBit(Int((normalized * 127).rounded()))
    }
}
