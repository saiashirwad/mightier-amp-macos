public struct FirmwareVersion: Codable, Comparable, CustomStringConvertible, Sendable {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public var description: String {
        "\(major).\(minor).\(patch)"
    }

    public init(major: Int, minor: Int = 0, patch: Int = 0) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    public init(_ rawValue: String) throws {
        let parts = rawValue.split(separator: ".")
        guard !parts.isEmpty, parts.count <= 3 else {
            throw ValidationError.invalidFirmwareVersion(rawValue)
        }

        var numbers: [Int] = []
        for part in parts {
            guard let number = Int(part), number >= 0 else {
                throw ValidationError.invalidFirmwareVersion(rawValue)
            }
            numbers.append(number)
        }

        self.major = numbers[0]
        self.minor = numbers.count > 1 ? numbers[1] : 0
        self.patch = numbers.count > 2 ? numbers[2] : 0
    }

    public static func < (lhs: FirmwareVersion, rhs: FirmwareVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }
}
