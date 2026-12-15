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
