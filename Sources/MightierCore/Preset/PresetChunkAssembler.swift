public struct PresetChunkAssembler: Sendable {
    public static let payloadBytesPerChunk = 12

    private var totalChunks: Int?
    private var nextChunkIndex = 0
    private var chunks: [[UInt8]] = []

    public init() {}

    public mutating func reset() {
        totalChunks = nil
        nextChunkIndex = 0
        chunks = []
    }

    public mutating func append(_ chunk: [UInt8]) throws -> [UInt8]? {
        guard chunk.count == Self.payloadBytesPerChunk + 1 else {
            throw PresetProtocolError.invalidChunkLength(chunk.count)
        }

        let header = chunk[0]
        let receivedTotal = Int((header & 0xF0) >> 4)
        let current = Int(header & 0x0F)
        guard receivedTotal > 0, current < receivedTotal else {
            throw PresetProtocolError.invalidChunkHeader(header)
        }

        if let totalChunks, totalChunks != receivedTotal {
            throw PresetProtocolError.mismatchedTotal(expected: totalChunks, received: receivedTotal)
        }

        if current < nextChunkIndex {
            throw PresetProtocolError.duplicateChunk(current)
        }

        guard current == nextChunkIndex else {
            throw PresetProtocolError.outOfOrderChunk(expected: nextChunkIndex, received: current)
        }

        totalChunks = receivedTotal
        chunks.append(Array(chunk.dropFirst()))
        nextChunkIndex += 1

        guard nextChunkIndex == receivedTotal else { return nil }
        let data = chunks.flatMap { $0 }
        reset()
        return data
    }

    public func finish() throws -> [UInt8]? {
        guard let totalChunks else { return nil }
        guard nextChunkIndex == totalChunks else {
            throw PresetProtocolError.missingChunk(nextChunkIndex)
        }
        return chunks.flatMap { $0 }
    }
}
