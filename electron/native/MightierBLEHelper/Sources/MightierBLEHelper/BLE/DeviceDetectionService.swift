import Foundation
import MightierCore

enum IncomingPresetChunk: Equatable, Sendable {
    static let payloadLength = 12

    case chunk(presetIndex: UInt8, current: Int, total: Int, header: UInt8, payload: [UInt8])

    init(fullPacketBytes bytes: [UInt8]) throws {
        guard bytes.count >= 6 + Self.payloadLength else {
            throw PresetProtocolError.invalidChunkLength(bytes.count)
        }
        guard bytes[3] == DeviceMessageID.getPreset else {
            throw PresetProtocolError.invalidPresetByte(index: 3, value: bytes[3])
        }
        let header = bytes[5]
        let current = Int(header & 0x0F)
        let total = Int((header & 0xF0) >> 4)
        guard (1...15).contains(total), (0..<total).contains(current) else {
            throw PresetProtocolError.invalidChunkHeader(header)
        }
        self = .chunk(
            presetIndex: bytes[4],
            current: current,
            total: total,
            header: header,
            payload: Array(bytes[6..<(6 + Self.payloadLength)])
        )
    }
}

enum IncomingMIDIMessage: Equatable, Sendable {
    case firmwareResponse([UInt8])
    case presetChunk(IncomingPresetChunk)
    case manufacturerResponse([UInt8])
    case usbConfiguration([UInt8])
    case unknown([UInt8])
}

enum FirmwareResponseParser {
    static let firmwareByteIndex = 9
    static let flutterFirmwareMarkerIndex = 8
    static let flutterFirmwareResponseLength = 12

    static func parseFirmwareByte(from response: [UInt8]) -> UInt8? {
        parseFirmwareByte(
            from: response,
            vendorID: MightyAirProfile.vendorIDConstant,
            productVID: MightyAirProfile.productVIDConstant
        )
    }

    static func parseFirmwareByte(from response: [UInt8], vendorID: Int, productVID: Int) -> UInt8? {
        guard response.count == flutterFirmwareResponseLength,
              response[0] == 0x80,
              response[1] == 0x80,
              response[2] == MIDIMessageValues.sysExStart,
              response[4] == UInt8(vendorID & 0x00FF),
              response[5] == UInt8((vendorID >> 8) & 0x00FF),
              response[6] == UInt8(productVID & 0x00FF),
              response[7] == UInt8((productVID >> 8) & 0x00FF),
              response[flutterFirmwareMarkerIndex] == DeviceMessageID.project,
              response[10] == 0x80,
              response[11] == MIDIMessageValues.sysExEnd
        else { return nil }
        return response[firmwareByteIndex]
    }
}

