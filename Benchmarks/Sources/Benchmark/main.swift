import Dispatch
import FlitsGeohash
#if canImport(CoreLocation)
import CoreLocation
#endif

// Use the same public APIs and the same inputs on both revisions. Keep the
// returned arrays alive through the end timestamp and check them outside it.
@discardableResult
func measure<Result: Equatable>(_ name: String, _ body: () -> [Result]) -> [Result] {
    let expected = body()
    var samples = [UInt64]()
    for _ in 0..<11 {
        let start = DispatchTime.now().uptimeNanoseconds
        let result = body()
        let elapsed = DispatchTime.now().uptimeNanoseconds - start
        precondition(result == expected)
        samples.append(elapsed)
    }
    let median = samples.sorted()[samples.count / 2]
    let ns = Double(median) / Double(expected.count)
    print("\(name),\(expected.count),\((ns * 100).rounded() / 100)")
    return expected
}

// All strings come from valid coordinates. Unwrap the failable 2.x API and
// keep the measured result arrays identical when building against 1.x.
func requireValid<T>(_ value: T?) -> T {
    guard let value else { preconditionFailure("Rejected an encoded geohash") }
    return value
}

func fixtures(count: Int) -> [CLLocationCoordinate2D] {
    var state: UInt64 = 1234567
    func sample() -> Double {
        state = state &* 6364136223846793005 &+ 1
        return Double(state >> 11) * 0x1p-53
    }
    return (0..<count).map { _ in
        CLLocationCoordinate2D(latitude: sample() * 178 - 89, longitude: sample() * 358 - 179)
    }
}

func run() {
    let coordinates = fixtures(count: 50_000)
    print("operation,count,median_ns_per_call")
    for length: UInt32 in [5, 11, 22] {
        let strings = measure("String\(length) encode") {
            coordinates.map { Geohash.hash($0, length: length) }
        }
        measure("String\(length) adjacent") {
            strings.map { requireValid(Geohash.adjacent(hash: $0, direction: .north)) }
        }
        measure("String\(length) neighbors") {
            strings.map { requireValid(Geohash.neighbors(hash: $0)) }
        }
    }

    let hashes = measure("Geohash5 encode") { coordinates.map { Geohash5($0) } }
    let precise = measure("Geohash11 encode") { coordinates.map { Geohash11($0) } }
    let strings = measure("Geohash5 string") { hashes.map { $0.string } }
    let formatted = measure("Geohash5 encode + string") { coordinates.map { Geohash5($0).string } }
    precondition(formatted == strings)
    let parsed = measure("Geohash5 init(string:)") { strings.map { Geohash5(string: $0) as Geohash5? } }
    precondition(parsed == hashes.map(Optional.some))
    measure("Geohash5 adjacent") { hashes.map { $0.adjacent(direction: .north) } }
    measure("Geohash5 neighbors") { hashes.map { $0.neighbors() } }
    let prefixes = measure("Geohash11 to Geohash5") { precise.map { $0.toLowerLength() as Geohash5? } }
    precondition(prefixes == parsed)

    // Alternate hits and misses in a prebuilt spatial index.
    let keys = Set(hashes.enumerated().compactMap { $0.offset.isMultiple(of: 2) ? $0.element : nil })
    let stringKeys = Set(keys.map(\.string))
    let stringHits = measure("String5 set contains") { strings.map(stringKeys.contains) }
    let hits = measure("Geohash5 set contains") { hashes.map(keys.contains) }
    precondition(stringHits == hits)

    // Compare the cost of the same encode + expand + membership query, including
    // constructing each set. Both variants return exactly the same booleans.
    let queries = coordinates.prefix(10_000).indices
    let targets = queries.map { hashes[$0.isMultiple(of: 2) ? $0 : $0 + 1] }
    let targetStrings = targets.map(\.string)
    let stringLookups = measure("String5 neighborhood lookup") {
        queries.map { index in
            let hash = Geohash.hash(coordinates[index], length: 5)
            return requireValid(Geohash.neighbors(hash: hash)).allNeighbors(and: hash).contains(targetStrings[index])
        }
    }
    let lookups = measure("Geohash5 neighborhood lookup") {
        queries.map { index in
            let hash = Geohash5(coordinates[index])
            return hash.neighbors().allNeighbors(and: hash).contains(targets[index])
        }
    }

    precondition(stringLookups == lookups)

    let centers = coordinates.prefix(2_000)
    let stringRegions = measure("String5 region") {
        centers.map {
            Geohash.hashesForRegion(centerCoordinate: $0, latitudeDelta: 0.18, longitudeDelta: 0.14, length: 5)
        }
    }
    let regions = measure("Geohash5 region") {
        centers.map {
            Geohash5.hashesForRegion(centerCoordinate: $0, latitudeDelta: 0.18, longitudeDelta: 0.14)
        }
    }
    precondition(regions.map { $0.map(\.string) } == stringRegions)
}

run()
