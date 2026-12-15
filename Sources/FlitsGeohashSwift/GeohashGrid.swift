#if canImport(CoreLocation)
import CoreLocation
#endif

/// A geohash alternates longitude and latitude bits, starting with longitude.
/// Separate indices fit the full 22-character precision (55 bits per axis).
struct GeohashGrid {
    private let longitudeBits: Int
    private let latitudeBits: Int

    init(length: UInt32) {
        precondition(length > 0 && length <= GeohashBase32.maximumLength, "Geohash length must be in 1...22")
        longitudeBits = (Int(length) * 5 + 1) / 2
        latitudeBits = Int(length) * 5 / 2
    }

    func cell(for coordinate: CLLocationCoordinate2D) -> Cell {
        precondition(CLLocationCoordinate2DIsValid(coordinate), "Invalid coordinate")
        return Cell(
            x: Self.index(coordinate.longitude, limit: 180, bits: longitudeBits),
            y: Self.index(coordinate.latitude, limit: 90, bits: latitudeBits)
        )
    }

    private static func index(_ value: Double, limit: Double, bits: Int) -> UInt64 {
        guard value > -limit else { return 0 }
        // At 55 bits, rounding can put the positive endpoint one cell below
        // the last index. Clip before quantizing so both bounds agree.
        let value = min(value, limit)

        // A 45-bit grid leaves 8 of Double's 53 significant bits for the
        // multiplier (90 or 180), so every boundary is exactly representable.
        // Divide before offsetting to avoid losing tiny values near zero.
        // Compare with the actual boundary to correct division rounding and
        // assign ties to the lower cell, just like the original bisection.
        let exactBits = 45
        let half: Int64 = 1 << (exactBits - 1)
        let step = limit / Double(half)
        let candidate = Int64(value / step)
        let lower = value <= Double(candidate) * step ? candidate - 1 : candidate
        var index = UInt64(half + lower)
        if bits <= exactBits {
            return index >> (exactBits - bits)
        }

        // At high precision some midpoints round to an endpoint. Reproduce
        // the original comparisons for just the remaining bits.
        var low = Double(lower) * step
        var high = low + step
        for _ in exactBits..<bits {
            let mid = (low + high) / 2
            index <<= 1
            if value > mid {
                index |= 1
                low = mid
            } else {
                high = mid
            }
        }
        return index
    }

    @inline(__always)
    func region<Result>(
        center: CLLocationCoordinate2D,
        latitudeDelta: Double,
        longitudeDelta: Double,
        transform: (Cell) -> Result
    ) -> [Result] {
        guard abs(center.latitude) <= 90, abs(center.longitude) <= 180,
              latitudeDelta.isFinite, latitudeDelta >= 0,
              longitudeDelta.isFinite, longitudeDelta >= 0 else {
            return []
        }

        let west = Self.index(center.longitude - longitudeDelta / 2, limit: 180, bits: longitudeBits)
        let east = Self.index(center.longitude + longitudeDelta / 2, limit: 180, bits: longitudeBits)
        let north = Self.index(center.latitude + latitudeDelta / 2, limit: 90, bits: latitudeBits)
        let south = Self.index(center.latitude - latitudeDelta / 2, limit: 90, bits: latitudeBits)

        let width = east - west + 1
        let height = north - south + 1
        let (size, overflow) = width.multipliedReportingOverflow(by: height)
        let budget: UInt64 = 100_000
        let count: Int
        if !overflow && size <= budget + 1 {
            count = Int(size)
        } else {
            // A full grid can have 2^110 cells. Preserve the traversal limit
            // of 100,000 steps. Starting a row is free for multi-column grids.
            let rowStarts = width == 1 ? 0 : budget / (width - 1)
            let limit = budget + 1 + rowStarts
            count = Int(overflow ? limit : min(size, limit))
        }

        return Array(unsafeUninitializedCapacity: count) { buffer, initializedCount in
            var x = west
            var y = north
            for index in 0..<count {
                buffer.initializeElement(at: index, to: transform(Cell(x: x, y: y)))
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

    struct Cell {
        let x: UInt64
        let y: UInt64

        /// Right-aligned interleaved bits for the last 12 characters.
        @inline(__always)
        func packed(length: Int) -> UInt64 {
            let longitude = Self.spread(x)
            let latitude = Self.spread(y)
            return length.isMultiple(of: 2)
                ? (longitude << 1) | latitude
                : (latitude << 1) | longitude
        }

        @inline(__always)
        func string(length: Int) -> String {
            let suffix = packed(length: length)
            // Twelve characters consume exactly 30 bits per axis.
            let prefix = length > 12 ? Cell(x: x >> 30, y: y >> 30).packed(length: length - 12) : 0
            return GeohashBase32.string(suffix, length: length, prefix: prefix)
        }

        // Insert a zero bit between successive bits of one axis.
        private static func spread(_ value: UInt64) -> UInt64 {
            var bits = value & 0x3fff_ffff
            bits = (bits | bits << 16) & 0x0000_ffff_0000_ffff
            bits = (bits | bits << 8)  & 0x00ff_00ff_00ff_00ff
            bits = (bits | bits << 4)  & 0x0f0f_0f0f_0f0f_0f0f
            bits = (bits | bits << 2)  & 0x3333_3333_3333_3333
            return (bits | bits << 1)  & 0x5555_5555_5555_5555
        }
    }
}
