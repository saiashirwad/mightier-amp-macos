import Foundation
import MightierCore

public enum MIDIWriteKind: Equatable, Sendable {
    case realtimeControlChange
    case criticalSysEx
}

public struct MIDIWriteOperation: Equatable, Sendable {
    public let packet: BLEMIDIPacket
    public let kind: MIDIWriteKind

    public var data: Data {
        Data(packet.bytes)
    }

    public init(packet: BLEMIDIPacket, kind: MIDIWriteKind) {
        self.packet = packet
        self.kind = kind
    }

    public init(message: CCMessage) {
        self.init(packet: BLEMIDIPacket(message), kind: .realtimeControlChange)
    }

    public init(message: SysExMessage) {
        self.init(packet: BLEMIDIPacket(message), kind: .criticalSysEx)
    }
}
