extension LengthedGeohash: Codable {
    /// Decodes a single packed integer. The destination type supplies the precision.
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(UInt64.self)
        guard let value = Self(rawValue: rawValue) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Packed geohash exceeds the selected precision."
            )
        }
        self = value
    }

    /// Encodes the packed integer without formatting it as base32 text.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
