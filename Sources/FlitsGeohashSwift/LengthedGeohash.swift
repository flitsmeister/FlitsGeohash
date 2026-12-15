//
//  LengthedGeohash.swift
//  
//
//  Created by Maarten Zonneveld on 21/05/2024.
//

#if canImport(CoreLocation)
import CoreLocation
#endif

/// The number of base32 characters in a packed geohash. Must be in 1...12.
public protocol GeohashLengthed {
    static var length: UInt32 { get }
}

public enum GeohashLength12: GeohashLengthed {
    public static let length: UInt32 = 12
}
public enum GeohashLength11: GeohashLengthed {
    public static let length: UInt32 = 11
}
public enum GeohashLength10: GeohashLengthed {
    public static let length: UInt32 = 10
}
public enum GeohashLength9: GeohashLengthed {
    public static let length: UInt32 = 9
}
public enum GeohashLength8: GeohashLengthed {
    public static let length: UInt32 = 8
}
public enum GeohashLength7: GeohashLengthed {
    public static let length: UInt32 = 7
}
public enum GeohashLength6: GeohashLengthed {
    public static let length: UInt32 = 6
}
public enum GeohashLength5: GeohashLengthed {
    public static let length: UInt32 = 5
}
public enum GeohashLength4: GeohashLengthed {
    public static let length: UInt32 = 4
}
public enum GeohashLength3: GeohashLengthed {
    public static let length: UInt32 = 3
}
public enum GeohashLength2: GeohashLengthed {
    public static let length: UInt32 = 2
}
public enum GeohashLength1: GeohashLengthed {
    public static let length: UInt32 = 1
}

public typealias Geohash12 = LengthedGeohash<GeohashLength12>
public typealias Geohash11 = LengthedGeohash<GeohashLength11>
public typealias Geohash10 = LengthedGeohash<GeohashLength10>
public typealias Geohash9 = LengthedGeohash<GeohashLength9>
public typealias Geohash8 = LengthedGeohash<GeohashLength8>
public typealias Geohash7 = LengthedGeohash<GeohashLength7>
public typealias Geohash6 = LengthedGeohash<GeohashLength6>
public typealias Geohash5 = LengthedGeohash<GeohashLength5>
public typealias Geohash4 = LengthedGeohash<GeohashLength4>
public typealias Geohash3 = LengthedGeohash<GeohashLength3>
public typealias Geohash2 = LengthedGeohash<GeohashLength2>
public typealias Geohash1 = LengthedGeohash<GeohashLength1>

public struct LengthedGeohash<Length: GeohashLengthed>: RawRepresentable, Hashable, Sendable {
    /// Right-aligned base32 digits, five bits each, most significant digit first.
    /// The length is carried by the type, including any leading zero digits.
    public let rawValue: UInt64

    @inlinable
    internal static var length: Int {
        let length = Length.length
        precondition((1...12).contains(length), "Packed geohash length must be in 1...12")
        return Int(length)
    }

    @inlinable
    internal init(bits: UInt64) {
        rawValue = bits
    }

    @inlinable
    public init?(rawValue: UInt64) {
        guard rawValue < 1 << (5 * Self.length) else { return nil }
        self.rawValue = rawValue
    }

    /// Accepts ASCII geohash digits in either case. The output is lowercase.
    public init?(string: String) {
        guard let bits = GeohashBase32.parse(string, length: Self.length) else { return nil }
        rawValue = bits
    }

    public var string: String {
        GeohashBase32.string(rawValue, length: Self.length)
    }

    public init(_ coordinate: CLLocationCoordinate2D) {
        let cell = GeohashGrid(length: Length.length).cell(for: coordinate)
        rawValue = cell.packed(length: Self.length)
    }

    @inlinable
    public func neighbors() -> Neighbors {
        let north = adjacent(direction: .north)
        let south = adjacent(direction: .south)
        return Neighbors(
            north: north,
            south: south,
            west: adjacent(direction: .west),
            east: adjacent(direction: .east),
            northWest: north.adjacent(direction: .west),
            northEast: north.adjacent(direction: .east),
            southWest: south.adjacent(direction: .west),
            southEast: south.adjacent(direction: .east)
        )
    }

    @inlinable
    public func adjacent(direction: Geohash.Direction) -> LengthedGeohash {
        let length = Self.length
        let mask = direction.axisMask(length: length) & ((1 << (5 * length)) - 1)
        return Self(bits: direction.move(rawValue, mask: mask))
    }

    @inlinable
    public func toLowerLength<L: GeohashLengthed>() -> LengthedGeohash<L>? {
        let difference = Self.length - LengthedGeohash<L>.length
        guard difference >= 0 else { return nil }
        return .init(bits: rawValue >> (difference * 5))
    }

    /// An invalid center or a negative or nonfinite delta returns an empty array.
    public static func hashesForRegion(
        centerCoordinate: CLLocationCoordinate2D,
        latitudeDelta: CLLocationDegrees,
        longitudeDelta: CLLocationDegrees
    ) -> [LengthedGeohash] {
        let length = Self.length
        return GeohashGrid(length: Length.length).region(
            center: centerCoordinate,
            latitudeDelta: latitudeDelta,
            longitudeDelta: longitudeDelta
        ) { Self(bits: $0.packed(length: length)) }
    }
}

extension LengthedGeohash {

    public struct Neighbors: Hashable, Sendable {
        public let north: LengthedGeohash
        public let south: LengthedGeohash
        public let west: LengthedGeohash
        public let east: LengthedGeohash
        public let northWest: LengthedGeohash
        public let northEast: LengthedGeohash
        public let southWest: LengthedGeohash
        public let southEast: LengthedGeohash

        @inlinable
        public init(
            north: LengthedGeohash,
            south: LengthedGeohash,
            west: LengthedGeohash,
            east: LengthedGeohash,
            northWest: LengthedGeohash,
            northEast: LengthedGeohash,
            southWest: LengthedGeohash,
            southEast: LengthedGeohash
        ) {
            self.north = north
            self.south = south
            self.west = west
            self.east = east
            self.northWest = northWest
            self.northEast = northEast
            self.southWest = southWest
            self.southEast = southEast
        }

        @inlinable
        public var allNeighbors: Set<LengthedGeohash> {
            [north, south, west, east, northWest, northEast, southWest, southEast]
        }

        @inlinable
        public func allNeighbors(and center: LengthedGeohash) -> Set<LengthedGeohash> {
            [north, south, west, east, northWest, northEast, southWest, southEast, center]
        }
    }
}
