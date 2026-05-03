import MightierCore

public enum ConnectedDeviceProfileKind: Equatable, Sendable {
    case mightyAir
    case unknownDevice
}

public struct ConnectedDeviceProfile: Equatable, Sendable {
    public let kind: ConnectedDeviceProfileKind
    public let displayName: String
    public let firmwareVersion: FirmwareVersion?
    public let rawFirmwareByte: UInt8?
    public let identity: DeviceIdentity?
    public let supportsFullEditing: Bool

    public var usesLimitedUIState: Bool {
        !supportsFullEditing
    }

    public static func mightyAir(displayName: String, firmwareByte: UInt8) -> ConnectedDeviceProfile {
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

    public static func unknown(displayName: String, firmwareByte: UInt8? = nil) -> ConnectedDeviceProfile {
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

public final class ConnectedDeviceProfileStore {
    public private(set) var activeProfile: ConnectedDeviceProfile?

    public init(activeProfile: ConnectedDeviceProfile? = nil) {
        self.activeProfile = activeProfile
    }

    public func activate(_ profile: ConnectedDeviceProfile) {
        activeProfile = profile
    }

    public func clear() {
        activeProfile = nil
    }
}
