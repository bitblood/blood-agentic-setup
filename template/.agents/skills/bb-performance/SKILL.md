---
name: bb-performance
description: Measure a Blood runtime or compiler slowdown, allocation increase or unnecessary copy and verify an optimization.
---

# Measure the cost that matters

Write down the user's symptom as a measurement. A slow `mise run test` might mean compiler work, one expensive case or time spent starting a process. Time the original command, then isolate the part that accounts for the change. Separate cold runs from warm runs. Keep input, build mode, compiler, host and concurrency fixed.

| Question | Command |
| --- | --- |
| Which tests are slow? | `mise run test -- --slowest 10` |
| Which compiler stage costs time? | `mise run blood -- --self-profile check` |
| Which application lines run hot? | `mise run blood -- profile ENTRY --lines` |
| Where does memory go? | `mise run blood -- profile ENTRY --alloc` or `--heap-live` |
| How does a benchmark change? | `mise run blood -- bench -k FILTER --save before`, then repeat with `--compare before` |

Use a real entry point or a matched public `bench_*` function. See `mise run blood -- guide perf` for benchmark signatures and platform requirements. Profiling runs the target, so use isolated data and avoid live side effects.

Make a prediction before editing. For example, switching a repeated `Vec.get` of large strings to `get_view` should lower copies on hits. Compare the same values and missing-index behavior. A view also constrains later mutation, so check the caller's lifetime.

Check algorithmic costs before reducing individual allocations. Look for repeated scans, front removal from vectors, successful `get` calls that clone, and transient output buffers. Try one change, such as a borrowed view or a reused buffer, then compare against the original output and timings. Keep allocation budgets on a private test wrapper because they affect inlining.

Interleave baseline and candidate runs where practical. Repeat the original workload and check the output. Report sample count, typical cost, spread and resource tradeoffs. If the differences fit within normal variation, report the result as inconclusive.
