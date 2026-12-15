import XCTest
import FlitsGeohash
#if canImport(CoreLocation)
import CoreLocation
#endif

final class EncodingTests: XCTestCase {
    func testCoordinateValidity() {
        XCTAssertTrue(CLLocationCoordinate2DIsValid(.init(latitude: 52, longitude: 5)))
        XCTAssertFalse(CLLocationCoordinate2DIsValid(.init(latitude: 91, longitude: 5)))
        XCTAssertFalse(CLLocationCoordinate2DIsValid(.init(latitude: 52, longitude: 181)))
    }

    func testKnownCoordinate() {
        let point = CLLocationCoordinate2D(latitude: 57.64911063015461, longitude: 10.40743969380855)
        XCTAssertEqual(Geohash11(point).string, "u4pruydqqvj")
        XCTAssertEqual(Geohash5(point).string, "u4pru")
        XCTAssertEqual(Geohash11(point), Geohash11(string: "u4pruydqqvj"))
    }

    func testRawValuesAndLeadingZeros() throws {
        XCTAssertEqual(MemoryLayout<Geohash5>.stride, MemoryLayout<UInt64>.stride)
        XCTAssertEqual(MemoryLayout<Geohash12>.stride, MemoryLayout<UInt64>.stride)
        XCTAssertEqual(Geohash2(rawValue: 0)?.string, "00")
        XCTAssertEqual(Geohash2(string: "0z")?.rawValue, 31)
        XCTAssertEqual(Geohash2(string: "10")?.rawValue, 32)
        XCTAssertEqual(Geohash12(rawValue: (1 << 60) - 1)?.string, "zzzzzzzzzzzz")
        XCTAssertNil(Geohash5(rawValue: .max))

        let hash = try XCTUnwrap(Geohash12(string: "000u4pruydqq"))
        let prefix: Geohash5? = hash.toLowerLength()
        XCTAssertEqual(prefix?.string, "000u4")
        XCTAssertEqual(Geohash12(rawValue: hash.rawValue), hash)
    }

    func testPrefixCanKeepOrReducePrecision() throws {
        let hash = try XCTUnwrap(Geohash11(string: "u4pruydqqvj"))
        let same: Geohash11? = hash.toLowerLength()
        let shorter: Geohash2? = hash.toLowerLength()
        let longer: Geohash12? = hash.toLowerLength()
        XCTAssertEqual(same, hash)
        XCTAssertEqual(shorter?.string, "u4")
        XCTAssertNil(longer)
    }

    func testSerializationNormalizesCase() throws {
        let upper = try XCTUnwrap(Geohash5(string: "U4pRU"))
        let lower = try XCTUnwrap(Geohash5(string: "u4pru"))
        XCTAssertEqual(upper.string, "u4pru")
        XCTAssertEqual(Set([upper, lower]).count, 1)
        XCTAssertEqual(upper.neighbors(), lower.neighbors())
    }

    func testCollectionKeysIncludeTheHighestBitOfEachPrecision() throws {
        func check<L>(_ type: LengthedGeohash<L>.Type, line: UInt = #line) throws {
            let bitCount = Int(L.length) * 5
            let low = try XCTUnwrap(type.init(rawValue: 1))
            let high = try XCTUnwrap(type.init(rawValue: (1 << (bitCount - 1)) | 1))
            let parsed = try XCTUnwrap(type.init(string: high.string.uppercased()))
            let values = [low: 1, high: 2]
            XCTAssertEqual(values[parsed], 2, line: line)
            XCTAssertEqual(Set([low, high, parsed]).count, 2, line: line)

            // Compare two hashers with the same seed. Construct the expected
            // input independently, including any partially occupied byte.
            var expected = Hasher()
            var actual = expected
            if bitCount <= 32 {
                expected.combine(UInt32(high.rawValue))
            } else if bitCount == 60 {
                expected.combine(high.rawValue)
            } else {
                let bytes = stride(from: 0, to: bitCount, by: 8).map {
                    UInt8(truncatingIfNeeded: high.rawValue >> $0)
                }
                bytes.withUnsafeBytes { expected.combine(bytes: $0) }
            }
            high.hash(into: &actual)
            XCTAssertEqual(actual.finalize(), expected.finalize(), line: line)
        }

        try check(Geohash1.self)
        try check(Geohash2.self)
        try check(Geohash3.self)
        try check(Geohash4.self)
        try check(Geohash5.self)
        try check(Geohash6.self)
        try check(Geohash7.self)
        try check(Geohash8.self)
        try check(Geohash9.self)
        try check(Geohash10.self)
        try check(Geohash11.self)
        try check(Geohash12.self)
    }

