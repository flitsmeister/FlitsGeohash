# Packed geohash benchmarks

Run the standalone SwiftPM client from the repository root in release mode.

```sh
swift run -c release --package-path Benchmarks Benchmark
```

The benchmark uses fixed-length values for encoding, adjacent cells, neighbors, prefixes, set membership and region coverage. It measures conversion to and from base32 text separately. Each case warms up once, then reports the median of 11 timed batches in nanoseconds per operation. The result arrays are checked outside the timed interval.
