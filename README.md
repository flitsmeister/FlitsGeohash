# FlitsGeohash


[![Swift](https://github.com/flitsmeister/FlitsGeohash/actions/workflows/swift.yml/badge.svg)](https://github.com/flitsmeister/FlitsGeohash/actions/workflows/swift.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

`FlitsGeohash` is a pure Swift package for working with geohashes on Apple platforms, Linux, and Android. Fixed-length hashes store one `UInt64`. You can encode coordinates, find neighbors, reduce precision and cover a region without creating strings.

## Features

- Encode `CLLocationCoordinate2D` values into geohash strings
- Get adjacent geohashes in the four cardinal directions, including boundary wraparound
- Fetch all 8 neighboring geohashes, including boundary wraparound
- Generate the geohashes that cover a map region
- Work with packed hashes at lengths `1...12` and strings at lengths `1...22`
- Use the same coordinate API on Linux and Android without depending on `CoreLocation`
- No Foundation dependency on Linux or Android

## Requirements

- Swift 6.0+
- Apple platforms where `CoreLocation` is available
- Linux
- Android with a matching Swift Android SDK and NDK (cross-compiled with Swift 6.4.1 and NDK r30)

When `CoreLocation` is unavailable, `FlitsGeohash` provides compatible `CLLocationCoordinate2D`, `CLLocationDegrees`, and `CLLocationCoordinate2DIsValid` definitions so the public API stays the same across platforms.

## Installation

The examples below target the 2.x API. Add the package to your `Package.swift` dependencies.

```swift
dependencies: [
    .package(url: "https://github.com/flitsmeister/FlitsGeohash.git", from: "2.0.0")
]
```

Then add the product to your target.

```swift
targets: [
    .target(
        name: "YourTarget",
        dependencies: [
            .product(name: "FlitsGeohash", package: "FlitsGeohash")
        ]
    )
]
```

## Usage

### Work with packed geohashes

```swift
#if canImport(CoreLocation)
import CoreLocation
#endif
import FlitsGeohash

let coordinate = CLLocationCoordinate2D(
    latitude: 57.64911063015461,
    longitude: 10.40743969380855
)

let hash = Geohash11(coordinate)
let north = hash.adjacent(direction: .north)
let nearby = hash.neighbors().allNeighbors(and: hash)
let prefix: Geohash5? = hash.toLowerLength()

print(hash.string)    // "u4pruydqqvj"
print(north.string)   // "u4pruydqqvm"
print(nearby.count)   // 9
print(prefix?.string as Any) // Optional("u4pru")
```

For repeated operations, keep values as `Geohash1` through `Geohash12` and read `.string` when you need text. Each read formats the digits again.

The `rawValue` stores five bits per base32 digit, right-aligned with the first digit most significant. The type supplies the length. Store the length separately if a column or message can contain different precisions.

```swift
let key: UInt64 = hash.rawValue
let restored = Geohash11(rawValue: key)  // nil if any bits above the low 55 are set
print(Geohash2(rawValue: 31)?.string as Any) // Optional("0z")
```

### Migrating from 1.x

- `init(string:)` now returns an optional. It rejects the wrong length and characters outside the geohash alphabet. Uppercase ASCII letters are accepted and rendered in lowercase, so equivalent spellings now compare equal.
- `Geohash.adjacent(hash:direction:)` and `Geohash.neighbors(hash:)` now return optionals. They validate the entire input, including the prefix. The corresponding methods on packed values still return nonoptional results.
- A custom `GeohashLengthed` must declare a constant length in `1...12`. A 13th digit would require 65 bits. Use the string API for longer hashes.
- The internal C target has been removed. Import `FlitsGeohash` for all operations.

```swift
if let parsed = Geohash5(string: "U4PRU") {
    print(parsed.string) // "u4pru"
}
```

### Encode a coordinate as text

```swift
let text = Geohash.hash(coordinate, length: 11)
// "u4pruydqqvj"

let shortHash = coordinate.geohash(length: 5)
// "u4pru"
```

The string-based API accepts geohash lengths from `1...22`.

On Linux and Android, the snippet above works unchanged. `FlitsGeohash` exposes a compatible coordinate type when `CoreLocation` is not available.

### Adjacent cells and neighbors

String lookups accept 1–22 ASCII geohash digits in either case. Empty input, invalid characters, embedded NULs and longer strings return `nil`. A move preserves the case of the untouched prefix.

```swift
if let northText = Geohash.adjacent(hash: text, direction: .north) {
    print(northText) // "u4pruydqqvm"
}

if let neighbors = Geohash.neighbors(hash: text) {
    print(neighbors.east)       // "u4pruydqqvn"
    print(neighbors.southWest)  // "u4pruydqquu"
    print(neighbors.allNeighbors)
}
```

Adjacent cells wrap at world boundaries.

```swift
let eastEdge = Geohash.adjacent(hash: "zzzzzz", direction: .east)
// Optional("bpbpbp")

let westEdge = Geohash.adjacent(hash: "000000", direction: .west)
// Optional("pbpbpb")
```

### Cover a region with geohashes

```swift
let hashes = Geohash.hashesForRegion(
    centerCoordinate: .init(latitude: 57.64911063015461, longitude: 10.40743969380855),
    latitudeDelta: 2,
    longitudeDelta: 2,
    length: 3
)

print(hashes.sorted())
// ["u4n", "u4p", "u4q", "u4r", "u60", "u62"]
```

Both APIs return an empty array for an invalid center or a negative or nonfinite delta. Zero deltas are allowed. Region bounds are clipped at ±90° latitude and ±180° longitude before encoding. If the region crosses the antimeridian, split it into two requests to include cells on both sides.

The typed version returns the same cells in the same order, from west to east and north to south. Both APIs retain the traversal limit of 100,000 steps. Very large requests can return partial coverage.

```swift
let regionHashes = Geohash3.hashesForRegion(
    centerCoordinate: .init(latitude: 57.64911063015461, longitude: 10.40743969380855),
    latitudeDelta: 2,
    longitudeDelta: 2
)
```

## Tests and benchmarks

```bash
swift test
swift run -c release --package-path Benchmarks Benchmark
```

CI runs the tests on macOS and Ubuntu. See [the benchmark guide](Benchmarks/README.md) for a comparison with 1.4.3 and instructions to reproduce it.

## Android builds

Use the same Swift compiler version as your consuming app, together with its
matching Swift Android SDK. Detour pins that version in `.swift-version`; this
package keeps its Swift 6.0 minimum and does not introduce a separate version pin.

The commands below use Swift 6.4.1, its Android SDK and NDK r30.

```bash
export ANDROID_NDK_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}/ndk/android-ndk-r30"
swift build -c release --swift-sdk swift-6.4.1-RELEASE_android --triple aarch64-unknown-linux-android29
swift build -c release --swift-sdk swift-6.4.1-RELEASE_android --triple x86_64-unknown-linux-android29
```

Here, `swift` must resolve to the matching open-source toolchain. These commands
cross-compile the Swift library without an emulator. Running
Android tests requires an Android device or emulator. Kotlin callers use the
consuming library's JNI bridge.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).
