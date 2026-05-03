import Foundation
import MightierCore

public struct QRDecodedPreset: Equatable, Sendable {
    public enum Format: Equatable, Sendable {
        case flutterBinary(deviceID: Int, firmwareVersion: Int)
        case presetJSON
        case presetExportJSON
    }

    public let preset: Preset
    public let format: Format

    public init(preset: Preset, format: Format) {
        self.preset = preset
        self.format = format
    }
}

public struct QRDecoder: Sendable {
    private let validation: QRValidation
    private let jsonDecoder: JSONDecoder

    public init(validation: QRValidation = QRValidation()) {
        self.validation = validation
        self.jsonDecoder = JSONDecoder()
    }

    public func decode(_ qrString: String) throws -> QRDecodedPreset {
        let payload = try validation.decodeBase64Payload(from: qrString)
        if let jsonResult = try decodeJSONPayload(payload) {
            return jsonResult
        }
        return try decodeBinaryPayload(payload)
    }

    public func decodePayload(_ payload: Data) throws -> QRDecodedPreset {
        try validation.validatePayloadSize(payload)
        if let jsonResult = try decodeJSONPayload(payload) {
            return jsonResult
        }
        return try decodeBinaryPayload(payload)
    }

    private func decodeJSONPayload(_ payload: Data) throws -> QRDecodedPreset? {
        guard payload.first == UInt8(ascii: "{") else { return nil }
        do {
            let export = try jsonDecoder.decode(PresetExport<Preset>.self, from: payload)
            guard export.type == "preset-single" else {
                throw QRValidationError.invalidPresetJSON("Expected preset-single export wrapper.")
            }
            try validation.validatePreset(export.data)
            return QRDecodedPreset(preset: export.data, format: .presetExportJSON)
        } catch let error as QRValidationError {
            throw error
        } catch {
            do {
                let preset = try jsonDecoder.decode(Preset.self, from: payload)
                try validation.validatePreset(preset)
                return QRDecodedPreset(preset: preset, format: .presetJSON)
            } catch let nestedError as QRValidationError {
                throw nestedError
            } catch {
                throw QRValidationError.invalidPresetJSON(String(describing: error))
            }
        }
    }

    private func decodeBinaryPayload(_ payload: Data) throws -> QRDecodedPreset {
        let header = try validation.validateBinaryHeader(payload)
        do {
            let preset = try PresetBinaryParser().parse(
                header.presetData,
                channel: .a,
                productID: validation.profile.identity.productStringID,
                version: 1
            )
            try validation.validatePreset(preset)
            return QRDecodedPreset(
                preset: preset,
                format: .flutterBinary(deviceID: header.deviceID, firmwareVersion: header.firmwareVersion)
            )
        } catch let error as QRValidationError {
            throw error
        } catch {
            throw QRValidationError.invalidPresetBinary(String(describing: error))
        }
    }
}
