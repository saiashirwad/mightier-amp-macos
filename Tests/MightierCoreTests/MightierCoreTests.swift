import Foundation
import Testing
@testable import MightierCore

@Test func moduleName() {
    #expect(MightierCoreModule.name == "MightierCore")
}

@Test func mightyAirProfileExposesSevenSlotChainInFlutterOrder() throws {
    let profile = MightyAirProfile()

    try profile.validateEffectsChain()

    #expect(profile.effectsChain.map(\.kind) == [.gate, .efx, .amp, .cabinet, .modulation, .delay, .reverb])
    #expect(profile.effectsChain.map(\.id) == [0, 1, 2, 3, 4, 5, 6])
    #expect(profile.effectsChain.count == 7)
    #expect(profile.effectsChainLength == 7)
}

@Test func mightyAirProfileDoesNotExposeCompressorOrEQSlots() {
    let kinds = MightyAirProfile().effectsChain.map(\.kind)

    #expect(!kinds.contains(.compressor))
    #expect(!kinds.contains(.eq))
}

@Test func bleUUIDFixturesMatchProfileConstants() throws {
    let fixture: BLEUUIDFixture = try loadFixture("BLEUUIDs")
    let profile = MightyAirProfile()

    #expect(fixture.midiServiceGuid == profile.bleServiceUUID)
    #expect(fixture.midiCharacteristicGuid == profile.bleMIDICharacteristicUUID)
    #expect(fixture.midiServiceGuid == "03b80e5a-ede8-4b33-a751-6ce34ec4c700")
    #expect(fixture.midiCharacteristicGuid == "7772e5db-3868-4112-a1a9-f2669d106bf3")
}

@Test func midiMessageFixturesMatchFlutterByteFormat() throws {
    let ccFixture: CCMessageFixture = try loadFixture("CCMessageFormat")
    let sysExFixture: SysExFixture = try loadFixture("SysExExamples")

    let channelChange = try #require(ccFixture.examples.first { $0.name == "channel-change-to-channel-0" })
    #expect(channelChange.bytes == [0x80, 0x80, 0xB0, 49, 0])

    let bytePayload = try #require(sysExFixture.examples.first { $0.name == "device-specific-message-with-byte-payload" })
    #expect(sysExFixture.vendorID == 8721)
    #expect(sysExFixture.productVID == 48)
    #expect(bytePayload.bytes == [0x80, 0x80, 0xF0, 0, 17, 34, 48, 0, 0, 11, 1, 0x80, 0xF7])
}

@Test func ccMessageFormatsGoldenFlutterBytes() throws {
    let message = try CCMessage(controlNumber: 12, value: 34)

    #expect(message.bytes == [0x80, 0x80, 0xB0, 12, 34])
    #expect(BLEMIDIPacket(message).bytes == [0x80, 0x80, 0xB0, 12, 34])
}

@Test func lowLevelCCMessageRejectsInvalidSevenBitValues() {
    #expect(throws: MIDIMessageError.invalidByte(name: "controlNumber", value: -1, range: 0...127)) {
        try CCMessage(controlNumber: -1, value: 34)
    }
    #expect(throws: MIDIMessageError.invalidByte(name: "value", value: 128, range: 0...127)) {
        try CCMessage(controlNumber: 12, value: 128)
    }
}

@Test func uiFacingMIDIValuesClampToSevenBitRange() throws {
    #expect(try CCMessage.ui(controlNumber: 12, value: -20).bytes == [0x80, 0x80, 0xB0, 12, 0])
    #expect(try CCMessage.ui(controlNumber: 12, value: 200).bytes == [0x80, 0x80, 0xB0, 12, 127])
    #expect(try CCMessage.ui(controlNumber: 12, value: 50.0, sourceRange: 0.0...100.0).bytes == [0x80, 0x80, 0xB0, 12, 64])
}

