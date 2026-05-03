import Foundation
import MightierCore

public enum QRValidationError: Error, Equatable, Sendable, LocalizedError, CustomStringConvertible {
    case unsupportedPrefix(String)
    case invalidBase64
    case payloadTooLarge(maximum: Int, actual: Int)
    case encodedPayloadTooLarge(maximumCharacters: Int, actualCharacters: Int)
    case payloadTooShort(minimum: Int, actual: Int)
    case wrongDeviceID(Int)
    case wrongFirmwareVersion(Int)
    case invalidPresetJSON(String)
    case invalidPresetBinary(String)
    case noQRCodeFound
    case multipleQRCodesFound(Int)

    public var description: String { errorDescription ?? "QR validation failed." }

    public var errorDescription: String? {
        switch self {
        case .unsupportedPrefix(let prefix):
            "Unsupported QR prefix: \(prefix)."
        case .invalidBase64:
            "The QR payload is not valid base64."
        case .payloadTooLarge(let maximum, let actual):
            "The QR payload is too large (\(actual) bytes, max \(maximum))."
        case .encodedPayloadTooLarge(let maximumCharacters, let actualCharacters):
            "The QR payload is too large (\(actualCharacters) encoded characters, max \(maximumCharacters))."
        case .payloadTooShort(let minimum, let actual):
            "The QR payload is too short (\(actual) bytes, expected at least \(minimum))."
        case .wrongDeviceID(let id):
            "This QR preset targets unsupported device ID \(id)."
        case .wrongFirmwareVersion(let version):
            "This QR preset targets unsupported firmware version \(version)."
        case .invalidPresetJSON(let detail):
            "The QR JSON preset is invalid. \(detail)"
        case .invalidPresetBinary(let detail):
            "The QR binary preset is invalid. \(detail)"
        case .noQRCodeFound:
            "No QR code was found in the image."
        case .multipleQRCodesFound(let count):
            "Found \(count) QR codes; choose an image with exactly one QR code."
        }
    }
}

public struct QRValidation: Sendable {
    public static let defaultMaximumPayloadBytes = 2_048
    public static let supportedFirmwareVersions: Set<Int> = [0, 1, 2]

    public let profile: any DeviceProfile
    public let maximumPayloadBytes: Int
    public let supportedFirmwareVersions: Set<Int>

    public var maximumEncodedPayloadCharacters: Int {
        ((maximumPayloadBytes + 2) / 3) * 4
    }

    public init(
        profile: any DeviceProfile = MightyAirProfile(),
        maximumPayloadBytes: Int = Self.defaultMaximumPayloadBytes,
        supportedFirmwareVersions: Set<Int> = Self.supportedFirmwareVersions
    ) {
        self.profile = profile
        self.maximumPayloadBytes = maximumPayloadBytes
        self.supportedFirmwareVersions = supportedFirmwareVersions
    }

    public func splitPayload(from qrString: String) throws -> String {
        guard qrString.hasPrefix(profile.qrPrefix) else {
            let prefix = qrString.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false).prefix(2).joined(separator: ":")
            throw QRValidationError.unsupportedPrefix(prefix)
        }
        return String(qrString.dropFirst(profile.qrPrefix.count))
    }

    public func decodeBase64Payload(from qrString: String) throws -> Data {
        let base64 = try splitPayload(from: qrString)
        guard base64.count <= maximumEncodedPayloadCharacters else {
            throw QRValidationError.encodedPayloadTooLarge(
                maximumCharacters: maximumEncodedPayloadCharacters,
                actualCharacters: base64.count
            )
        }
        guard let payload = Data(base64Encoded: base64) else {
            throw QRValidationError.invalidBase64
        }
        try validatePayloadSize(payload)
        return payload
    }

    public func validatePayloadSize(_ payload: Data) throws {
        guard payload.count <= maximumPayloadBytes else {
            throw QRValidationError.payloadTooLarge(maximum: maximumPayloadBytes, actual: payload.count)
        }
    }

    public func validateBinaryHeader(_ payload: Data) throws -> (deviceID: Int, firmwareVersion: Int, presetData: [UInt8]) {
        let expectedLength = 2 + PresetDataIndexPlugAir.payloadLength
        guard payload.count >= expectedLength else {
            throw QRValidationError.payloadTooShort(minimum: expectedLength, actual: payload.count)
        }
        guard payload.count == expectedLength else {
            throw QRValidationError.payloadTooLarge(maximum: expectedLength, actual: payload.count)
        }

        let bytes = [UInt8](payload)
        let deviceID = Int(bytes[0])
        do {
            try profile.validateQRDeviceID(deviceID)
        } catch {
            throw QRValidationError.wrongDeviceID(deviceID)
        }

        let firmwareVersion = Int(bytes[1])
        guard supportedFirmwareVersions.contains(firmwareVersion) else {
            throw QRValidationError.wrongFirmwareVersion(firmwareVersion)
        }

        return (deviceID, firmwareVersion, Array(bytes.dropFirst(2)))
    }

    public func validatePreset(_ preset: Preset) throws {
        guard preset.productID == profile.identity.productStringID else {
            throw QRValidationError.wrongDeviceID(-1)
        }
        do {
            try preset.validate(against: profile)
        } catch {
            throw QRValidationError.invalidPresetJSON(String(describing: error))
        }
    }
}
