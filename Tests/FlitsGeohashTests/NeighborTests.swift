import XCTest
import FlitsGeohash
#if canImport(CoreLocation)
import CoreLocation
#endif

final class NeighborTests: XCTestCase {
    func testKnownCellAndNeighborSets() throws {
        func parse(_ text: String) throws -> Geohash11 {
            try XCTUnwrap(Geohash11(string: text))
        }

        let center = try parse("u4pruydqqvj")
        let expected = try Geohash11.Neighbors(
            north: parse("u4pruydqqvm"),
            south: parse("u4pruydqquv"),
            west: parse("u4pruydqqvh"),
            east: parse("u4pruydqqvn"),
            northWest: parse("u4pruydqqvk"),
            northEast: parse("u4pruydqqvq"),
            southWest: parse("u4pruydqquu"),
            southEast: parse("u4pruydqquy")
        )
        let neighbors = center.neighbors()
        XCTAssertEqual(neighbors, expected)
        XCTAssertEqual(neighbors.allNeighbors.count, 8)
        XCTAssertFalse(neighbors.allNeighbors.contains(center))
        XCTAssertEqual(neighbors.allNeighbors(and: center), neighbors.allNeighbors.union([center]))
    }

    func testCardinalStepsWrapAtWorldEdges() throws {
        let cases: [(String, GeohashDirection, String)] = [
            ("bpbpbp", .north, "000000"),
            ("zzzzzz", .east, "bpbpbp"),
            ("000000", .south, "bpbpbp"),
            ("000000", .west, "pbpbpb")
        ]
        for (text, direction, expected) in cases {
            let hash = try XCTUnwrap(Geohash6(string: text))
            XCTAssertEqual(hash.adjacent(direction: direction).string, expected)
        }
    }

    func testCarryAndBorrowAcrossAllDigits() throws {
        let maximum = try XCTUnwrap(Geohash12(string: "zzzzzzzzzzzz"))
        let minimum = try XCTUnwrap(Geohash12(rawValue: 0))
        XCTAssertEqual(maximum.neighbors().northEast, minimum)
        XCTAssertEqual(minimum.neighbors().southWest, maximum)
        XCTAssertEqual(maximum.adjacent(direction: .east).string, "bpbpbpbpbpbp")
        XCTAssertEqual(maximum.adjacent(direction: .north).string, "pbpbpbpbpbpb")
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

        var cells: [LengthedGeohash<L>] = []
        for y in (0..<rows).reversed() {
            for x in 0..<columns {
                let center = cell(x, y)
                cells.append(center)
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
                XCTAssertEqual(neighbors.allNeighbors(and: center).count, 9)
            }
        }
        XCTAssertEqual(Set(cells).count, columns * rows)
        let world = type.hashesForRegion(
            centerCoordinate: .init(latitude: 0, longitude: 0), latitudeDelta: 180, longitudeDelta: 360
        )
        XCTAssertEqual(world, cells)
    }
}
