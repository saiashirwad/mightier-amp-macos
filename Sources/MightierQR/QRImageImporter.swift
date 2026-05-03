import Foundation
import ImageIO
import Vision

public struct QRImageImporter: Sendable {
    public static let defaultMaximumImageBytes = 10 * 1_024 * 1_024
    public static let defaultMaximumImagePixels = 50_000_000

    private let decoder: QRDecoder
    private let maximumImageBytes: Int
    private let maximumImagePixels: Int

    public init(
        decoder: QRDecoder = QRDecoder(),
        maximumImageBytes: Int = Self.defaultMaximumImageBytes,
        maximumImagePixels: Int = Self.defaultMaximumImagePixels
    ) {
        self.decoder = decoder
        self.maximumImageBytes = maximumImageBytes
        self.maximumImagePixels = maximumImagePixels
    }

    public func importPreset(from url: URL) throws -> QRDecodedPreset {
        try validateFileSize(url)
        let data = try Data(contentsOf: url)
        return try importPreset(fromImageData: data)
    }

    public func importPreset(fromImageData data: Data) throws -> QRDecodedPreset {
        try validateImageData(data)
        let payload = try detectSingleQRCodePayload(in: data)
        return try decoder.decode(payload)
    }

    public func detectSingleQRCodePayload(in data: Data) throws -> String {
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]

        let handler = VNImageRequestHandler(data: data, options: [:])
        try handler.perform([request])

        let payloads = (request.results ?? []).compactMap(\.payloadStringValue)
        guard !payloads.isEmpty else {
            throw QRValidationError.noQRCodeFound
        }
        guard payloads.count == 1 else {
            throw QRValidationError.multipleQRCodesFound(payloads.count)
        }
        return payloads[0]
    }

    private func validateFileSize(_ url: URL) throws {
        let values = try url.resourceValues(forKeys: [.fileSizeKey])
        if let fileSize = values.fileSize, fileSize > maximumImageBytes {
            throw QRValidationError.payloadTooLarge(maximum: maximumImageBytes, actual: fileSize)
        }
    }

    private func validateImageData(_ data: Data) throws {
        guard data.count <= maximumImageBytes else {
            throw QRValidationError.payloadTooLarge(maximum: maximumImageBytes, actual: data.count)
        }

        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return
        }
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return
        }
        let width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
        guard width <= 0 || height <= 0 || width <= maximumImagePixels / height else {
            throw QRValidationError.payloadTooLarge(maximum: maximumImagePixels, actual: Int.max)
        }
        let pixels = width * height
        if pixels > maximumImagePixels {
            throw QRValidationError.payloadTooLarge(maximum: maximumImagePixels, actual: pixels)
        }
    }
}
