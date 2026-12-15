# Packed geohash benchmarks

The benchmark uses the fixed-length Swift API common to all four builds. It measures operations on typed keys separately from parsing and formatting text.

## Results

A neighborhood query encodes a coordinate, computes all eight neighbors, builds a set that includes the center and checks membership. The median time was **296.64 ns** per query, a **7.26×** throughput improvement over 1.4.3.

Times are nanoseconds per operation, averaged over a batch. Lower is faster. Operations use `Geohash5` unless another precision is shown.

| Operation | 1.4.3 | Previous PR | Typed only | After inlining | Time change vs previous PR |
| --- | ---: | ---: | ---: | ---: | ---: |
| Encode at length 5 | 169.51 | 24.45 | 24.03 | 17.78 | -27.3% |
| Encode at length 11 | 329.24 | 24.29 | 23.91 | 17.76 | -26.9% |
| Reduce length 11 to 5 | 44.20 | 0.65 | 0.64 | 0.64 | -1.5% |
| Move north | 102.67 | 0.71 | 0.71 | 0.70 | -0.7% |
| Compute eight neighbors | 871.63 | 10.11 | 6.39 | 6.37 | -37.0% |
| Look up a key in a prebuilt set | 23.18 | 24.40 | 24.43 | 24.37 | -0.1% |
| Encode, expand and test membership | 2,153.72 | 301.03 | 301.19 | 296.64 | -1.5% |
| Cover a region | 6,866.01 | 246.00 | 245.50 | 123.23 | -49.9% |
| Format an existing key | 2.05 | 13.07 | 12.11 | 10.93 | -16.4% |
| Encode and format | 168.20 | 36.48 | 36.73 | 30.26 | -17.1% |
| Parse text | 10.80 | 11.18 | 11.21 | 9.88 | -11.6% |

The previous PR build (`4c6acf9`) already used packed keys. The next column shows the typed-only implementation before the inlining pass (`2c6e1ce`). The final build lets the Swift compiler specialize encoding, region coverage and serialization calls for the selected precision. The last column compares that build with `4c6acf9`.

Formatting now converts the integer to base32 on each read. Retain the resulting text if you need it repeatedly. Lookup in a prebuilt set was also about 1.2 ns slower than on 1.4.3. The stride of `Geohash5` fell from 16 to 8 bytes on this machine. That saves 400,000 bytes for the elements of a 50,000-key array, excluding spare capacity and array metadata.

## Inlining

Compared with the first typed-only build, the inlining pass reduced encoding time by 26% at length 5 and region coverage time by 50%. The benchmark executable's machine code section grew from 38,620 to 41,484 bytes on arm64. Application size depends on how many operations and lengths the client uses.

The small public entry points use `@inlinable` so clients can specialize them. The lookup tables, bit spreading and traversal limit calculation stay in the library. Forcing the internal bits initializer to inline avoids per-cell generic dispatch when the length is still generic.

## Method

The standalone SwiftPM executable imports FlitsGeohash as a client. Each case warms up once, then times 11 batches with a monotonic clock. The timer includes writing the result array. Every batch is compared with the warm-up result outside the timed interval.

- Most batches use 50,000 deterministic inputs.
- Each neighborhood batch uses 10,000 queries. Half target the center and the rest target the next coordinate in the fixture.
- Each region batch uses 2,000 centers with deltas of 0.18° latitude and 0.14° longitude.
- Parsing returns an optional result in the benchmark on all revisions so the output array type stays the same.

The table reports the median of 24 process medians per build. All 24 possible execution orders ran once. The runs used an Apple M2 Pro, macOS 27.3 and Apple Swift 6.4.4. Neighborhood query medians ranged from 2,104 to 2,204 ns on 1.4.3 and from 290 to 353 ns on the final implementation.

The compiler can specialize a whole loop for a fixed length and direction. Sub-nanosecond results describe batch throughput. Individual call latency and application performance depend on the caller, hardware and compiler.

## Reproduce

Run the following from the repository root. The three archives use the same benchmark sources as the working copy.

```sh
swift run -c release --package-path Benchmarks Benchmark
for revision in 1.4.3 4c6acf9 2c6e1ce; do
    baseline=$(mktemp -d)
    git archive "$revision" Package.swift Sources Tests | tar -xf - -C "$baseline"
    mkdir "$baseline/Benchmarks"
    cp -R Benchmarks/Package.swift Benchmarks/Sources "$baseline/Benchmarks/"
    swift run -c release --package-path "$baseline/Benchmarks" Benchmark
done
```

Each invocation prints CSV with one median per case. For repeated runs, use each package's `.build/release/Benchmark` executable and rotate the order.
