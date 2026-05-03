public struct PresetSaveConfirmation: Equatable, Sendable {
    public let channel: PresetChannel
    public let token: UInt64

    public init(channel: PresetChannel, token: UInt64) {
        self.channel = channel
        self.token = token
    }
}

public struct PresetConfirmationState: Sendable {
    private var pending: PresetSaveConfirmation?
    private var nextToken: UInt64

    public init(nextToken: UInt64 = 1) {
        self.nextToken = nextToken
    }

    public mutating func prepareOverwrite(channel: PresetChannel) -> PresetSaveConfirmation {
        let confirmation = PresetSaveConfirmation(channel: channel, token: nextToken)
        nextToken &+= 1
        pending = confirmation
        return confirmation
    }

    public mutating func consume(_ confirmation: PresetSaveConfirmation, for channel: PresetChannel) throws {
        guard let pending else {
            throw PresetProtocolError.confirmationRequired
        }
        guard pending == confirmation else {
            throw PresetProtocolError.confirmationAlreadyConsumed
        }
        guard pending.channel == channel else {
            throw PresetProtocolError.confirmationChannelMismatch(expected: pending.channel, received: channel)
        }
        self.pending = nil
    }
}
