import XCTest
import FlitsGeohash
#if canImport(CoreLocation)
import CoreLocation
#endif

final class RegionInputTests: XCTestCase {
    func testInvalidRegionsReturnNoCells() {
        let origin = CLLocationCoordinate2D(latitude: 0, longitude: 0)

        func check(_ center: CLLocationCoordinate2D, _ dy: Double, _ dx: Double, line: UInt = #line) {
            XCTAssertTrue(Geohash8.hashesForRegion(
                centerCoordinate: center, latitudeDelta: dy, longitudeDelta: dx
            ).isEmpty, line: line)
            XCTAssertTrue(Geohash.hashesForRegion(
                centerCoordinate: center, latitudeDelta: dy, longitudeDelta: dx, length: 8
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
        let origin = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        XCTAssertEqual(Geohash6.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 0, longitudeDelta: 0
        ), [Geohash6(origin)])
        XCTAssertEqual(Geohash.hashesForRegion(
            centerCoordinate: origin, latitudeDelta: 0, longitudeDelta: 0.01, length: 6
        ), ["7zzzzz", "kpbpbp"])
    }

    func testTraversalBudgetAllowsExtraRowStarts() {
        let origin = CLLocationCoordinate2D(latitude: 0, longitude: 0)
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

    func testClippingAtPositiveWorldEdgesMatchesExactBounds() {
        for length: UInt32 in [12, 21, 22] {
            let lat = 90.0
            let lon = 180.0
            // Both rectangles start two representable values below each limit.
            let exact = Geohash.hashesForRegion(
                centerCoordinate: .init(latitude: lat.nextDown, longitude: lon.nextDown),
                latitudeDelta: 2 * lat.ulp, longitudeDelta: 2 * lon.ulp, length: length
            )
            let clipped = Geohash.hashesForRegion(
                centerCoordinate: .init(latitude: lat, longitude: lon),
                latitudeDelta: 4 * lat.ulp, longitudeDelta: 4 * lon.ulp, length: length
            )
            XCTAssertFalse(exact.isEmpty)
            XCTAssertEqual(exact, clipped)
            if length == 22 {
                XCTAssertEqual(clipped.count, 49)
            }
        }
    }
}
