import CoreImage
import Foundation
import ImageIO
import MightierCore

public struct QRGenerator: Sendable {
    public let profile: any DeviceProfile
    public let firmwareVersion: Int
    public let correctionLevel: String

    public init(
        profile: any DeviceProfile = MightyAirProfile(),
        firmwareVersion: Int = 2,
        correctionLevel: String = "Q"
    ) {
        self.profile = profile
        self.firmwareVersion = firmwareVersion
        self.correctionLevel = correctionLevel
    }

    public func qrString(for preset: Preset) throws -> String {
        let payload = try flutterBinaryPayload(for: preset)
        return profile.qrPrefix + payload.base64EncodedString()
    }

    public func jsonQRString(for preset: Preset) throws -> String {
        try preset.validate(against: profile)
        let data = try JSONEncoder().encode(preset)
        return profile.qrPrefix + data.base64EncodedString()
    }

    public func flutterBinaryPayload(for preset: Preset) throws -> Data {
        try preset.validate(against: profile)
        let encodedPreset = try PresetBinaryEncoder().encode(preset)
        let header = [UInt8(profile.primaryQRDeviceID), UInt8(firmwareVersion)]
        return Data(header + encodedPreset)
    }

    public func makeCIImage(for qrString: String) throws -> CIImage {
        let filter = CIFilter(name: "CIQRCodeGenerator")
        filter?.setValue(Data(qrString.utf8), forKey: "inputMessage")
        filter?.setValue(correctionLevel, forKey: "inputCorrectionLevel")
        guard let output = filter?.outputImage else {
            throw QRGenerationError.coreImageGenerationFailed
        }
        return output
    }

    public func makeScaledCIImage(for qrString: String, minimumSize: CGFloat = 256) throws -> CIImage {
        let image = try makeCIImage(for: qrString)
        let extent = image.extent.integral
        let scale = max(1, floor(minimumSize / max(extent.width, extent.height)))
        return image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    }

    public func makeCGImage(for qrString: String, minimumSize: CGFloat = 256) throws -> CGImage {
        let image = try makeScaledCIImage(for: qrString, minimumSize: minimumSize)
        let context = CIContext(options: [.useSoftwareRenderer: false])
        guard let cgImage = context.createCGImage(image, from: image.extent.integral) else {
            throw QRGenerationError.coreImageGenerationFailed
        }
        return cgImage
    }

    public func makePNGData(for qrString: String, minimumSize: CGFloat = 256) throws -> Data {
        let cgImage = try makeCGImage(for: qrString, minimumSize: minimumSize)
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTTypePNG.identifier as CFString, 1, nil) else {
            throw QRGenerationError.pngEncodingFailed
        }
        CGImageDestinationAddImage(destination, cgImage, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw QRGenerationError.pngEncodingFailed
        }
        return data as Data
    }
}

public enum QRGenerationError: Error, Equatable, Sendable, LocalizedError {
    case coreImageGenerationFailed
    case pngEncodingFailed

    public var errorDescription: String? {
        switch self {
        case .coreImageGenerationFailed:
            "Core Image could not generate a QR code."
        case .pngEncodingFailed:
            "The generated QR image could not be encoded as PNG."
        }
    }
}

private enum UTTypePNG {
    static let identifier = "public.png"
}
