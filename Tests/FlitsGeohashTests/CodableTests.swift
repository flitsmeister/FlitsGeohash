import Foundation
import XCTest
import FlitsGeohash

final class CodableTests: XCTestCase {
    func testDefaultCodingUsesOnePackedIntegerAndRetainsPrecision() throws {
        let cell = try XCTUnwrap(Geohash2(string: "0z"))
        let data = try JSONEncoder().encode(cell)
        XCTAssertEqual(String(decoding: data, as: UTF8.self), "31")
        let decoded = try JSONDecoder().decode(Geohash2.self, from: data)
        XCTAssertEqual(decoded, cell)
        XCTAssertEqual(decoded.string, "0z")
    }

    func testDefaultCodingRoundTripsTheLargestPackedValueExactly() throws {
        let maximum = (UInt64(1) << 60) - 1
        let cell = try XCTUnwrap(Geohash12(rawValue: maximum))
        let data = try JSONEncoder().encode(cell)
        XCTAssertEqual(String(decoding: data, as: UTF8.self), String(maximum))
        XCTAssertEqual(try JSONDecoder().decode(Geohash12.self, from: data), cell)
    }

    func testDefaultCodingRejectsOutOfRangeAndNonIntegerValues() {
        for input in ["32", "-1", "1.5", "\"z\"", "18446744073709551616"] {
            XCTAssertThrowsError(try JSONDecoder().decode(Geohash1.self, from: Data(input.utf8)), input)
        }
    }

    func testBase32CodingPreservesLeadingZerosAndNormalizesCase() throws {
        let data = Data(#"["0bZ","0Bz","0bz","0BZ"]"#.utf8)
        let cells = try JSONDecoder().decode([Base32Geohash<GeohashLength3>].self, from: data)
        XCTAssertEqual(cells.map(\.value.rawValue), [351, 351, 351, 351])
        let encoded = try JSONEncoder().encode(cells)
        XCTAssertEqual(String(decoding: encoded, as: UTF8.self), #"["0bz","0bz","0bz","0bz"]"#)
    }

    func testBase32CodingRejectsWrongLengthInvalidDigitsAndNumbers() {
        for input in ["\"z\"", "\"0zz\"", "\"0a\"", "31"] {
            XCTAssertThrowsError(
                try JSONDecoder().decode(Base32Geohash<GeohashLength2>.self, from: Data(input.utf8)),
                input
            )
        }
    }
}
