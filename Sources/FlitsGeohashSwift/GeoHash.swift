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

    public static func adjacent(hash: String, direction: Direction) -> String {
        GeohashBase32.adjacent(hash, direction: direction)
    }

    public static func neighbors(hash: String) -> Neighbors {
        let north = adjacent(hash: hash, direction: .north)
        let south = adjacent(hash: hash, direction: .south)
        return Neighbors(
            north: north,
            south: south,
            west: adjacent(hash: hash, direction: .west),
            east: adjacent(hash: hash, direction: .east),
            northWest: adjacent(hash: north, direction: .west),
            northEast: adjacent(hash: north, direction: .east),
            southWest: adjacent(hash: south, direction: .west),
            southEast: adjacent(hash: south, direction: .east)
        )
    }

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
