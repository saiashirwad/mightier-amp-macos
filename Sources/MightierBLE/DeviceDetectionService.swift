import Foundation
import MightierCore

public enum DeviceDetectionConnectionStep: Equatable, Sendable {
    case requestFirmware
    case requestPreset(index: UInt8)
    case requestManualSystemData
    case requestUSBSettings
}

public enum DeviceDetectionServiceError: Error, Equatable, Sendable {
    case invalidConnectionStep(DeviceDetectionConnectionStep)
}

public struct DeviceDetectionService {
    public static let usbAudioSystemCommand: UInt8 = 67

    public let profileStore: ConnectedDeviceProfileStore?

    public init(profileStore: ConnectedDeviceProfileStore? = nil) {
        self.profileStore = profileStore
    }

    public var connectionSteps: [DeviceDetectionConnectionStep] {
        [
            .requestFirmware,
            .requestPreset(index: 0),
            .requestManualSystemData,
            .requestUSBSettings
        ]
    }

    public func connectionOperations() throws -> [MIDIWriteOperation] {
        try connectionSteps.map(connectionOperation(for:))
    }

    public func connectionOperation(for step: DeviceDetectionConnectionStep) throws -> MIDIWriteOperation {
        switch step {
        case .requestFirmware:
            return MIDIWriteOperation(
                packet: BLEMIDIPacket(bytes: Self.firmwareRequestBytes()),
                kind: .criticalSysEx
            )
        case let .requestPreset(index):
            return MIDIWriteOperation(message: try sysEx(deviceMessageID: DeviceMessageID.requestPreset, payload: [index]))
        case .requestManualSystemData:
            return MIDIWriteOperation(message: try sysEx(deviceMessageID: DeviceMessageID.requestManufacturer, payload: [0]))
        case .requestUSBSettings:
            return MIDIWriteOperation(
                message: try sysEx(
                    deviceMessageID: DeviceMessageID.systemControl,
                    payload: [Self.usbAudioSystemCommand, 0, 0, 0, 0]
                )
            )
        }
    }

    public func writeConnectionOperation(
        for step: DeviceDetectionConnectionStep,
        to peripheral: PeripheralRepresenting,
        characteristic: CharacteristicRepresenting
    ) throws {
        try MIDIManager.write(connectionOperation(for: step), to: peripheral, characteristic: characteristic)
    }

    public func detect(
        bleName: String?,
        vendorID: Int? = nil,
        productVID: Int? = nil,
        firmwareResponse: [UInt8]
    ) -> ConnectedDeviceProfile {
        let displayName = sanitizedDisplayName(from: bleName)
        let firmwareByte = FirmwareResponseParser.parseFirmwareByte(from: firmwareResponse)

        guard let firmwareByte else {
            let unknown = ConnectedDeviceProfile.unknown(displayName: displayName)
            profileStore?.activate(unknown)
            return unknown
        }

        let profile = MightyAirProfile()
        let matchesBLEName = Self.isMightyAirCompatibleBLEName(displayName, profile: profile)
        let matchesProductIDs = Self.matchesMightyAirProductIDs(vendorID: vendorID, productVID: productVID, profile: profile)

        let connectedProfile: ConnectedDeviceProfile = if matchesBLEName || matchesProductIDs {
            .mightyAir(displayName: displayName, firmwareByte: firmwareByte)
        } else {
            .unknown(displayName: displayName, firmwareByte: firmwareByte)
        }

        profileStore?.activate(connectedProfile)
        return connectedProfile
    }

    public static func firmwareRequestBytes(
        vendorID: Int = MightyAirProfile.vendorIDConstant,
        productVID: Int = MightyAirProfile.productVIDConstant
    ) -> [UInt8] {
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

    public static func isMightyAirCompatibleBLEName(_ name: String?, profile: MightyAirProfile = MightyAirProfile()) -> Bool {
        guard let normalizedName = name?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(), !normalizedName.isEmpty else {
            return false
        }

        return profile.identity.productBLENames.contains { candidate in
            let normalizedCandidate = candidate.uppercased()
            return normalizedName == normalizedCandidate || normalizedName.contains(normalizedCandidate)
        }
    }

    public static func matchesMightyAirProductIDs(
        vendorID: Int?,
        productVID: Int?,
        profile: MightyAirProfile = MightyAirProfile()
    ) -> Bool {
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