@Test func sysExMessageUsesFlutterCompatibleFraming() throws {
    let message = try SysExMessage(deviceMessageID: 11, payloadByte: 1)

    #expect(message.bytes == [0x80, 0x80, 0xF0, 0, 17, 34, 48, 0, 0x70, 11, 1, 0x80, 0xF7])
}

@Test func sysExMessageRejectsInvalidLowLevelBytes() {
    #expect(throws: MIDIMessageError.invalidByte(name: "vendorID", value: -1, range: 0...65_535)) {
        try SysExMessage(vendorID: -1, deviceMessageID: 11, payloadByte: 1)
    }
    #expect(throws: MIDIMessageError.invalidByte(name: "productVID", value: 65_536, range: 0...65_535)) {
        try SysExMessage(productVID: 65_536, deviceMessageID: 11, payloadByte: 1)
    }
    #expect(throws: MIDIMessageError.invalidByte(name: "sysExMessageID", value: 8, range: 0...7)) {
        try SysExMessage(sysExMessageID: 8, deviceMessageID: 11, payloadByte: 1)
    }
    #expect(throws: MIDIMessageError.invalidByte(name: "deviceMessageID", value: 128, range: 0...127)) {
        try SysExMessage(deviceMessageID: 128, payloadByte: 1)
    }
    #expect(throws: MIDIMessageError.invalidByte(name: "payloadByte", value: 128, range: 0...127)) {
        try SysExMessage(deviceMessageID: 11, payloadByte: 128)
    }
    #expect(throws: MIDIMessageError.invalidByte(name: "payload[1]", value: 128, range: 0...127)) {
        try SysExMessage(deviceMessageID: 11, payload: [1, 128])
    }
    #expect(throws: MIDIMessageError.invalidByte(name: "payload[1]", value: 247, range: 0...127)) {
        try SysExMessage(deviceMessageID: 11, payload: [1, 0xF7])
    }
    #expect(throws: MIDIMessageError.emptySysExPayload) {
        try SysExMessage(deviceMessageID: 11, payload: [])
    }
}

@Test func sysExMessageAcceptsValidMultiBytePayloads() throws {
    let message = try SysExMessage(deviceMessageID: 11, payload: [1, 2, 127])

    #expect(message.payload == [1, 2, 127])
    #expect(message.bytes == [0x80, 0x80, 0xF0, 0, 17, 34, 48, 0, 0x70, 11, 1, 2, 127, 0x80, 0xF7])
}

@Test func slotIDFixtureMatchesMightyAirProfile() throws {
    let fixture: SlotIDsFixture = try loadFixture("MightyAirSlotIDs")
    let profile = MightyAirProfile()

    #expect(fixture.slots.map(\.id) == profile.effectsChain.map(\.id))
    #expect(fixture.slots.map(\.keyName) == profile.effectsChain.map(\.keyName))
    #expect(fixture.slots.map(\.name) == profile.effectsChain.map { $0.kind.rawValue })
    #expect(fixture.excludedSlots == ["Compressor", "EQ"])
}

@Test func presetExportFixturesLoadAndValidate() throws {
    let profile = MightyAirProfile()

    let singleExport: PresetExport<Preset> = try loadFixture("PresetSingle")
    #expect(singleExport.type == "preset-single")
    try singleExport.data.validate(against: profile)
    #expect(singleExport.data.productID == profile.identity.productStringID)

    let multipleExport: PresetExport<[Preset]> = try loadFixture("PresetMultiple")
    #expect(multipleExport.type == "preset-multiple")
    #expect(multipleExport.data.count == 2)
    for preset in multipleExport.data {
        try preset.validate(against: profile)
        #expect(preset.productID == profile.identity.productStringID)
    }
}

@Test func storageEnvelopeFixtureLoadsAndValidates() throws {
    let envelope: PresetEnvelope = try loadFixture("StorageEnvelope")

    #expect(envelope.version == 2)
    #expect(envelope.categories.count == 1)
    #expect(envelope.categories[0].name == "Factory")
    try envelope.validate(against: MightyAirProfile())
}

