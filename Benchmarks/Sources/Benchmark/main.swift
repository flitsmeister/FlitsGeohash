import Dispatch
import FlitsGeohash
#if canImport(CoreLocation)
import CoreLocation
#endif

// Each batch writes a result array. Compare it to the warm-up result after
// stopping the clock so the optimizer cannot discard the work.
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
    let hashes = measure("Geohash5 encode") { coordinates.map { Geohash5($0) } }
    let precise = measure("Geohash11 encode") { coordinates.map { Geohash11($0) } }
    let prefixes = measure("Geohash11 to Geohash5") { precise.map { $0.toLowerLength() as Geohash5? } }
    precondition(prefixes == hashes.map(Optional.some))

    let north = measure("Geohash5 adjacent") { hashes.map { $0.adjacent(direction: .north) } }
    let neighbors = measure("Geohash5 neighbors") { hashes.map { $0.neighbors() } }
    precondition(neighbors.map(\.north) == north)

    // Measure both prebuilt keys and an end-to-end neighborhood query.
    let keys = Set(hashes.enumerated().compactMap { $0.offset.isMultiple(of: 2) ? $0.element : nil })
    let hits = measure("Geohash5 set contains") { hashes.map(keys.contains) }
    precondition(hits.contains(true) && hits.contains(false))

    let queries = coordinates.prefix(10_000).indices
    let targets = queries.map { hashes[$0.isMultiple(of: 2) ? $0 : $0 + 1] }
    let lookups = measure("Geohash5 neighborhood lookup") {
        queries.map { index in
            let hash = Geohash5(coordinates[index])
            return hash.neighbors().allNeighbors(and: hash).contains(targets[index])
        }
    }
    precondition(lookups.contains(true) && lookups.contains(false))

    let centers = coordinates.prefix(2_000)
    let regions = measure("Geohash5 region") {
        centers.map {
            Geohash5.hashesForRegion(centerCoordinate: $0, latitudeDelta: 0.18, longitudeDelta: 0.14)
        }
    }
    precondition(zip(regions, hashes).allSatisfy { $0.contains($1) })

    // Keep conversion costs separate from operations on packed keys.
    let strings = measure("Geohash5 string") { hashes.map { $0.string } }
    let formatted = measure("Geohash5 encode + string") { coordinates.map { Geohash5($0).string } }
    precondition(formatted == strings)
    let parsed = measure("Geohash5 init(string:)") { strings.map { Geohash5(string: $0) as Geohash5? } }
    precondition(parsed == prefixes)
}

run()
