# Geohash benchmarks

A five-character neighborhood query took **300 ns** using packed keys, **559 ns** using the new string API and **2,154 ns** using the old typed API. The query encodes a coordinate, computes all eight neighbors, builds a set including the center and checks membership.

The string API also benefited from the rewrite. To see the cost of choosing strings, compare the two columns on the right. To see the effect of upgrading from 1.4.3, compare columns with the same API.

| Operation at length 5 | 1.4.3 string | 1.4.3 typed | Pure Swift string | Pure Swift typed |
| --- | ---: | ---: | ---: | ---: |
| Encode | 168.05 | 168.80 | 35.28 | 24.31 |
| Move north | 90.45 | 102.40 | 23.61 | 0.70 |
| Eight neighbors | 779.71 | 866.99 | 154.41 | 10.05 |
| Lookup in a prebuilt set | 22.73 | 22.73 | 22.77 | 24.15 |
| Neighborhood query | 1,322.84 | 2,153.68 | 559.41 | 300.20 |
| Cover one region | 4,572.80 | 6,877.35 | 323.63 | 244.04 |

All times are **nanoseconds per operation** averaged over a batch. Lower is faster. Sub-nanosecond results reflect throughput when the compiler knows the length and direction for the whole loop. They do not predict the latency of a single call.

| Other operations | 1.4.3 | Pure Swift |
| --- | ---: | ---: |
| Encode a Geohash11 | 328.38 | 24.08 |
| Reduce Geohash11 to Geohash5 | 44.20 | 0.65 |
| Parse a Geohash5 from text | 10.80 | 8.43 |
| Read an existing Geohash5 as text | 2.04 | 10.35 |
| Encode a Geohash5 and read it as text | 168.75 | 34.73 |
| Encode an 11-character string | 326.88 | 38.20 |
| Encode a 22-character string | 657.42 | 102.52 |

Reading an existing hash as text now costs more because each read formats the digits. Reuse the resulting string if you need it repeatedly. A prebuilt set also showed no lookup speedup.

On this machine, `MemoryLayout<Geohash5>.stride` went from 16 to 8 bytes. An array of 50,000 typed keys therefore uses 400,000 fewer bytes for its elements, excluding spare capacity and array metadata.

## Validation and clipping

These measurements compare valid inputs before and after the fixes for malformed text and invalid or clipped regions.

| Operation | Before (f845425) | After |
| --- | ---: | ---: |
| Encode an 11-character string | 37.26 | 38.20 |
| Move north, 5 characters | 28.87 | 23.61 |
| Move north, 11 characters | 20.77 | 19.35 |
| Move north, 22 characters | 52.13 | 49.45 |
| Eight neighbors, 5 characters | 171.35 | 154.41 |
| Eight neighbors, 11 characters | 163.85 | 153.81 |
| Eight neighbors, 22 characters | 428.43 | 412.99 |
| Eight neighbors, Geohash5 | 9.91 | 10.05 |
| Region, 5 characters | 373.68 | 323.63 |
| Region, Geohash5 | 247.83 | 244.04 |
| Neighborhood query, Geohash5 | 299.26 | 300.20 |

The largest increase across the 23 measured operations was 0.94 ns for 11-character encoding. A separate check with 150,000 inputs per batch and nine alternating pairs of processes measured 37.63 ns before and 36.62 ns after. The slowdown did not repeat with the larger batch.

## Method

The standalone SwiftPM executable imports the library as a client. It runs in release mode with deterministic inputs. The harness unwraps valid string lookups on 2.x so all revisions write the same result types. Each case warms up once, then measures 11 batches with a monotonic clock. The timer includes writing the result array. Each batch is checked against the warm-up result outside the timed interval. The two APIs must also agree on set lookups, neighborhood queries and ordered regions.

- Encoding, parsing, formatting, adjacent cells, neighbors, prefixes and prebuilt set lookups use 50,000 inputs per batch.
- Neighborhood queries use 10,000 coordinates. Half the queries target the center and the rest target the next coordinate in the fixture.
- Region requests use 2,000 centers with deltas of 0.18° latitude and 0.14° longitude.

The tables report the median of 12 process medians per revision. The three revisions ran in rotating order on an Apple M2 Pro with macOS 27.3 and Apple Swift 6.4.4. Typed neighborhood query medians ranged from 2,060 to 2,187 ns on 1.4.3 and from 296 to 305 ns on the new implementation. Results depend on hardware, compiler and workload.

## Reproduce

From the repository root, copy the same benchmark into an archive of the baseline. This keeps both builds independent and leaves the checkout in place. To measure the effect of validation and clipping alone, replace `1.4.3` below with `f845425`.

```sh
baseline=$(mktemp -d)
git archive 1.4.3 Package.swift Sources Tests | tar -xf - -C "$baseline"
mkdir "$baseline/Benchmarks"
cp -R Benchmarks/Package.swift Benchmarks/Sources "$baseline/Benchmarks/"
swift run -c release --package-path "$baseline/Benchmarks" Benchmark
swift run -c release --package-path Benchmarks Benchmark
```

Each invocation prints CSV with one median per case. For repeated runs, use the compiled executables in each package's `.build/release` directory and alternate their order.
