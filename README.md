# FlitsGeohash

[![Swift](https://github.com/flitsmeister/FlitsGeohash/actions/workflows/swift.yml/badge.svg)](https://github.com/flitsmeister/FlitsGeohash/actions/workflows/swift.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

FlitsGeohash is a pure Swift library for Apple platforms, Linux and Android. A geohash occupies one `UInt64`. Its type specifies the precision, from `Geohash1` through `Geohash12`. Encoding, neighbor lookups, prefix extraction and region coverage operate on integers.

## Installation

The 2.x API requires Swift 6.0 or later. Add the package and product to your SwiftPM manifest.

```swift
dependencies: [
    .package(url: "https://github.com/flitsmeister/FlitsGeohash.git", from: "2.0.0")
]
```

```swift
.target(
    name: "YourTarget",
    dependencies: [
        .product(name: "FlitsGeohash", package: "FlitsGeohash")
    ]
)
```

## Usage

### Encode a coordinate

```swift
#if canImport(CoreLocation)
import CoreLocation
#endif
import FlitsGeohash

let coordinate = CLLocationCoordinate2D(
    latitude: 57.64911063015461,
    longitude: 10.40743969380855
)

let cell = Geohash11(coordinate)
let area = Geohash5(coordinate)
print(cell.string) // u4pruydqqvj
print(area.string) // u4pru
```

The coordinate must be valid. A point on a cell boundary belongs to the cell with the lower coordinate. On Linux and Android the package provides compatible coordinate types and a validity check without depending on Foundation.

### Find adjacent cells and neighbors

```swift
let north = cell.adjacent(direction: .north)
let neighbors = cell.neighbors()
let nearby = neighbors.allNeighbors(and: cell)

print(north.string)               // u4pruydqqvm
print(neighbors.southWest.string) // u4pruydqquu
print(neighbors.allNeighbors.count) // 8
print(nearby.count)                 // 9
```

Adjacent cells wrap at the world edges. The four cardinal directions are defined by `GeohashDirection`. Neighbors also include the four diagonals.

### Reduce precision

```swift
let prefix: Geohash5? = cell.toLowerLength()
print(prefix == area) // true
```

The destination type selects the precision. An equal length preserves the value. A longer length returns `nil`.

### Cover a region

```swift
let region = Geohash3.hashesForRegion(
    centerCoordinate: coordinate,
    latitudeDelta: 2,
    longitudeDelta: 2
)
print(region.map(\.string))
// ["u4q", "u4r", "u62", "u4n", "u4p", "u60"]
```

Cells are returned west to east, starting in the northernmost row. Deltas are in degrees. An invalid center or a negative or nonfinite delta returns an empty array. A zero delta can describe a line or a single point.

Bounds clip at ±90° latitude and ±180° longitude. Split a region at the antimeridian if you need cells on both sides. Large regions can return partial coverage after 100,000 steps. Each eastward move counts as one step. For a single column, each southward move counts instead.

### Serialize a geohash

```swift
if let parsed = Geohash5(string: "U4PRU") {
    print(parsed.string) // u4pru
    let key: UInt64 = parsed.rawValue
    let restored = Geohash5(rawValue: key)
    print(restored == parsed) // true
}
```

`init?(string:)` requires exactly the number of ASCII geohash digits specified by the type. It accepts both letter cases and rejects invalid characters, including embedded NULs. The alphabet is `0123456789bcdefghjkmnpqrstuvwxyz`. Each read of `.string` produces lowercase text, preserving leading zeros.

`rawValue` stores five bits per digit, right-aligned with the first digit most significant. `init?(rawValue:)` rejects bits outside the selected precision. Store the length separately when mixing precisions. For example, `"z"` and `"0z"` both have raw value 31.

### Use with Codable

`LengthedGeohash` encodes as one `UInt64`. The decoding type supplies the precision;
values with bits outside that precision are rejected. Use `Base32Geohash` when an
API or existing data expects geohash strings. It encodes one lowercase string,
preserving leading zeros, and rejects invalid text or text of the wrong length.

```swift
import Foundation
import FlitsGeohash

let cell = Geohash2(rawValue: 31)!
let encoder = JSONEncoder()
let decoder = JSONDecoder()

let packedData = try encoder.encode(cell) // 31
let packed = try decoder.decode(Geohash2.self, from: packedData)

let base32Data = try encoder.encode(Base32Geohash(cell)) // "0z"
let base32 = try decoder.decode(Base32Geohash<GeohashLength2>.self, from: base32Data).value
```

If JSON readers cannot represent integers above `2^53 - 1` exactly, use the base32
form for geohashes of length 11 or 12.

## Migrating from 1.x

- Choose a type at the call site. Replace runtime-length encoding and the coordinate extension with a constructor such as `Geohash5(coordinate)`.
- Parse external text once with `init?(string:)` and handle invalid input. Use `adjacent(direction:)` and `neighbors()` on the parsed value. Both return nonoptional results.
- Call `hashesForRegion` on the chosen type. Keep values typed in sets and dictionaries, and use `.string` when writing text.
- The legacy `Geohash` namespace is gone. Explicit direction declarations now use `GeohashDirection`. Inferred cases like `.north` are unchanged.
- The supported range is 1–12 digits. Lengths 13–22 no longer fit the representation. A custom `GeohashLengthed` must specify a constant length in `1...12`.

## Tests and benchmarks

```sh
swift test
swift test -c release
swift run -c release --package-path Benchmarks Benchmark
```

CI runs on macOS and Ubuntu. See [the benchmark guide](Benchmarks/README.md) for measurements and reproduction steps.

## Android builds

Use a Swift toolchain and Android SDK with matching versions. These commands cross-compile the library with Swift 6.4.1 and NDK r30.

```sh
export ANDROID_NDK_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}/ndk/android-ndk-r30"
swift build -c release --swift-sdk swift-6.4.1-RELEASE_android --triple aarch64-unknown-linux-android29
swift build -c release --swift-sdk swift-6.4.1-RELEASE_android --triple x86_64-unknown-linux-android29
```

Running Android tests requires a device or emulator. Kotlin callers use the consuming library's JNI bridge.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).
