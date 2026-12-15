enum GeohashBase32 {
    private static let alphabet = Array("0123456789bcdefghjkmnpqrstuvwxyz".utf8)
    private static let digits: [UInt8] = {
        var table = [UInt8](repeating: .max, count: 256)
        for (index, byte) in alphabet.enumerated() {
            table[Int(byte)] = UInt8(index)
            if byte >= UInt8(ascii: "a") {
                table[Int(byte) - 32] = UInt8(index)
            }
        }
        return table
    }()

    static func parse(_ string: String, length: Int) -> UInt64? {
        var string = string
        return string.withUTF8 { bytes in
            guard bytes.count == length else { return nil }
            var bits: UInt64 = 0
            for byte in bytes {
                let digit = digits[Int(byte)]
                guard digit != .max else { return nil }
                bits = bits << 5 | UInt64(digit)
            }
            return bits
        }
    }

    static func string(_ bits: UInt64, length: Int, prefix: UInt64 = 0) -> String {
        makeString(length: length) { bytes in
            let split = max(0, length - 12)
            write(bits, to: bytes, range: split..<length)
            write(prefix, to: bytes, range: 0..<split)
        }
    }

    private static func write(_ bits: UInt64, to bytes: UnsafeMutableBufferPointer<UInt8>, range: Range<Int>) {
        var value = bits
        for index in range.reversed() {
            bytes[index] = alphabet[Int(value & 31)]
            value >>= 5
        }
    }

    /// String inputs only need to touch the suffix affected by carry. Leave
    /// the spelling of the untouched prefix alone, including uppercase letters.
    static func adjacent(_ hash: String, direction: Geohash.Direction) -> String {
        var hash = hash
        return hash.withUTF8 { source in
            makeString(length: source.count) { bytes in
                _ = bytes.initialize(from: source)
                for index in source.indices.reversed() {
                    let digit = digits[Int(bytes[index])]
                    precondition(digit != .max, "Invalid geohash character")
                    let mask = direction.axisMask(length: index + 1) & 31
                    let next = direction.move(UInt64(digit), mask: mask)
                    bytes[index] = alphabet[Int(next)]
                    if next & mask != (direction.increasing ? 0 : mask) { break }
                }
            }
        }
    }

    private static func makeString(length: Int, fill: (UnsafeMutableBufferPointer<UInt8>) -> Void) -> String {
        if #available(macOS 11, iOS 14, tvOS 14, watchOS 7, *) {
            return String(unsafeUninitializedCapacity: length) { bytes in
                fill(bytes)
                return length
            }
        }
        var bytes = [UInt8](repeating: 0, count: length)
        bytes.withUnsafeMutableBufferPointer { fill($0) }
        return String(decoding: bytes, as: UTF8.self)
    }
}

extension Geohash.Direction {
    @inlinable var increasing: Bool { self == .east || self == .north }

    /// Odd-length hashes end with a longitude bit, even lengths with latitude.
    @inlinable @inline(__always)
    func axisMask(length: Int) -> UInt64 {
        let horizontal = self == .east || self == .west
        return horizontal == length.isMultiple(of: 2) ? 0xaaaa_aaaa_aaaa_aaaa : 0x5555_5555_5555_5555
    }

    @inlinable @inline(__always)
    func move(_ bits: UInt64, mask: UInt64) -> UInt64 {
        // Fill the other axis with ones for carry or zeros for borrow.
        // Masking after the step wraps just the selected axis at world edges.
        let stepped = increasing ? (bits | ~mask) &+ 1 : (bits & mask) &- 1
        return (bits & ~mask) | (stepped & mask)
    }
}