@Test func plugAirPresetIndexesMatchFlutterRanges() {
    #expect(PresetDataIndexPlugAir.gateRange == 0...2)
    #expect(PresetDataIndexPlugAir.efxRange == 3...7)
    #expect(PresetDataIndexPlugAir.ampRange == 8...15)
    #expect(PresetDataIndexPlugAir.cabinetRange == 16...18)
    #expect(PresetDataIndexPlugAir.modulationRange == 19...23)
    #expect(PresetDataIndexPlugAir.delayRange == 24...28)
    #expect(PresetDataIndexPlugAir.reverbRange == 29...33)
    #expect(PresetDataIndexPlugAir.payloadLength == 34)
}

@Test func presetChunkAssemblerUsesTotalAndCurrentNibbles() throws {
    var assembler = PresetChunkAssembler()

    let first = try assembler.append([0x30] + Array(0..<12).map(UInt8.init))
    let second = try assembler.append([0x31] + Array(12..<24).map(UInt8.init))
    let complete = try assembler.append([0x32] + Array(24..<36).map(UInt8.init))

    #expect(first == nil)
    #expect(second == nil)
    #expect(complete == Array(0..<36).map(UInt8.init))
}

@Test func presetChunkAssemblerRejectsRecoverableCorruption() throws {
    #expect(throws: PresetProtocolError.invalidChunkLength(2)) {
        var assembler = PresetChunkAssembler()
        _ = try assembler.append([0x10, 0x01])
    }
    #expect(throws: PresetProtocolError.invalidChunkHeader(0x00)) {
        var assembler = PresetChunkAssembler()
        _ = try assembler.append([0x00] + Array(repeating: UInt8(0), count: 12))
    }
    #expect(throws: PresetProtocolError.outOfOrderChunk(expected: 0, received: 1)) {
        var assembler = PresetChunkAssembler()
        _ = try assembler.append([0x21] + Array(repeating: UInt8(0), count: 12))
    }
    #expect(throws: PresetProtocolError.duplicateChunk(1)) {
        var assembler = PresetChunkAssembler()
        _ = try assembler.append([0x30] + Array(repeating: UInt8(0), count: 12))
        _ = try assembler.append([0x31] + Array(repeating: UInt8(1), count: 12))
        _ = try assembler.append([0x31] + Array(repeating: UInt8(2), count: 12))
    }
    #expect(throws: PresetProtocolError.missingChunk(1)) {
        var assembler = PresetChunkAssembler()
        _ = try assembler.append([0x20] + Array(repeating: UInt8(0), count: 12))
        _ = try assembler.finish()
    }
}

@Test func presetBinaryParserMapsAllPlugAirSlots() throws {
    let data = Array(0..<PresetDataIndexPlugAir.payloadLength).map(UInt8.init)
    let preset = try PresetBinaryParser().parse(data, channel: .b)

    #expect(preset.channel == PresetChannel.b.rawValue)
    #expect(preset.effects["gate"]?.enabled == false)
    #expect(preset.effects["gate"]?.parameters["threshold"] == 1)
    #expect(preset.effects["gate"]?.parameters["sustain"] == 2)
    #expect(preset.effects["efx"]?.enabled == true)
    #expect(preset.effects["efx"]?.fxType == 4)
    #expect(preset.effects["efx"]?.parameters["var3"] == 7)
    #expect(preset.effects["amp"]?.fxType == 9)
    #expect(preset.effects["amp"]?.parameters["tone"] == 15)
    #expect(preset.effects["cab"]?.fxType == 17)
    #expect(preset.effects["cab"]?.parameters["gain"] == 18)
    #expect(preset.effects["mod"]?.fxType == 20)
    #expect(preset.effects["mod"]?.parameters["mix"] == 23)
    #expect(preset.effects["delay"]?.fxType == 25)
    #expect(preset.effects["delay"]?.parameters["mix"] == 28)
    #expect(preset.effects["reverb"]?.fxType == 30)
    #expect(preset.effects["reverb"]?.parameters["mix"] == 33)
}

