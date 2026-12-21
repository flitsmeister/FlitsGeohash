/// A cardinal direction shared by all geohash lengths.
public enum GeohashDirection: UInt32, Sendable {
    case north = 0
    case east = 1
    case west = 2
    case south = 3
}

/// A fixed-precision cell stored in a single UInt64.
public struct LengthedGeohash<Length: GeohashLengthed>: RawRepresentable, Hashable, Codable, Sendable {
    /// Right-aligned base32 digits, five bits each, most significant digit first.
    /// The length is carried by the type, including any leading zero digits.
    public let rawValue: UInt64

    @inlinable
    internal static var length: Int {
        let length = Length.length
        precondition((1...12).contains(length), "Packed geohash length must be in 1...12")
        return Int(length)
    }

    @inlinable
    internal static var bitCount: Int { length * 5 }

    // Initialize storage inside the module for library evolution. Force inlining
    // to avoid generic dispatch for every cell in the region loop.
    @usableFromInline @inline(__always)
    internal init(bits: UInt64) {
        rawValue = bits
    }

    /// Returns nil if the value needs more bits than the selected precision.
    @inlinable
    public init?(rawValue: UInt64) {
        guard rawValue < (1 << Self.bitCount) else { return nil }
        self.init(bits: rawValue)
    }

    /// Accepts ASCII geohash digits in either case. The output is lowercase.
    @inlinable
    public init?(string: String) {
        guard let bits = GeohashBase32.parse(string, length: Self.length) else { return nil }
        self.init(bits: bits)
    }

    /// Formats the full lowercase geohash, including leading zero digits.
    @inlinable
    public var string: String {
        GeohashBase32.string(rawValue, length: Self.length)
    }

    @inlinable
    public func hash(into hasher: inout Hasher) {
        // Through 11 digits all significant bits fit in less than one
        // eight-byte Hasher block. The length is fixed by the key type.
        let bitCount = Self.bitCount
        if bitCount <= 32 {
            hasher.combine(UInt32(truncatingIfNeeded: rawValue))
        } else if bitCount <= 56 {
            let byteCount = (bitCount + 7) / 8
            withUnsafeBytes(of: rawValue.littleEndian) { bytes in
                hasher.combine(bytes: UnsafeRawBufferPointer(rebasing: bytes.prefix(byteCount)))
            }
        } else {
            hasher.combine(rawValue)
        }
    }

    @inlinable
    public func neighbors() -> Neighbors {
        let north = adjacent(direction: .north)
        let south = adjacent(direction: .south)
        return Neighbors(
            north: north,
            south: south,
            west: adjacent(direction: .west),
            east: adjacent(direction: .east),
            northWest: north.adjacent(direction: .west),
            northEast: north.adjacent(direction: .east),
            southWest: south.adjacent(direction: .west),
            southEast: south.adjacent(direction: .east)
        )
    }

    /// Moves one cell and wraps at the world edges.
    @inlinable
    public func adjacent(direction: GeohashDirection) -> Self {
        // The highest bit is always longitude. Keep the leading bits of the axis pattern.
        let horizontal = direction == .east || direction == .west
        let pattern: UInt64 = horizontal ? 0xaaaa_aaaa_aaaa_aaaa : 0x5555_5555_5555_5555
        let mask = pattern >> (UInt64.bitWidth - Self.bitCount)

        // Fill the other axis with ones for carry or zeros for borrow.
        // Masking after the step wraps only the selected axis.
        let increasing = direction == .east || direction == .north
        let moved = increasing ? (rawValue | ~mask) &+ 1 : (rawValue & mask) &- 1
        return Self(bits: (rawValue & ~mask) | (moved & mask))
    }

    /// Returns the prefix at the requested precision, or nil if it is longer.
    @inlinable
    public func toLowerLength<L: GeohashLengthed>() -> LengthedGeohash<L>? {
        let difference = Self.bitCount - LengthedGeohash<L>.bitCount
        guard difference >= 0 else { return nil }
        return .init(bits: rawValue >> difference)
    }

    public struct Neighbors: Hashable, Sendable {
        public let north: LengthedGeohash
        public let south: LengthedGeohash
        public let west: LengthedGeohash
        public let east: LengthedGeohash
        public let northWest: LengthedGeohash
        public let northEast: LengthedGeohash
        public let southWest: LengthedGeohash
        public let southEast: LengthedGeohash

        public init(
            north: LengthedGeohash,
            south: LengthedGeohash,
            west: LengthedGeohash,
            east: LengthedGeohash,
            northWest: LengthedGeohash,
            northEast: LengthedGeohash,
            southWest: LengthedGeohash,
            southEast: LengthedGeohash
        ) {
            self.north = north
            self.south = south
            self.west = west
            self.east = east
            self.northWest = northWest
            self.northEast = northEast
            self.southWest = southWest
            self.southEast = southEast
        }

        @inlinable
        public var allNeighbors: Set<LengthedGeohash> {
            [north, south, west, east, northWest, northEast, southWest, southEast]
        }

        @inlinable
        public func allNeighbors(and center: LengthedGeohash) -> Set<LengthedGeohash> {
            var result = allNeighbors
            result.insert(center)
            return result
        }
    }
}