enum IncomingMIDIMessageParser {
    static func parse(_ bytes: [UInt8]) -> IncomingMIDIMessage? {
        guard bytes.count > 3, bytes[2] & 0xF0 == MIDIMessageValues.sysExStart else { return nil }

        switch bytes[3] {
        case DeviceMessageID.requestFirmware:
            if bytes.indices.contains(10), bytes[9] == DeviceMessageID.systemControl, bytes[10] == DeviceDetectionService.usbAudioSystemCommand {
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

enum DeviceDetectionConnectionStep: Equatable, Sendable {
    case requestFirmware
    case requestPreset(index: UInt8)
    case requestManualSystemData
    case requestUSBSettings
}

enum ConnectedDeviceProfileKind: Equatable, Sendable {
    case mightyAir
    case unknownDevice
}

struct ConnectedDeviceProfile: Equatable, Sendable {
    let kind: ConnectedDeviceProfileKind
    let displayName: String
    let firmwareVersion: FirmwareVersion?
    let rawFirmwareByte: UInt8?
    let identity: DeviceIdentity?
    let supportsFullEditing: Bool

    static func mightyAir(displayName: String, firmwareByte: UInt8) -> ConnectedDeviceProfile {
        let profile = MightyAirProfile()
        return ConnectedDeviceProfile(
            kind: .mightyAir,
            displayName: displayName,
            firmwareVersion: FirmwareVersion(major: Int(firmwareByte)),
            rawFirmwareByte: firmwareByte,
            identity: profile.identity,
            supportsFullEditing: true
        )
    }

    static func unknown(displayName: String, firmwareByte: UInt8? = nil) -> ConnectedDeviceProfile {
        ConnectedDeviceProfile(
            kind: .unknownDevice,
            displayName: displayName,
            firmwareVersion: firmwareByte.map { FirmwareVersion(major: Int($0)) },
            rawFirmwareByte: firmwareByte,
            identity: nil,
            supportsFullEditing: false
        )
    }
}

final class ConnectedDeviceProfileStore {
    private(set) var activeProfile: ConnectedDeviceProfile?

    func activate(_ profile: ConnectedDeviceProfile) {
        activeProfile = profile
    }

    func clear() {
        activeProfile = nil
    }
}

struct DeviceDetectionService {
    static let usbAudioSystemCommand: UInt8 = 67

    let profileStore: ConnectedDeviceProfileStore?

    init(profileStore: ConnectedDeviceProfileStore? = nil) {
        self.profileStore = profileStore
    }

    var connectionSteps: [DeviceDetectionConnectionStep] {
        [.requestFirmware, .requestPreset(index: 0), .requestManualSystemData, .requestUSBSettings]
    }

    func connectionOperations() throws -> [MIDIWriteOperation] {
        try connectionSteps.map(connectionOperation(for:))
    }

    func connectionOperation(for step: DeviceDetectionConnectionStep) throws -> MIDIWriteOperation {
        switch step {
        case .requestFirmware:
            MIDIWriteOperation(packet: BLEMIDIPacket(bytes: Self.firmwareRequestBytes()), kind: .criticalSysEx)
        case let .requestPreset(index):
            MIDIWriteOperation(message: try sysEx(deviceMessageID: DeviceMessageID.requestPreset, payload: [index]))
        case .requestManualSystemData:
            MIDIWriteOperation(message: try sysEx(deviceMessageID: DeviceMessageID.requestManufacturer, payload: [0]))
        case .requestUSBSettings:
            MIDIWriteOperation(
                message: try sysEx(deviceMessageID: DeviceMessageID.systemControl, payload: [Self.usbAudioSystemCommand, 0, 0, 0, 0])
            )
        }
    }

    func detect(bleName: String?, vendorID: Int? = nil, productVID: Int? = nil, firmwareResponse: [UInt8]) -> ConnectedDeviceProfile {
        let displayName = sanitizedDisplayName(from: bleName)
        guard let firmwareByte = FirmwareResponseParser.parseFirmwareByte(from: firmwareResponse) else {
            let unknown = ConnectedDeviceProfile.unknown(displayName: displayName)
            profileStore?.activate(unknown)
            return unknown
        }

        let connectedProfile: ConnectedDeviceProfile
        if Self.isMightyAirCompatibleBLEName(displayName) || Self.matchesMightyAirProductIDs(vendorID: vendorID, productVID: productVID) {
            connectedProfile = .mightyAir(displayName: displayName, firmwareByte: firmwareByte)
        } else {
            connectedProfile = .unknown(displayName: displayName, firmwareByte: firmwareByte)
        }
        profileStore?.activate(connectedProfile)
        return connectedProfile
    }

    static func firmwareRequestBytes(vendorID: Int = MightyAirProfile.vendorIDConstant, productVID: Int = MightyAirProfile.productVIDConstant) -> [UInt8] {
        [
            0x80,
            0x80,
            MIDIMessageValues.sysExStart,
            CherubSysExMessageID.rollCall,
            UInt8(vendorID & 0x00FF),
            UInt8((vendorID >> 8) & 0x00FF),
            UInt8(productVID & 0x00FF),
            UInt8((productVID >> 8) & 0x00FF),
            DeviceMessageID.requestFirmware,
            0x80,
            MIDIMessageValues.sysExEnd
        ]
    }

    static func isMightyAirCompatibleBLEName(_ name: String?, profile: MightyAirProfile = MightyAirProfile()) -> Bool {
        guard let normalizedName = name?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(), !normalizedName.isEmpty else {
            return false
        }
        return profile.identity.productBLENames.contains { candidate in
            let normalizedCandidate = candidate.uppercased()
            return normalizedName == normalizedCandidate || normalizedName.contains(normalizedCandidate)
        }
    }

    static func matchesMightyAirProductIDs(vendorID: Int?, productVID: Int?, profile: MightyAirProfile = MightyAirProfile()) -> Bool {
        vendorID == profile.identity.vendorID && productVID == profile.identity.productVID
    }

    private func sysEx(deviceMessageID: UInt8, payload: [UInt8]) throws -> SysExMessage {
        try SysExMessage(deviceMessageID: Int(deviceMessageID), payload: payload)
    }

    private func sanitizedDisplayName(from bleName: String?) -> String {
        let trimmedName = bleName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmedName.isEmpty ? "Unknown Mighty Device" : trimmedName
    }
}

extension ConnectedDeviceProfile {
    func protocolPayload(deviceId: UUID) -> DeviceProfilePayload {
        let identity = identity ?? MightyAirProfile().identity
        return DeviceProfilePayload(
            deviceId: deviceId.uuidString,
            productName: displayName,
            productStringId: identity.productStringID,
            vendorId: identity.vendorID,
            productVid: identity.productVID,
            firmwareByte: rawFirmwareByte.map(Int.init),
            channels: kind == .mightyAir ? MightyAirProfile().channelsCount : 0,
            effectsChainLength: kind == .mightyAir ? MightyAirProfile().effectsChainLength : 0,
            midiServiceUUID: MightierBLEConstants.midiServiceUUID,
            midiCharacteristicUUID: MightierBLEConstants.midiCharacteristicUUID
        )
    }
}
