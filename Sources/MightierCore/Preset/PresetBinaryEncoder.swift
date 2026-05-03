public struct PresetBinaryEncoder: Sendable {
    public init() {}

    public func encode(_ preset: Preset) throws -> [UInt8] {
        var payload = Array(repeating: UInt8(0), count: PresetDataIndexPlugAir.payloadLength)

        try writeEnabledEffect(preset, key: "gate", payload: &payload, enabled: .noiseGateEnabled, type: nil, parameters: [
            "threshold": .noiseGateThreshold,
            "sustain": .noiseGateSustain
        ])
        try writeEnabledEffect(preset, key: "efx", payload: &payload, enabled: .efxEnabled, type: .efxType, parameters: [
            "var1": .efxVar1,
            "var2": .efxVar2,
            "var3": .efxVar3
        ])
        try writeEnabledEffect(preset, key: "amp", payload: &payload, enabled: .ampEnabled, type: .ampType, parameters: [
            "gain": .ampGain,
            "level": .ampLevel,
            "bass": .ampBass,
            "middle": .ampMiddle,
            "treble": .ampTreble,
            "tone": .ampTone
        ])
        try writeEnabledEffect(preset, key: "cab", payload: &payload, enabled: .cabinetEnabled, type: .cabinetType, parameters: [
            "gain": .cabinetGain
        ])
        try writeEnabledEffect(preset, key: "mod", payload: &payload, enabled: .modulationEnabled, type: .modulationType, parameters: [
            "rate": .modulationRate,
            "depth": .modulationDepth,
            "mix": .modulationMix
        ])
        try writeEnabledEffect(preset, key: "delay", payload: &payload, enabled: .delayEnabled, type: .delayType, parameters: [
            "time": .delayTime,
            "feedback": .delayFeedback,
            "mix": .delayMix
        ])
        try writeEnabledEffect(preset, key: "reverb", payload: &payload, enabled: .reverbEnabled, type: .reverbType, parameters: [
            "decay": .reverbDecay,
            "damp": .reverbDamp,
            "mix": .reverbMix
        ])

        return payload
    }

    private func writeEnabledEffect(
        _ preset: Preset,
        key: String,
        payload: inout [UInt8],
        enabled enabledIndex: PresetDataIndexPlugAir,
        type typeIndex: PresetDataIndexPlugAir?,
        parameters: [String: PresetDataIndexPlugAir]
    ) throws {
        guard let effect = preset.effects[key] else {
            throw PresetProtocolError.missingEffect(key)
        }

        payload[enabledIndex.rawValue] = effect.enabled == false ? 0 : 1
        if let typeIndex {
            payload[typeIndex.rawValue] = try sevenBit(effect.fxType, index: typeIndex.rawValue)
        }
        for (handle, index) in parameters {
            let value = effect.parameters[handle] ?? 0
            payload[index.rawValue] = try sevenBit(value, index: index.rawValue)
        }
    }

    private func sevenBit(_ value: Int, index: Int) throws -> UInt8 {
        guard (0...127).contains(value) else {
            throw PresetProtocolError.invalidPresetByte(index: index, value: UInt8(truncatingIfNeeded: value))
        }
        return UInt8(value)
    }

    private func sevenBit(_ value: Double, index: Int) throws -> UInt8 {
        guard value.isFinite else {
            throw PresetProtocolError.invalidPresetByte(index: index, value: 0)
        }
        let rounded = value.rounded()
        guard (0...127).contains(rounded) else {
            let reportedValue: UInt8
            if (0...Double(UInt8.max)).contains(rounded) {
                reportedValue = UInt8(rounded)
            } else {
                reportedValue = rounded < 0 ? 0 : 127
            }
            throw PresetProtocolError.invalidPresetByte(index: index, value: reportedValue)
        }
        return UInt8(rounded)
    }
}
