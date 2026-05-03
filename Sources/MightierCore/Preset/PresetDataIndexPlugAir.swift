public enum PresetDataIndexPlugAir: Int, CaseIterable, Sendable {
    case noiseGateEnabled = 0
    case noiseGateThreshold = 1
    case noiseGateSustain = 2
    case efxEnabled = 3
    case efxType = 4
    case efxVar1 = 5
    case efxVar2 = 6
    case efxVar3 = 7
    case ampEnabled = 8
    case ampType = 9
    case ampGain = 10
    case ampLevel = 11
    case ampBass = 12
    case ampMiddle = 13
    case ampTreble = 14
    case ampTone = 15
    case cabinetEnabled = 16
    case cabinetType = 17
    case cabinetGain = 18
    case modulationEnabled = 19
    case modulationType = 20
    case modulationRate = 21
    case modulationDepth = 22
    case modulationMix = 23
    case delayEnabled = 24
    case delayType = 25
    case delayTime = 26
    case delayFeedback = 27
    case delayMix = 28
    case reverbEnabled = 29
    case reverbType = 30
    case reverbDecay = 31
    case reverbDamp = 32
    case reverbMix = 33

    public static let payloadLength = 34

    public static let gateRange = 0...2
    public static let efxRange = 3...7
    public static let ampRange = 8...15
    public static let cabinetRange = 16...18
    public static let modulationRange = 19...23
    public static let delayRange = 24...28
    public static let reverbRange = 29...33
}