@Test func presetBinaryParserRejectsTruncatedAndCorruptedData() {
    #expect(throws: PresetProtocolError.truncatedPresetData(expectedAtLeast: 34, received: 8)) {
        _ = try PresetBinaryParser().parse(Array(repeating: UInt8(0), count: 8), channel: .a)
    }
    #expect(throws: PresetProtocolError.invalidPresetByte(index: 10, value: 0x80)) {
        var data = Array(repeating: UInt8(0), count: PresetDataIndexPlugAir.payloadLength)
        data[10] = 0x80
        _ = try PresetBinaryParser().parse(data, channel: .a)
    }
}

@Test func presetBinaryEncoderRoundTripsFlutterPayloadBytes() throws {
    var data = Array(0..<PresetDataIndexPlugAir.payloadLength).map(UInt8.init)
    data[0] = 1
    data[3] = 1
    data[8] = 1
    data[16] = 1
    data[19] = 1
    data[24] = 1
    data[29] = 1
    let preset = try PresetBinaryParser().parse(data, channel: .c)
    let encoded = try PresetBinaryEncoder().encode(preset)

    data[3] = 1
    data[8] = 1
    data[16] = 1
    data[19] = 1
    data[24] = 1
    data[29] = 1
    #expect(encoded == data)
}

@Test func presetBinaryEncoderRejectsMissingEffectsAndInvalidBytes() {
    let encoder = PresetBinaryEncoder()
    #expect(throws: PresetProtocolError.missingEffect("reverb")) {
        var preset = makeRoundTripPreset(channel: .a)
        preset.effects.removeValue(forKey: "reverb")
        _ = try encoder.encode(preset)
    }
    #expect(throws: PresetProtocolError.invalidPresetByte(index: PresetDataIndexPlugAir.ampGain.rawValue, value: 200)) {
        var preset = makeRoundTripPreset(channel: .a)
        preset.effects["amp"]?.parameters["gain"] = 200
        _ = try encoder.encode(preset)
    }
    #expect(throws: PresetProtocolError.invalidPresetByte(index: PresetDataIndexPlugAir.ampGain.rawValue, value: 127)) {
        var preset = makeRoundTripPreset(channel: .a)
        preset.effects["amp"]?.parameters["gain"] = Double.greatestFiniteMagnitude
        _ = try encoder.encode(preset)
    }
}

@Test func presetChannelsExposeMightyAirV1ABCDAndRejectFlutterExtras() throws {
    #expect(PresetChannel.mightyAirV1Channels.map(\.displayName) == ["A", "B", "C", "D"])
    #expect(PresetChannel.flutterCompatibilityChannelCount == 7)
    #expect(try PresetChannel(mightyAirV1RawValue: 3) == .d)
    #expect(throws: PresetProtocolError.invalidChannel(4)) {
        _ = try PresetChannel(mightyAirV1RawValue: 4)
    }
}

@Test func presetProtocolServiceBuildsDumpLoadAndConfirmedSaveCommands() throws {
    let service = PresetProtocolService()
    let dump = try service.requestPresetDump(channel: .c)
    let select = try service.selectChannel(.d)

    #expect(dump.deviceMessageID == DeviceMessageID.requestPreset)
    #expect(dump.payload == [UInt8(PresetChannel.c.rawValue)])
    #expect(select.bytes == [0x80, 0x80, 0xB0, 49, 3])

    var state = PresetConfirmationState(nextToken: 42)
    #expect(throws: PresetProtocolError.confirmationRequired) {
        _ = try service.saveCurrentPresetCommand(channel: .a, confirmation: PresetSaveConfirmation(channel: .a, token: 41), state: &state)
    }

    let confirmation = state.prepareOverwrite(channel: .a)
    #expect(throws: PresetProtocolError.confirmationChannelMismatch(expected: .a, received: .b)) {
        _ = try service.saveCurrentPresetCommand(channel: .b, confirmation: confirmation, state: &state)
    }

    let save = try service.saveCurrentPresetCommand(channel: .a, confirmation: confirmation, state: &state)
    #expect(save.bytes == [0x80, 0x80, 0xB0, 127, 0x7E])
    #expect(throws: PresetProtocolError.confirmationRequired) {
        _ = try service.saveCurrentPresetCommand(channel: .a, confirmation: confirmation, state: &state)
    }
}

