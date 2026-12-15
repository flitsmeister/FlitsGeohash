import XCTest
import FlitsGeohash
#if canImport(CoreLocation)
import CoreLocation
#endif

final class RegionTests: XCTestCase {
    private let origin = CLLocationCoordinate2D(latitude: 0, longitude: 0)

    func testKnownRegion() {
        let hashes = Geohash3.hashesForRegion(
            centerCoordinate: .init(latitude: 57.64911063015461, longitude: 10.40743969380855),
            latitudeDelta: 2,
            longitudeDelta: 2
        )
        XCTAssertEqual(hashes.map(\.string).sorted(), ["u4n", "u4p", "u4q", "u4r", "u60", "u62"])
    }

    func testTraversalStartsInTheNorthwestAndMovesEast() {
        let hashes = Geohash6.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 0.01, longitudeDelta: 0.01
        )
        XCTAssertEqual(hashes.map(\.string), ["ebpbpb", "s00000", "7zzzzz", "kpbpbp"])
        for hash in hashes {
            XCTAssertEqual(hash.neighbors().allNeighbors.count, 8)
        }
    }

    func testRegionCornersClipAtWorldEdges() {
        let cases: [(Double, Double, [String])] = [
            (70, 160, ["y", "z", "w", "x"]),
            (-70, -160, ["2", "3", "0", "1"])
        ]
        for (latitude, longitude, expected) in cases {
            let hashes = Geohash1.hashesForRegion(
                centerCoordinate: .init(latitude: latitude, longitude: longitude),
                latitudeDelta: 100,
                longitudeDelta: 100
            )
            XCTAssertEqual(hashes.map(\.string), expected)
        }
    }

    func testInvalidRegionsReturnNoCells() {
        func check(_ center: CLLocationCoordinate2D, _ dy: Double, _ dx: Double, line: UInt = #line) {
            XCTAssertTrue(Geohash8.hashesForRegion(
                centerCoordinate: center, latitudeDelta: dy, longitudeDelta: dx
            ).isEmpty, line: line)
        }

        for span in [-0.01, -.leastNonzeroMagnitude, .nan, .infinity, -.infinity] {
            check(origin, span, 0)
            check(origin, 0, span)
        }
        for latitude in [91.0, -91, .nan, .infinity, -.infinity] {
            check(.init(latitude: latitude, longitude: 0), 0, 0)
            check(.init(latitude: 0, longitude: 2 * latitude), 0, 0)
        }
    }

    func testZeroSpansStillCoverThePointOrLine() {
        XCTAssertEqual(Geohash6.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 0, longitudeDelta: 0
        ), [Geohash6(origin)])
        XCTAssertEqual(Geohash6.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 0, longitudeDelta: 0.01
        ).map(\.string), ["7zzzzz", "kpbpbp"])
        XCTAssertEqual(Geohash6.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 0.01, longitudeDelta: 0
        ).map(\.string), ["ebpbpb", "7zzzzz"])
    }

    func testTraversalBudgetAllowsExtraRowStarts() {
        // Length 8 has 20 bits per axis. This region spans 50,001 rows
        // and two columns, so its 100,002 cells only cost 50,001 east steps.
        let height = 50_000 * (180.0 / Double(1 << 20))
        let narrow = Geohash8.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: height, longitudeDelta: 0.0002
        )
        XCTAssertEqual(narrow.count, 100_002)
        XCTAssertEqual(narrow.last, Geohash8(.init(latitude: -height / 2, longitude: 0.0001)))

        let column = Geohash8.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 180, longitudeDelta: 0
        )
        XCTAssertEqual(column.count, 100_001)
    }

    func testTraversalBudgetStopsPartwayThroughCoverage() {
        let narrow = Geohash8.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 180, longitudeDelta: 0.0002
        )
        XCTAssertEqual(narrow.count, 200_001)
        XCTAssertEqual(narrow.last, narrow.dropLast(2).last?.adjacent(direction: .south))

        // The entire world has 2^60 cells at this precision.
        let world = Geohash12.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 180, longitudeDelta: 360
        )
        XCTAssertEqual(world.count, 100_001)
        XCTAssertEqual(world.first?.string, "bpbpbpbpbpbp")
        XCTAssertEqual(world.last, world.dropLast().last?.adjacent(direction: .east))
    }

    func testClippingAtMaximumPrecisionMatchesExactBounds() {
        // At length 12 the cell widths are 360/2^30 and 180/2^30 degrees.
        let latStep = 180.0 / Double(1 << 30)
        let lonStep = 360.0 / Double(1 << 30)
        let exact = Geohash12.hashesForRegion(
            centerCoordinate: .init(latitude: 90 - latStep, longitude: 180 - lonStep),
            latitudeDelta: 2 * latStep,
            longitudeDelta: 2 * lonStep
        )
        let clipped = Geohash12.hashesForRegion(
            centerCoordinate: .init(latitude: 90, longitude: 180),
            latitudeDelta: 4 * latStep,
            longitudeDelta: 4 * lonStep
        )
        XCTAssertEqual(exact, clipped)
        // The lower edge belongs to the lower cell on both axes.
        XCTAssertEqual(clipped.count, 9)
        XCTAssertEqual(clipped.dropFirst(2).first?.string, "zzzzzzzzzzzz")
    }
}
