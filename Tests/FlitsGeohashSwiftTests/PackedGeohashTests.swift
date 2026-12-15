import XCTest
import FlitsGeohash
#if canImport(CoreLocation)
import CoreLocation
#endif

final class PackedGeohashTests: XCTestCase {
    func testRawValuesAndLeadingZeros() throws {
        XCTAssertEqual(MemoryLayout<Geohash5>.stride, MemoryLayout<UInt64>.stride)
        XCTAssertEqual(MemoryLayout<Geohash12>.stride, MemoryLayout<UInt64>.stride)
        XCTAssertEqual(Geohash2(rawValue: 0)?.string, "00")
        XCTAssertEqual(Geohash2(string: "0z")?.rawValue, 31)
        XCTAssertEqual(Geohash2(string: "10")?.rawValue, 32)
        XCTAssertEqual(Geohash12(rawValue: (1 << 60) - 1)?.string, "zzzzzzzzzzzz")
        XCTAssertNil(Geohash12(rawValue: 1 << 60))
        XCTAssertNil(Geohash1(rawValue: 32))
        XCTAssertNil(Geohash5(rawValue: .max))

        let hash = try XCTUnwrap(Geohash12(string: "000u4pruydqq"))
        let prefix: Geohash5? = hash.toLowerLength()
        XCTAssertEqual(prefix?.string, "000u4")
        XCTAssertEqual(Geohash12(rawValue: hash.rawValue), hash)
    }

    func testParsingValidatesAndCanonicalizesText() throws {
        let upper = try XCTUnwrap(Geohash5(string: "U4pRU"))
        let lower = try XCTUnwrap(Geohash5(string: "u4pru"))
        XCTAssertEqual(upper.string, "u4pru")
        XCTAssertEqual(Set([upper, lower]).count, 1)
        for invalid in ["", "u4pr", "u4pruu", "u4pr!", "u4pr\0", "u4pé", "u4pr🌐", "u4pra", "u4pri", "u4plu", "u4prO"] {
            XCTAssertNil(Geohash5(string: invalid))
        }
    }

    func testAllPrecisionsMatchBisectionAtAndAroundBoundaries() {
        var points = [CLLocationCoordinate2D(latitude: 57.64911063015461, longitude: 10.40743969380855)]
        for latitude in [-90.0, -45, -1.40625, 0, 0.703125, 45, 90] {
            for value in [latitude.nextDown, latitude, latitude.nextUp] where abs(value) <= 90 {
                points.append(.init(latitude: value, longitude: -2 * value))
            }
        }
        for point in points {
            let expected = referenceHash(point)
            for length in 1...22 {
                XCTAssertEqual(point.geohash(length: UInt32(length)), String(expected.prefix(length)))
            }
            XCTAssertEqual(Geohash12(point).string, String(expected.prefix(12)))
        }
    }

    func testEveryOneAndTwoDigitCellAndItsNeighbors() {
        checkGrid(Geohash1.self, columns: 8, rows: 4)
        checkGrid(Geohash2.self, columns: 32, rows: 32)
    }

    private func checkGrid<L>(_ type: LengthedGeohash<L>.Type, columns: Int, rows: Int) {
        func cell(_ x: Int, _ y: Int) -> LengthedGeohash<L> {
            let longitude = (Double((x + columns) % columns) + 0.5) * 360 / Double(columns) - 180
            let latitude = (Double((y + rows) % rows) + 0.5) * 180 / Double(rows) - 90
            return type.init(.init(latitude: latitude, longitude: longitude))
        }

        var cells = Set<LengthedGeohash<L>>()
        for y in 0..<rows {
            for x in 0..<columns {
                let center = cell(x, y)
                cells.insert(center)
                XCTAssertEqual(type.init(string: center.string), center)
                let neighbors = center.neighbors()
                XCTAssertEqual(neighbors.north, cell(x, y + 1))
                XCTAssertEqual(neighbors.south, cell(x, y - 1))
                XCTAssertEqual(neighbors.east, cell(x + 1, y))
                XCTAssertEqual(neighbors.west, cell(x - 1, y))
                XCTAssertEqual(neighbors.northEast, cell(x + 1, y + 1))
                XCTAssertEqual(neighbors.northWest, cell(x - 1, y + 1))
                XCTAssertEqual(neighbors.southEast, cell(x + 1, y - 1))
                XCTAssertEqual(neighbors.southWest, cell(x - 1, y - 1))
                XCTAssertEqual(Set(neighbors.allNeighbors.map(\.string)), Geohash.neighbors(hash: center.string)?.allNeighbors)
            }
        }
        XCTAssertEqual(cells.count, columns * rows)
    }

