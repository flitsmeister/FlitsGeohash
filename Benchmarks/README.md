# Geohash benchmarks

For a five-character neighborhood query, keeping the values packed took **301 ns** per query, compared with **548 ns** using the new string API and **2,089 ns** using the old typed API. The query encodes a coordinate, computes all eight neighbors, builds a set including the center and checks membership.

The string API also benefited from the rewrite. To see the cost of choosing strings, compare the two columns on the right. To see the effect of upgrading from 1.4.3, compare columns with the same API.

| Operation at length 5 | 1.4.3 string | 1.4.3 typed | Pure Swift string | Pure Swift typed |
| --- | ---: | ---: | ---: | ---: |
| Encode | 167.97 | 167.77 | 36.19 | 23.79 |
| Move north | 87.91 | 101.36 | 28.33 | 0.69 |
| Eight neighbors | 767.27 | 848.70 | 166.58 | 9.72 |
| Lookup in a prebuilt set | 22.58 | 22.37 | 22.42 | 23.34 |
| Neighborhood query | 1,288.10 | 2,088.51 | 548.37 | 300.71 |
| Cover one region | 4,449.00 | 6,747.44 | 362.92 | 245.21 |

All times are **nanoseconds per operation** averaged over a batch. Lower is faster. Very small numbers such as 0.69 ns reflect throughput when the compiler knows the length and direction for the whole loop. They do not predict the latency of a single call.

| Other operations | 1.4.3 | Pure Swift |
| --- | ---: | ---: |
| Encode a Geohash11 | 326.41 | 23.97 |
| Reduce Geohash11 to Geohash5 | 43.31 | 0.66 |
| Parse a Geohash5 from text | 10.74 | 8.37 |
| Read an existing Geohash5 as text | 2.00 | 11.59 |
| Encode a Geohash5 and read it as text | 170.98 | 35.47 |
| Encode an 11-character string | 329.97 | 36.61 |
| Encode a 22-character string | 647.83 | 101.15 |

Reading an existing hash as text now costs more because each read formats the digits. Reuse the resulting string if you need it repeatedly. A prebuilt set also showed no lookup speedup. The median for typed keys went up by about 1 ns.

On this machine, `MemoryLayout<Geohash5>.stride` went from 16 to 8 bytes. An array of 50,000 typed keys therefore uses 400,000 fewer bytes for its elements, excluding spare capacity and array metadata.

## Method

The standalone SwiftPM executable imports the library as a client. It runs in release mode with deterministic inputs and uses only APIs shared by both revisions. Each case warms up once, then measures 11 batches with a monotonic clock. The timer includes writing the result array. Each batch is checked against the warm-up result outside the timed interval. The two APIs must also agree on set lookups, neighborhood queries and ordered regions.

- Encoding, parsing, formatting, adjacent cells, neighbors, prefixes and prebuilt set lookups use 50,000 inputs per batch.
- Neighborhood queries use 10,000 coordinates. Half the queries target the center and the rest target the next coordinate in the fixture.
- Region requests use 2,000 centers with deltas of 0.18° latitude and 0.14° longitude.

The tables report the median of seven process medians, alternating which revision ran first in each pair. The runs used an Apple M2 Pro, macOS 27.3 and Apple Swift 6.4.4. Typed neighborhood query medians ranged from 2,070 to 2,152 ns on 1.4.3 and 293 to 312 ns on the new implementation. Results depend on hardware, compiler and workload.

## Reproduce

From the repository root, copy the same benchmark into an archive of the baseline. This keeps both builds independent and leaves the checkout in place.

```sh
baseline=$(mktemp -d)
git archive 1.4.3 Package.swift Sources Tests | tar -xf - -C "$baseline"
mkdir "$baseline/Benchmarks"
cp -R Benchmarks/Package.swift Benchmarks/Sources "$baseline/Benchmarks/"
swift run -c release --package-path "$baseline/Benchmarks" Benchmark
swift run -c release --package-path Benchmarks Benchmark
```

Each invocation prints CSV with one median per case. For repeated runs, use the compiled executables in each package's `.build/release` directory and alternate their order.