@Test func qrFixtureValidatesPrefixPrimaryIDAndAlternateID() throws {
    let fixture: QRFixture = try loadFixture("QRPrefixAndBase64")
    let profile = MightyAirProfile()

    try profile.validateQRPrefix(fixture.prefix)
    try profile.validateQRDeviceID(fixture.deviceIDs.primary)
    try profile.validateQRDeviceID(fixture.deviceIDs.alternate)

    for sample in fixture.samples {
        #expect(sample.qr == fixture.prefix + sample.base64)
        #expect(Data(sample.payloadBytes).base64EncodedString() == sample.base64)
        try profile.validateQRDeviceID(sample.deviceID)
    }
}

private func loadFixture<T: Decodable>(_ name: String) throws -> T {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let url = root.appending(path: "Tests/Fixtures/FlutterCompatibility/\(name).json")
    let data = try Data(contentsOf: url)
    return try JSONDecoder().decode(T.self, from: data)
}

private func makeRoundTripPreset(channel: PresetChannel) -> Preset {
    Preset(
        channel: channel.rawValue,
        productID: MightyAirProfile().identity.productStringID,
        version: 1,
        effects: [
            "gate": PresetEffect(fxType: 0, enabled: true, parameters: ["threshold": 1, "sustain": 2]),
            "efx": PresetEffect(fxType: 4, enabled: true, parameters: ["var1": 5, "var2": 6, "var3": 7]),
            "amp": PresetEffect(fxType: 9, enabled: true, parameters: ["gain": 10, "level": 11, "bass": 12, "middle": 13, "treble": 14, "tone": 15]),
            "cab": PresetEffect(fxType: 17, enabled: true, parameters: ["gain": 18]),
            "mod": PresetEffect(fxType: 20, enabled: true, parameters: ["rate": 21, "depth": 22, "mix": 23]),
            "delay": PresetEffect(fxType: 25, enabled: true, parameters: ["time": 26, "feedback": 27, "mix": 28]),
            "reverb": PresetEffect(fxType: 30, enabled: true, parameters: ["decay": 31, "damp": 32, "mix": 33])
        ]
    )
}

private struct BLEUUIDFixture: Decodable {
    let midiServiceGuid: String
    let midiCharacteristicGuid: String
}

private struct CCMessageFixture: Decodable {
    let examples: [CCMessageExample]
}

private struct CCMessageExample: Decodable {
    let name: String
    let bytes: [Int]
}

private struct SysExFixture: Decodable {
    let vendorID: Int
    let productVID: Int
    let examples: [SysExExample]
}

private struct SysExExample: Decodable {
    let name: String
    let bytes: [Int]
}

private struct SlotIDsFixture: Decodable {
    let slots: [SlotFixture]
    let excludedSlots: [String]
}

private struct SlotFixture: Decodable {
    let id: Int
    let keyName: String
    let name: String
}

private struct QRFixture: Decodable {
    let prefix: String
    let deviceIDs: QRDeviceIDs
    let samples: [QRSample]
}

private struct QRDeviceIDs: Decodable {
    let primary: Int
    let alternate: Int
}

private struct QRSample: Decodable {
    let deviceID: Int
    let payloadBytes: [UInt8]
    let base64: String
    let qr: String
}