    func testEveryBase32DigitInBothCases() {
        for (index, digit) in "0123456789bcdefghjkmnpqrstuvwxyz".enumerated() {
            let text = String(digit)
            XCTAssertEqual(Geohash1(string: text)?.rawValue, UInt64(index))
            XCTAssertEqual(Geohash1(string: text.uppercased())?.rawValue, UInt64(index))
            XCTAssertEqual(Geohash1(rawValue: UInt64(index))?.string, text)
        }
    }

    func testParsingRejectsMalformedTextAndWrongLengths() {
        for text in ["", "u4pr", "u4pruu", "!4pru", "u4pr!", "u4pr\0", "u4pé", "u🌐"] {
            XCTAssertNil(Geohash5(string: text))
        }
        XCTAssertNil(Geohash12(string: String(repeating: "s", count: 13)))
    }

    func testEveryASCIIByteAtEveryPosition() {
        let allowed = Set("0123456789bcdefghjkmnpqrstuvwxyzBCDEFGHJKMNPQRSTUVWXYZ".utf8)
        for index in 0..<12 {
            var bytes = [UInt8](repeating: UInt8(ascii: "s"), count: 12)
            for byte in UInt8(0)...127 {
                bytes[index] = byte
                let parsed = Geohash12(string: String(decoding: bytes, as: UTF8.self))
                XCTAssertEqual(parsed != nil, allowed.contains(byte), "Byte \(byte) at index \(index)")
            }
        }
    }

    func testEveryPrecisionMatchesBisectionAtAndAroundBoundaries() {
        var points = [
            CLLocationCoordinate2D(latitude: -78, longitude: -154.24),
            CLLocationCoordinate2D(latitude: 57.64911063015461, longitude: 10.40743969380855)
        ]
        let step = 180.0 / Double(1 << 30)
        for latitude in [-90, -90 + step, -45, -1.40625, -step, 0, step, 0.703125, 45, 90 - step, 90] {
            for value in [latitude.nextDown, latitude, latitude.nextUp] where abs(value) <= 90 {
                points.append(.init(latitude: value, longitude: -2 * value))
            }
        }
        let fixtures = points.map { ($0, referenceHash($0)) }
        func check<L>(_ type: LengthedGeohash<L>.Type, length: Int, line: UInt = #line) {
            XCTAssertEqual(L.length, UInt32(length), line: line)
            XCTAssertNil(type.init(rawValue: 1 << (5 * length)), line: line)
            for (point, expected) in fixtures {
                let hash = type.init(point)
                let text = String(expected.prefix(length))
                XCTAssertEqual(hash.string, text, line: line)
                XCTAssertEqual(type.init(string: text), hash, line: line)
                XCTAssertEqual(type.init(rawValue: hash.rawValue), hash, line: line)
                XCTAssertEqual(Geohash12(point).toLowerLength(), hash, line: line)
            }
        }

        check(Geohash1.self, length: 1)
        check(Geohash2.self, length: 2)
        check(Geohash3.self, length: 3)
        check(Geohash4.self, length: 4)
        check(Geohash5.self, length: 5)
        check(Geohash6.self, length: 6)
        check(Geohash7.self, length: 7)
        check(Geohash8.self, length: 8)
        check(Geohash9.self, length: 9)
        check(Geohash10.self, length: 10)
        check(Geohash11.self, length: 11)
        check(Geohash12.self, length: 12)
    }
}

// Independent bit-by-bit encoder with the original strict midpoint comparison.
private func referenceHash(_ point: CLLocationCoordinate2D) -> String {
    let alphabet = Array("0123456789bcdefghjkmnpqrstuvwxyz")
    var lower = [-180.0, -90.0]
    var upper = [180.0, 90.0]
    let value = [point.longitude, point.latitude]
    var result = ""
    var digit = 0
    for bit in 0..<60 {
        let axis = bit % 2
        let midpoint = (lower[axis] + upper[axis]) / 2
        digit <<= 1
        if value[axis] > midpoint {
            lower[axis] = midpoint
            digit |= 1
        } else {
            upper[axis] = midpoint
        }
        if bit % 5 == 4 {
            result.append(alphabet[digit])
            digit = 0
        }
    }
    return result
}
