public enum ValidationError: Error, Equatable, Sendable {
    case invalidEffectSlot(id: Int)
    case invalidEffectSelection(slotID: Int, effectID: Int)
    case invalidParameterValue(handle: String, value: Double, range: ClosedRange<Double>)
    case invalidFirmwareVersion(String)
    case unsupportedQRPrefix(String)
    case unsupportedQRDeviceID(Int)
    case unsupportedStorageVersion(Int)
    case emptyCategories
}
