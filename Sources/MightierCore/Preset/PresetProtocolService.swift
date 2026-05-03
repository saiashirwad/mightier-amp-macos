public struct PresetProtocolService: Sendable {
    public let parser: PresetBinaryParser
    public let encoder: PresetBinaryEncoder

    public init(parser: PresetBinaryParser = PresetBinaryParser(), encoder: PresetBinaryEncoder = PresetBinaryEncoder()) {
        self.parser = parser
        self.encoder = encoder
    }

    public func requestPresetDump(channel: PresetChannel) throws -> SysExMessage {
        try SysExMessage(deviceMessageID: Int(DeviceMessageID.requestPreset), payloadByte: channel.rawValue)
    }

    public func selectChannel(_ channel: PresetChannel) throws -> CCMessage {
        try CCMessage(controlNumber: MightyAirProfile.channelChangeCCConstant, value: channel.rawValue)
    }

    public func parsePresetDump(_ data: [UInt8], channel: PresetChannel) throws -> Preset {
        try parser.parse(data, channel: channel)
    }

    public func encodePreset(_ preset: Preset) throws -> [UInt8] {
        try encoder.encode(preset)
    }

    public func saveCurrentPresetCommand(channel: PresetChannel, confirmation: PresetSaveConfirmation, state: inout PresetConfirmationState) throws -> CCMessage {
        try state.consume(confirmation, for: channel)
        return try CCMessage(controlNumber: 127, value: 0x7E)
    }
}
