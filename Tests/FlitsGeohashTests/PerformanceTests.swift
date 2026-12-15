//
//  PerformanceTests.swift
//
//  Created by Maarten Zonneveld on 08/05/2024.
//

import XCTest
import FlitsGeohash
#if canImport(CoreLocation)
import CoreLocation
#endif

final class PerformanceTests: XCTestCase {
    private static let coordinates = (0..<50_000).map { index in
        let offset = Double(index) / 50_000
        return CLLocationCoordinate2D(latitude: 51 + offset, longitude: 5 + offset)
    }
    private static let hashes = coordinates.map { Geohash5($0) }

    func testBenchmarkFixturesAreStable() {
        XCTAssertEqual(Self.hashes.count, 50_000)
        XCTAssertEqual(Self.hashes.first?.string, "u15d1")
        XCTAssertEqual(Self.hashes.last?.string, "u1hrb")
    }

    func testHashPerformance() {
        measureResults { Self.coordinates.map { Geohash5($0) } }
    }

    func testAdjacentPerformance() {
        measureResults { Self.hashes.map { $0.adjacent(direction: .north) } }
    }

    func testNeighborsPerformance() {
        measureResults { Self.hashes.map { $0.neighbors() } }
    }

    func testRegionPerformance() {
        let centers = Self.coordinates.prefix(2_000)
        measureResults {
            centers.map {
                Geohash5.hashesForRegion(centerCoordinate: $0, latitudeDelta: 0.18, longitudeDelta: 0.14)
            }
        }
    }

    private func measureResults<T: Equatable>(_ run: @escaping () -> [T]) {
        let expected = run()
        var results = [T]()
        #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS)
        measure(metrics: [XCTClockMetric(), XCTCPUMetric(), XCTMemoryMetric()]) {
            results = run()
        }
        #else
        measure {
            results = run()
        }
        #endif
        XCTAssertEqual(results, expected)
    }
}
