public enum PresetProtocolError: Error, Equatable, Sendable {
    case invalidChannel(Int)
    case invalidChunkLength(Int)
    case invalidChunkHeader(UInt8)
    case outOfOrderChunk(expected: Int, received: Int)
    case duplicateChunk(Int)
    case missingChunk(Int)
    case mismatchedTotal(expected: Int, received: Int)
    case truncatedPresetData(expectedAtLeast: Int, received: Int)
    case invalidPresetDataLength(expected: Int, received: Int)
    case invalidPresetByte(index: Int, value: UInt8)
    case missingEffect(String)
    case confirmationRequired
    case confirmationChannelMismatch(expected: PresetChannel, received: PresetChannel)
    case confirmationAlreadyConsumed
}
