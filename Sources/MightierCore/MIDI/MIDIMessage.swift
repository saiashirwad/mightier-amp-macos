import Foundation

public protocol MIDIMessage: Equatable, Sendable {
    var bytes: [UInt8] { get }
}

public enum MIDIMessageError: Error, Equatable, Sendable {
    case invalidByte(name: String, value: Int, range: ClosedRange<Int>)
    case emptySysExPayload
}

public enum MIDIMessageValues {
    public static let controlChange: UInt8 = 0xB0
    public static let sysExStart: UInt8 = 0xF0
    public static let sysExEnd: UInt8 = 0xF7
}
