/// A fixed-precision geohash that encodes as a single base32 string.
public struct Base32Geohash<Length: GeohashLengthed>: Codable, Sendable {
    public let value: LengthedGeohash<Length>

    public init(_ value: LengthedGeohash<Length>) {
        self.value = value
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let string = try container.decode(String.self)
        guard let value = LengthedGeohash<Length>(string: string) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid base32 geohash for the selected precision."
            )
        }
        self.value = value
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value.string)
    }
}
