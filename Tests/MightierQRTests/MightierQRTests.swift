import CoreGraphics
import Foundation
import ImageIO
import MightierCore
import Testing
@testable import MightierQR

@Suite struct MightierQRTests {
    @Test func moduleName() {
        #expect(MightierQRModule.name == "MightierQR")
        #expect(MightierQRModule.coreModuleName == "MightierCore")
    }

    @Test func generationCreatesFlutterCompatibleQRCodeWithoutInterpolationBlur() throws {
        let generator = QRGenerator()
        let qrString = try generator.qrString(for: Self.fixturePreset(name: "QR Clean"))
        let baseImage = try generator.makeCIImage(for: qrString)
        let scaledImage = try generator.makeScaledCIImage(for: qrString, minimumSize: 280)
        let cgImage = try generator.makeCGImage(for: qrString, minimumSize: 280)

        #expect(qrString.hasPrefix(MightyAirProfile.qrPrefixConstant))
        #expect(baseImage.extent.width > 0)
        #expect(scaledImage.extent.width.truncatingRemainder(dividingBy: baseImage.extent.width) == 0)
        #expect(CGFloat(cgImage.width) == scaledImage.extent.width)
        #expect(CGFloat(cgImage.height) == scaledImage.extent.height)
    }

    @Test func decodingValidatesPrefixAndReturnsPresetBeforeLibraryInsert() throws {
        let preset = Self.fixturePreset(name: "Decoded")
        let decoded = try QRDecoder().decode(try QRGenerator().qrString(for: preset))

        #expect(decoded.preset.productID == MightyAirProfile().identity.productStringID)
        #expect(decoded.preset.channel == 0)
        #expect(decoded.preset.effects.keys.sorted() == ["amp", "cab", "delay", "efx", "gate", "mod", "reverb"])
        #expect(decoded.format == .flutterBinary(deviceID: 11, firmwareVersion: 2))
    }

    @Test func base64JSONRoundTripIsAccepted() throws {
        let preset = Self.fixturePreset(name: "JSON QR")
        let qrString = try QRGenerator().jsonQRString(for: preset)
        let decoded = try QRDecoder().decode(qrString)

        #expect(decoded.preset == preset)
        #expect(decoded.format == .presetJSON)
    }

    @Test func invalidPrefixAndBase64AreRejected() {
        Self.expectQRError(.unsupportedPrefix("https://wrong")) {
            _ = try QRDecoder().decode("https://wrong:CwIA")
        }

        Self.expectQRError(.invalidBase64) {
            _ = try QRDecoder().decode(MightyAirProfile.qrPrefixConstant + "not-base64")
        }
    }

    @Test func wrongDeviceAndFirmwareAreRejected() throws {
        let generator = QRGenerator()
        var payload = [UInt8](try generator.flutterBinaryPayload(for: Self.fixturePreset(name: "Wrong Device")))
        payload[0] = 99
        Self.expectQRError(.wrongDeviceID(99)) {
            _ = try QRDecoder().decode(Self.qrString(payload: Data(payload)))
        }

        payload = [UInt8](try generator.flutterBinaryPayload(for: Self.fixturePreset(name: "Wrong Firmware")))
        payload[1] = 99
        Self.expectQRError(.wrongFirmwareVersion(99)) {
            _ = try QRDecoder().decode(Self.qrString(payload: Data(payload)))
        }
    }

    @Test func invalidPresetJSONIsRejected() {
        let missingEffects = Data("""
        { "channel": 0, "product_id": "mighty_plug_air", "version": 1, "name": "Broken" }
        """.utf8)

        Self.expectQRErrorMatching(.invalidPresetJSON) {
            _ = try QRDecoder().decode(Self.qrString(payload: missingEffects))
        }
    }

    @Test func payloadTooLargeIsRejectedBeforeParsing() {
        let data = Data(repeating: 1, count: QRValidation.defaultMaximumPayloadBytes + 1)
        Self.expectQRError(.payloadTooLarge(maximum: QRValidation.defaultMaximumPayloadBytes, actual: data.count)) {
            _ = try QRDecoder().decode(Self.qrString(payload: data))
        }
    }

    @Test func encodedPayloadTooLargeIsRejectedBeforeBase64Decode() {
        let validation = QRValidation(maximumPayloadBytes: 3)
        let oversizedEncodedPayload = String(repeating: "A", count: validation.maximumEncodedPayloadCharacters + 1)

        Self.expectQRError(.encodedPayloadTooLarge(maximumCharacters: 4, actualCharacters: 5)) {
            _ = try QRDecoder(validation: validation).decode(MightyAirProfile.qrPrefixConstant + oversizedEncodedPayload)
        }
    }

    @Test func binaryPayloadWithTrailingBytesIsRejected() throws {
        var payload = [UInt8](try QRGenerator().flutterBinaryPayload(for: Self.fixturePreset(name: "Trailing Bytes")))
        payload.append(0)

        Self.expectQRError(.payloadTooLarge(maximum: 2 + PresetDataIndexPlugAir.payloadLength, actual: payload.count)) {
            _ = try QRDecoder().decode(Self.qrString(payload: Data(payload)))
        }
    }

