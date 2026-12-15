# Packed geohash benchmarks

## Results

On an Apple M2 Pro, 2.x encoded five-character geohashes **9.3× faster** than 1.4.3. `Set<Geohash5>.contains` took **16.1% less time**. A full neighborhood query ran **8.7× faster**.

Times are median nanoseconds per operation. Lower is faster. Operations use `Geohash5` unless another precision is shown.

| Operation | 1.4.3 | Before cleanup (`3616e68`) | 2.x |
| --- | ---: | ---: | ---: |
| Encode at length 5 | 167.525 | 17.775 | 18.015 |
| Encode at length 11 | 329.985 | 17.645 | 17.865 |
| Reduce length 11 to 5 | 43.710 | 0.630 | 0.640 |
| Move north | 101.275 | 0.690 | 0.720 |
| Compute eight neighbors | 867.250 | 6.045 | 6.025 |
| Look up a key in a prebuilt set | 22.965 | 19.135 | 19.275 |
| Encode, expand and test membership | 2,147.495 | 250.180 | 247.900 |
| Cover a region | 6,863.190 | 122.510 | 123.520 |
| Format an existing key | 2.000 | 10.825 | 11.080 |
| Encode and format | 170.160 | 29.810 | 29.835 |
| Parse text | 10.925 | 8.265 | 8.340 |

A neighborhood query encodes a coordinate, computes all eight neighbors, builds a set that includes the center and checks membership. The prebuilt set benchmark measures membership checks on a mix of hits and misses.

## What changed

- Each key occupies 8 bytes, down from 16 in 1.4.3. A 50,000-key array saves 400,000 bytes of element storage.
- Fixed precision lets the compiler specialize encoding, prefix extraction and neighbor lookups. Sub-nanosecond results describe throughput across a batch. Application latency depends on the caller, hardware and compiler.
- Hashing uses a `UInt32` for lengths 1–6, five to seven bytes for 7–11, and the full `UInt64` for 12. This preserves every significant bit and keeps shorter keys below one eight-byte block in Swift’s `Hasher` on this toolchain.
- Formatting an existing key takes longer because each `.string` access converts the integer to base32. Keep the resulting string if you need it repeatedly.

The [earlier measurements](https://github.com/flitsmeister/FlitsGeohash/blob/3616e6876183ac254d4c77eb551be750b063369c/Benchmarks/README.md) isolate the effects of removing the legacy API, inlining and changing the hashing implementation.

## Method

The standalone SwiftPM executable imports FlitsGeohash as a client. Each case warms up once, then times 11 batches with a monotonic clock. The timer includes writing the result array. Every batch is compared with the warm-up result outside the timed interval.

- Most batches use 50,000 deterministic inputs. The prebuilt set contains every other key.
- Each neighborhood batch uses 10,000 queries. Half target the center and the rest target the next coordinate in the fixture.
- Each region batch uses 2,000 centers with deltas of 0.18° latitude and 0.14° longitude.
- Parsing produces an array of optional keys on all revisions.

Each number is the median of 24 runs per revision on macOS 27.3 with Apple Swift 6.4.4. Each run reports the median of its 11 batches. Each of the six possible execution orders ran four times.

## Reproduce

Run these commands from the repository root to use the same benchmark source for all three builds.

```sh
swift run -c release --package-path Benchmarks Benchmark
for revision in 1.4.3 3616e68; do
    baseline=$(mktemp -d)
    git archive "$revision" Package.swift Sources Tests | tar -xf - -C "$baseline"
    mkdir "$baseline/Benchmarks"
    cp -R Benchmarks/Package.swift Benchmarks/Sources "$baseline/Benchmarks/"
    swift run -c release --package-path "$baseline/Benchmarks" Benchmark
done
```

Each invocation prints CSV with one median per case. For repeated runs, use each package’s `.build/release/Benchmark` executable and rotate the order.
