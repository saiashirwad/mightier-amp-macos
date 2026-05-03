public struct DeviceIdentity: Codable, Equatable, Sendable {
    public let productName: String
    public let productNameShort: String
    public let productStringID: String
    public let vendorID: Int
    public let productVID: Int
    public let productBLENames: [String]

    public init(
        productName: String,
        productNameShort: String,
        productStringID: String,
        vendorID: Int,
        productVID: Int,
        productBLENames: [String]
    ) {
        self.productName = productName
        self.productNameShort = productNameShort
        self.productStringID = productStringID
        self.vendorID = vendorID
        self.productVID = productVID
        self.productBLENames = productBLENames
    }
}