    @Test func imageImportUsesVisionToDecodeGeneratedQRCode() throws {
        let preset = Self.fixturePreset(name: "Vision")
        let generator = QRGenerator()
        let png = try generator.makePNGData(for: generator.qrString(for: preset), minimumSize: 320)

        let decoded = try QRImageImporter().importPreset(fromImageData: png)

        #expect(decoded.preset.productID == MightyAirProfile().identity.productStringID)
        #expect(decoded.format == .flutterBinary(deviceID: 11, firmwareVersion: 2))
    }

    @Test func noQRAndMultipleQRAmbiguityAreRejected() throws {
        Self.expectQRError(.noQRCodeFound) {
            _ = try QRImageImporter().importPreset(fromImageData: try Self.blankPNG())
        }

        let generator = QRGenerator()
        let first = try generator.makeCGImage(for: generator.qrString(for: Self.fixturePreset(name: "One")), minimumSize: 220)
        let second = try generator.makeCGImage(for: generator.qrString(for: Self.fixturePreset(name: "Two")), minimumSize: 220)
        Self.expectQRError(.multipleQRCodesFound(2)) {
            _ = try QRImageImporter().importPreset(fromImageData: try Self.compositePNG(first, second))
        }
    }

    @Test func oversizedImageDataIsRejectedBeforeVisionDecode() {
        let importer = QRImageImporter(maximumImageBytes: 4)
        let data = Data(repeating: 0, count: 5)

        Self.expectQRError(.payloadTooLarge(maximum: 4, actual: 5)) {
            _ = try importer.importPreset(fromImageData: data)
        }
    }

    private static func qrString(payload: Data) -> String {
        MightyAirProfile.qrPrefixConstant + payload.base64EncodedString()
    }

    private static func fixturePreset(name: String) -> Preset {
        Preset(
            channel: 0,
            productID: "mighty_plug_air",
            version: 1,
            name: name,
            category: "User",
            effects: [
                "gate": PresetEffect(fxType: 0, enabled: true, parameters: ["threshold": 42, "sustain": 30]),
                "efx": PresetEffect(fxType: 0, enabled: true, parameters: ["var1": 40, "var2": 41, "var3": 42]),
                "amp": PresetEffect(fxType: 0, enabled: true, parameters: ["gain": 45, "level": 60, "bass": 50, "middle": 51, "treble": 52, "tone": 53]),
                "cab": PresetEffect(fxType: 0, enabled: true, parameters: ["gain": 70]),
                "mod": PresetEffect(fxType: 0, enabled: false, parameters: ["rate": 40, "depth": 35, "mix": 30]),
                "delay": PresetEffect(fxType: 0, enabled: false, parameters: ["time": 38, "feedback": 28, "mix": 25]),
                "reverb": PresetEffect(fxType: 0, enabled: true, parameters: ["decay": 45, "damp": 35, "mix": 30])
            ]
        )
    }

    private static func blankPNG() throws -> Data {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(data: nil, width: 240, height: 240, bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw TestImageError.contextCreationFailed
        }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 240, height: 240))
        guard let image = context.makeImage() else { throw TestImageError.contextCreationFailed }
        return try pngData(from: image)
    }

    private static func compositePNG(_ first: CGImage, _ second: CGImage) throws -> Data {
        let width = first.width + second.width + 80
        let height = max(first.height, second.height) + 40
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw TestImageError.contextCreationFailed
        }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.interpolationQuality = .none
        context.draw(first, in: CGRect(x: 20, y: 20, width: first.width, height: first.height))
        context.draw(second, in: CGRect(x: first.width + 60, y: 20, width: second.width, height: second.height))
        guard let image = context.makeImage() else { throw TestImageError.contextCreationFailed }
        return try pngData(from: image)
    }

    private static func pngData(from image: CGImage) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else {
            throw TestImageError.pngEncodingFailed
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw TestImageError.pngEncodingFailed
        }
        return data as Data
    }

    private static func expectQRError(_ expected: QRValidationError, action: () throws -> Void) {
        do {
            try action()
            Issue.record("Expected QR error \(expected)")
        } catch let error as QRValidationError {
            #expect(error == expected)
        } catch {
            Issue.record("Expected QRValidationError, got \(error)")
        }
    }

    private static func expectQRErrorMatching(_ expectedCase: QRErrorCase, action: () throws -> Void) {
        do {
            try action()
            Issue.record("Expected QR error case \(expectedCase)")
        } catch let error as QRValidationError {
            switch (expectedCase, error) {
            case (.invalidPresetJSON, .invalidPresetJSON):
                break
            default:
                Issue.record("Expected QR error case \(expectedCase), got \(error)")
            }
        } catch {
            Issue.record("Expected QRValidationError, got \(error)")
        }
    }

    private enum QRErrorCase {
        case invalidPresetJSON
    }

    private enum TestImageError: Error {
        case contextCreationFailed
        case pngEncodingFailed
    }
}
