import MightierCore

public struct IncomingPresetChunk: Equatable, Sendable {
    public static let payloadLength = 12

    public let presetIndex: UInt8
    public let current: Int
    public let total: Int
    public let header: UInt8
    public let payload: [UInt8]
    public var assemblerInput: [UInt8] { [header] + payload }

    public init(presetIndex: UInt8, current: Int, total: Int, payload: [UInt8]) throws {
        guard (1...15).contains(total), (0..<total).contains(current) else {
            throw PresetProtocolError.invalidChunkHeader(Self.safeHeader(total: total, current: current))
        }
        guard payload.count == Self.payloadLength else {
            throw PresetProtocolError.invalidChunkLength(payload.count)
        }
        self.presetIndex = presetIndex
        self.current = current
        self.total = total
        self.header = UInt8((total << 4) | current)
        self.payload = payload
    }

    public init(fullPacketBytes bytes: [UInt8]) throws {
        guard bytes.count >= 6 + Self.payloadLength else {
            throw PresetProtocolError.invalidChunkLength(bytes.count)
        }
        guard bytes[3] == DeviceMessageID.getPreset else {
            throw PresetProtocolError.invalidPresetByte(index: 3, value: bytes[3])
        }

        let chunkHeader = bytes[5]
        self.presetIndex = bytes[4]
        self.current = Int(chunkHeader & 0x0F)
        self.total = Int((chunkHeader & 0xF0) >> 4)
        self.header = chunkHeader
        self.payload = Array(bytes[6..<(6 + Self.payloadLength)])
    }

    private static func safeHeader(total: Int, current: Int) -> UInt8 {
        let safeTotal = min(max(total, 0), 15)
        let safeCurrent = min(max(current, 0), 15)
        return UInt8((safeTotal << 4) | safeCurrent)
    }
}

public enum IncomingMIDIMessage: Equatable, Sendable {
    case firmwareResponse([UInt8])
    case presetChunk(IncomingPresetChunk)
    case manufacturerResponse([UInt8])
    case usbConfiguration([UInt8])
    case unknown([UInt8])
}

public enum IncomingMIDIMessageParser {
    public static func parse(_ bytes: [UInt8]) -> IncomingMIDIMessage? {
        guard bytes.count > 3, bytes[2] & 0xF0 == MIDIMessageValues.sysExStart else {
            return nil
        }

        switch bytes[3] {
        case DeviceMessageID.requestFirmware:
            if bytes.indices.contains(10),
               bytes[9] == DeviceMessageID.systemControl,
               bytes[10] == SysCtrlState.usbAudio {
                return .usbConfiguration(bytes)
            }
            if FirmwareResponseParser.parseFirmwareByte(from: bytes) != nil {
                return .firmwareResponse(bytes)
            }
            return .unknown(bytes)
        case DeviceMessageID.getManufacturer:
            return .manufacturerResponse(bytes)
        case DeviceMessageID.getPreset:
            if let chunk = try? IncomingPresetChunk(fullPacketBytes: bytes) {
                return .presetChunk(chunk)
            }
            return .unknown(bytes)
        default:
            return .unknown(bytes)
        }
    }
}

public enum SysCtrlState {
    public static let usbAudio: UInt8 = 67
}
