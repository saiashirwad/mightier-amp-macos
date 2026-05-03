public enum PresetChannel: Int, CaseIterable, Codable, Equatable, Sendable {
    case a = 0
    case b = 1
    case c = 2
    case d = 3

    public static let mightyAirV1Channels: [PresetChannel] = [.a, .b, .c, .d]
    public static let flutterCompatibilityChannelCount = 7

    public var displayName: String {
        switch self {
        case .a: "A"
        case .b: "B"
        case .c: "C"
        case .d: "D"
        }
    }

    public init(mightyAirV1RawValue: Int) throws {
        guard let channel = PresetChannel(rawValue: mightyAirV1RawValue) else {
            throw PresetProtocolError.invalidChannel(mightyAirV1RawValue)
        }
        self = channel
    }
}
