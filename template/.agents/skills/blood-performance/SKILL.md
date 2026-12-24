---
name: blood-performance
description: Measure a Blood runtime or compiler slowdown, allocation increase or unnecessary copy and verify an optimization.
---

# Measure the cost that matters

Choose a representative workload, observable result and metric. Keep inputs, build mode, compiler, host and concurrency fixed. Warm both versions and interleave runs where practical.

| Question | Command |
| --- | --- |
| Which tests are slow? | `mise run test -- --slowest 10` |
| Which compiler stage costs time? | `mise run blood -- --self-profile check` |
| Which application lines run hot? | `mise run blood -- profile ENTRY --lines` |
| Where does memory go? | `mise run blood -- profile ENTRY --alloc` or `--heap-live` |
| How does a benchmark change? | `mise run blood -- bench -k FILTER --save before`, then repeat with `--compare before` |

Use explicit entry names and benchmarks the project defines. See `mise run blood -- guide perf` for benchmark signatures and platform requirements. Profiling runs the target, so use isolated data and avoid live side effects.

Check algorithmic costs before reducing individual allocations. Look for repeated scans, front removal from vectors, successful `get` calls that clone, and transient output buffers. Try one change, such as a borrowed view or a reused buffer, then compare against the original output and timings. Keep allocation budgets on a private test wrapper because they affect inlining.

Report the baseline, range of observations, resource tradeoffs and whether the effect exceeds run-to-run variation.
