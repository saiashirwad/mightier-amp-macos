public struct PresetBinaryParser: Sendable {
    public init() {}

    public func parse(_ data: [UInt8], channel: PresetChannel, productID: String = MightyAirProfile().identity.productStringID, version: Int = 1) throws -> Preset {
        guard data.count >= PresetDataIndexPlugAir.payloadLength else {
            throw PresetProtocolError.truncatedPresetData(expectedAtLeast: PresetDataIndexPlugAir.payloadLength, received: data.count)
        }

        let payload = Array(data.prefix(PresetDataIndexPlugAir.payloadLength))
        try validateSevenBit(payload)

        return Preset(
            channel: channel.rawValue,
            productID: productID,
            version: version,
            effects: [
                "gate": PresetEffect(fxType: 0, enabled: enabled(payload, .noiseGateEnabled), parameters: [
                    "threshold": value(payload, .noiseGateThreshold),
                    "sustain": value(payload, .noiseGateSustain)
                ]),
                "efx": PresetEffect(fxType: intValue(payload, .efxType), enabled: enabled(payload, .efxEnabled), parameters: [
                    "var1": value(payload, .efxVar1),
                    "var2": value(payload, .efxVar2),
                    "var3": value(payload, .efxVar3)
                ]),
                "amp": PresetEffect(fxType: intValue(payload, .ampType), enabled: enabled(payload, .ampEnabled), parameters: [
                    "gain": value(payload, .ampGain),
                    "level": value(payload, .ampLevel),
                    "bass": value(payload, .ampBass),
                    "middle": value(payload, .ampMiddle),
                    "treble": value(payload, .ampTreble),
                    "tone": value(payload, .ampTone)
                ]),
                "cab": PresetEffect(fxType: intValue(payload, .cabinetType), enabled: enabled(payload, .cabinetEnabled), parameters: [
                    "gain": value(payload, .cabinetGain)
                ]),
                "mod": PresetEffect(fxType: intValue(payload, .modulationType), enabled: enabled(payload, .modulationEnabled), parameters: [
                    "rate": value(payload, .modulationRate),
                    "depth": value(payload, .modulationDepth),
                    "mix": value(payload, .modulationMix)
                ]),
                "delay": PresetEffect(fxType: intValue(payload, .delayType), enabled: enabled(payload, .delayEnabled), parameters: [
                    "time": value(payload, .delayTime),
                    "feedback": value(payload, .delayFeedback),
                    "mix": value(payload, .delayMix)
                ]),
                "reverb": PresetEffect(fxType: intValue(payload, .reverbType), enabled: enabled(payload, .reverbEnabled), parameters: [
                    "decay": value(payload, .reverbDecay),
                    "damp": value(payload, .reverbDamp),
                    "mix": value(payload, .reverbMix)
                ])
            ]
        )
    }

    private func validateSevenBit(_ payload: [UInt8]) throws {
        for (index, byte) in payload.enumerated() where byte > 0x7F {
            throw PresetProtocolError.invalidPresetByte(index: index, value: byte)
        }
    }

    private func enabled(_ payload: [UInt8], _ index: PresetDataIndexPlugAir) -> Bool {
        payload[index.rawValue] != 0
    }

    private func intValue(_ payload: [UInt8], _ index: PresetDataIndexPlugAir) -> Int {
        Int(payload[index.rawValue])
    }

    private func value(_ payload: [UInt8], _ index: PresetDataIndexPlugAir) -> Double {
        Double(payload[index.rawValue])
    }
}
