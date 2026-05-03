public struct EffectParameter: Codable, Equatable, Sendable {
    public let handle: String
    public let displayName: String
    public let minimumValue: Double
    public let maximumValue: Double
    public let defaultValue: Double
    public let midiCC: Int?
    public let isMasterVolume: Bool

    public var range: ClosedRange<Double> {
        minimumValue...maximumValue
    }

    public init(
        handle: String,
        displayName: String,
        minimumValue: Double = 0,
        maximumValue: Double = 100,
        defaultValue: Double = 50,
        midiCC: Int? = nil,
        isMasterVolume: Bool = false
    ) {
        self.handle = handle
        self.displayName = displayName
        self.minimumValue = minimumValue
        self.maximumValue = maximumValue
        self.defaultValue = defaultValue
        self.midiCC = midiCC
        self.isMasterVolume = isMasterVolume
    }

    public func validate(_ value: Double) throws {
        guard range.contains(value) else {
            throw ValidationError.invalidParameterValue(handle: handle, value: value, range: range)
        }
    }
}
