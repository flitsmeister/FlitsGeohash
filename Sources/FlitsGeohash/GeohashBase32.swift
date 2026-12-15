@usableFromInline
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

    @usableFromInline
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

    @usableFromInline
    static func string(_ bits: UInt64, length: Int) -> String {
        func write(_ bytes: UnsafeMutableBufferPointer<UInt8>) {
            var value = bits
            for index in (0..<length).reversed() {
                bytes[index] = alphabet[Int(value & 31)]
                value >>= 5
            }
        }

        if #available(macOS 11, iOS 14, tvOS 14, watchOS 7, *) {
            return String(unsafeUninitializedCapacity: length) { bytes in
                write(bytes)
                return length
            }
        }
        var bytes = [UInt8](repeating: 0, count: length)
        bytes.withUnsafeMutableBufferPointer { write($0) }
        return String(decoding: bytes, as: UTF8.self)
    }
}