    func testCarryAcrossAllDigits() throws {
        let maximum = try XCTUnwrap(Geohash12(string: "zzzzzzzzzzzz"))
        XCTAssertEqual(maximum.neighbors().northEast.rawValue, 0)
        XCTAssertEqual(maximum.adjacent(direction: .east).string, "bpbpbpbpbpbp")
        let long = String(repeating: "z", count: 22)
        XCTAssertEqual(Geohash.neighbors(hash: long)?.northEast, String(repeating: "0", count: 22))
        XCTAssertEqual(Geohash.adjacent(hash: "U4PRUYDQQVJ", direction: .east), "U4PRUYDQQVn")
    }

    func testRegionTraversalOrderAndStepLimit() {
        let origin = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        let expected = ["ebpbpb", "s00000", "7zzzzz", "kpbpbp"]
        XCTAssertEqual(Geohash6.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 0.01, longitudeDelta: 0.01
        ).map(\.string), expected)
        XCTAssertEqual(Geohash.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 0.01, longitudeDelta: 0, length: 6
        ), ["ebpbpb", "7zzzzz"])
        XCTAssertEqual(Geohash12.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 0, longitudeDelta: 0
        ), [Geohash12(origin)])

        // A two-column region starts a new row after every eastward step.
        let narrow = Geohash8.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 180, longitudeDelta: 0.0002
        )
        XCTAssertEqual(narrow.count, 200_001)
        XCTAssertEqual(narrow.last, narrow[narrow.count - 3].adjacent(direction: .south))
        XCTAssertEqual(Geohash.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 180, longitudeDelta: 360, length: 22
        ).count, 100_001)
    }

    func testRegionCornersClampAtWorldEdges() {
        // At length 1 each cell is 45° wide and 45° high. Regions clip at
        // the edge of the grid even though individual neighbor steps wrap.
        let cases: [(Double, Double, [String])] = [
            (70, 160, ["y", "z", "w", "x"]),
            (-70, -160, ["2", "3", "0", "1"])
        ]
        for (latitude, longitude, expected) in cases {
            let center = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
            let strings = Geohash.hashesForRegion(
                centerCoordinate: center, latitudeDelta: 100, longitudeDelta: 100, length: 1
            )
            let packed = Geohash1.hashesForRegion(
                centerCoordinate: center, latitudeDelta: 100, longitudeDelta: 100
            )
            XCTAssertEqual(strings, expected)
            XCTAssertEqual(packed.map(\.string), expected)
        }
    }

    func testEachBase32DigitInBothCases() {
        for (index, digit) in "0123456789bcdefghjkmnpqrstuvwxyz".enumerated() {
            let text = String(digit)
            XCTAssertEqual(Geohash1(string: text)?.rawValue, UInt64(index))
            XCTAssertEqual(Geohash1(string: text.uppercased())?.rawValue, UInt64(index))
            XCTAssertEqual(Geohash1(rawValue: UInt64(index))?.string, text)
        }
    }

    func testEveryPackedAliasRoundTripsAtItsDeclaredPrecision() {
        let point = CLLocationCoordinate2D(latitude: -78, longitude: -154.24)
        let expected = "0d4k60tc5d0h"

        func check<L>(_ type: LengthedGeohash<L>.Type, length: Int, line: UInt = #line) {
            let text = String(expected.prefix(length))
            let hash = type.init(point)
            XCTAssertEqual(hash.string, text, line: line)
            XCTAssertEqual(type.init(string: text), hash, line: line)
            XCTAssertEqual(type.init(rawValue: hash.rawValue), hash, line: line)
            XCTAssertNil(type.init(rawValue: 1 << (5 * length)), line: line)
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
    for bit in 0..<110 {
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
