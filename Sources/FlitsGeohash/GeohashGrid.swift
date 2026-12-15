#if canImport(CoreLocation)
import CoreLocation
#endif

extension LengthedGeohash {
    /// Encodes a valid coordinate. Points on a cell boundary belong to the
    /// cell on the lower side of that boundary.
    @inlinable
    public init(_ coordinate: CLLocationCoordinate2D) {
        precondition(CLLocationCoordinate2DIsValid(coordinate), "Invalid coordinate")
        let grid = GeohashGrid(bitCount: Self.bitCount)
        self.init(bits: grid.packed(x: grid.column(coordinate.longitude), y: grid.row(coordinate.latitude)))
    }

    /// Lists cells from west to east, starting at the northern edge.
    /// Invalid centers and negative or nonfinite deltas return an empty array.
    /// Bounds clip at the world edges. Coverage stops after 100,000 steps.
    @inlinable
    public static func hashesForRegion(
        centerCoordinate: CLLocationCoordinate2D,
        latitudeDelta: CLLocationDegrees,
        longitudeDelta: CLLocationDegrees
    ) -> [Self] {
        guard CLLocationCoordinate2DIsValid(centerCoordinate),
              latitudeDelta.isFinite, latitudeDelta >= 0,
              longitudeDelta.isFinite, longitudeDelta >= 0 else {
            return []
        }

        let grid = GeohashGrid(bitCount: bitCount)
        let west = grid.column(centerCoordinate.longitude - longitudeDelta / 2)
        let east = grid.column(centerCoordinate.longitude + longitudeDelta / 2)
        let north = grid.row(centerCoordinate.latitude + latitudeDelta / 2)
        let south = grid.row(centerCoordinate.latitude - latitudeDelta / 2)
        let count = GeohashGrid.cellCount(width: east - west + 1, height: north - south + 1)

        return Array(unsafeUninitializedCapacity: count) { buffer, initializedCount in
            var x = west
            var y = north
            for index in 0..<count {
                buffer.initializeElement(at: index, to: Self(bits: grid.packed(x: x, y: y)))
                if x == east {
                    x = west
                    // A final step below row zero is never read.
                    y &-= 1
                } else {
                    x += 1
                }
            }
            initializedCount = count
        }
    }
}

@usableFromInline
struct GeohashGrid {
    @usableFromInline let longitudeBits: Int
    @usableFromInline let latitudeBits: Int

    @usableFromInline
    init(bitCount: Int) {
        longitudeBits = (bitCount + 1) / 2
        latitudeBits = bitCount / 2
    }

    @inlinable
    func column(_ longitude: Double) -> UInt64 {
        Self.index(longitude, limit: 180, bits: longitudeBits)
    }

    @inlinable
    func row(_ latitude: Double) -> UInt64 {
        Self.index(latitude, limit: 90, bits: latitudeBits)
    }

    @inlinable
    static func index(_ value: Double, limit: Double, bits: Int) -> UInt64 {
        guard value > -limit else { return 0 }
        guard value < limit else { return (1 << bits) - 1 }

        // All supported precisions are prefixes of a 30-bit grid per axis.
        // Its boundaries are exact in Double. Divide before offsetting to
        // preserve tiny values near zero, then correct rounding and ties.
        let half: Int64 = 1 << 29
        let step = limit / Double(half)
        let candidate = Int64(value / step)
        let lower = value <= Double(candidate) * step ? candidate - 1 : candidate
        return UInt64(half + lower) >> (30 - bits)
    }

    @usableFromInline
    static func cellCount(width: UInt64, height: UInt64) -> Int {
        // Even a full 12-character grid fits in 60 bits. Apply the traversal
        // limit before converting to Int, including on 32-bit platforms.
        let size = width * height
        let budget: UInt64 = 100_000
        guard size > budget + 1 else { return Int(size) }
        // In a multi-column region only eastward moves consume a step.
        let rowStarts = width == 1 ? 0 : budget / (width - 1)
        return Int(min(size, budget + 1 + rowStarts))
    }

    @usableFromInline
    func packed(x: UInt64, y: UInt64) -> UInt64 {
        let longitude = Self.spread(x)
        let latitude = Self.spread(y)
        // The first bit always belongs to longitude.
        return longitudeBits == latitudeBits
            ? (longitude << 1) | latitude
            : (latitude << 1) | longitude
    }

    // Insert a zero bit between successive bits of one axis.
    private static func spread(_ value: UInt64) -> UInt64 {
        var bits = (value | value << 16) & 0x0000_ffff_0000_ffff
        bits = (bits | bits << 8) & 0x00ff_00ff_00ff_00ff
        bits = (bits | bits << 4) & 0x0f0f_0f0f_0f0f_0f0f
        bits = (bits | bits << 2) & 0x3333_3333_3333_3333
        return (bits | bits << 1) & 0x5555_5555_5555_5555
    }
}
