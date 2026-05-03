import MightierCore

public enum FirmwareResponseParser {
    public static let firmwareByteIndex = 9
    public static let flutterFirmwareMarkerIndex = 8
    public static let flutterFirmwareResponseLength = 12

    public static func parseFirmwareByte(from response: [UInt8]) -> UInt8? {
        parseFirmwareByte(
            from: response,
            vendorID: MightyAirProfile.vendorIDConstant,
            productVID: MightyAirProfile.productVIDConstant
        )
    }

    public static func parseFirmwareByte(from response: [UInt8], vendorID: Int, productVID: Int) -> UInt8? {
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

    public static func parseFirmwareVersion(from response: [UInt8]) -> FirmwareVersion? {
        guard let byte = parseFirmwareByte(from: response) else { return nil }
        return FirmwareVersion(major: Int(byte))
    }
}
