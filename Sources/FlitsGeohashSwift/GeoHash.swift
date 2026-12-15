//
//  Geohash.swift
//  ReportPerformanceTestTests
//
//  Created by Maarten Zonneveld on 07/05/2024.
//

#if canImport(CoreLocation)
import CoreLocation
#endif

public enum Geohash {

    public enum Direction: UInt32, Sendable {
        case north = 0
        case east = 1
        case west = 2
        case south = 3
    }

    public struct Neighbors: Hashable, Sendable {
        public let north: String
        public let south: String
        public let west: String
        public let east: String
        public let northWest: String
        public let northEast: String
        public let southWest: String
        public let southEast: String

        public var allNeighbors: Set<String> {
            [north, south, west, east, northWest, northEast, southWest, southEast]
        }

        public func allNeighbors(and center: String) -> Set<String> {
            [north, south, west, east, northWest, northEast, southWest, southEast, center]
        }
    }

    public static func hash(_ coordinate: CLLocationCoordinate2D, length: UInt32) -> String {
        GeohashGrid(length: length).cell(for: coordinate).string(length: Int(length))
    }

    /// Returns nil unless the entire input consists of 1...22 geohash digits.
    public static func adjacent(hash: String, direction: Direction) -> String? {
        GeohashBase32.adjacent(hash, direction: direction)
    }

    /// Returns nil unless the entire input consists of 1...22 geohash digits.
    public static func neighbors(hash: String) -> Neighbors? {
        GeohashBase32.neighbors(hash)
    }

    /// An invalid center or a negative or nonfinite delta returns an empty array.
    public static func hashesForRegion(
        centerCoordinate: CLLocationCoordinate2D,
        latitudeDelta: CLLocationDegrees,
        longitudeDelta: CLLocationDegrees,
        length: UInt32
    ) -> [String] {
        GeohashGrid(length: length).region(
            center: centerCoordinate,
            latitudeDelta: latitudeDelta,
            longitudeDelta: longitudeDelta
        ) { $0.string(length: Int(length)) }
    }
}
