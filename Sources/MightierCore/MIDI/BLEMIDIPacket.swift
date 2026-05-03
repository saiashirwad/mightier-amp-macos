public struct BLEMIDIPacket: Equatable, Sendable {
    public let bytes: [UInt8]

    public init<M: MIDIMessage>(_ message: M) {
        self.bytes = message.bytes
    }

    public init(bytes: [UInt8]) {
        self.bytes = bytes
    }
}
