---
name: bb-performance
description: Measure or improve Blood latency, throughput, memory use and allocations. Use for benchmarks, performance regressions and comparisons between libraries.
---

# Measure one workload at a time

## Establish a baseline

1. Start with a caller and a question. For example, how much memory do 64 uploads use when only four can run? Choose the primary metric and the behavior and resource limits to preserve.
2. Check `mise tasks` for an existing benchmark. Keep one-off probes and raw results outside the repository. For a repeatable suite follow [bb-architecture](../bb-architecture/SKILL.md).
3. Record the command, revision and local changes, Blood version, hardware, thread count, input sizes and concurrency. Use release builds. Separate cold starts from warmed runs. Keep setup outside the timer unless it is part of the question.
4. Verify the output and count completed operations, retries and failures. Compare the same work with equivalent durability, validation, caching and retry settings, including when comparing other libraries. State any differences.

## Find the cost

- For latency, separate queue time, CPU work and waiting for I/O. Count requests, bytes and local passes over the data. Use a profiler to locate work, then time without profiling.
- For memory, measure peak process memory and allocations separately. Measure an idle process holding the same inputs. Try both shared and distinct buffers. Include queued work and retries.
- For network tests, isolate the client from the server when measuring client resources. Keep server behavior fixed. A loopback result describes that setup only.

For large datasets, vary item count and item size independently. Under a safe memory budget, increase concurrency past the worker limit. Track peak memory, queue depth and completed work as load rises, then check whether resources are released as the queue drains.

Change one thing at a time. Try removing redundant work before increasing concurrency. Check small inputs, large inputs and saturation. Verify that errors and cancellation still release resources.

## Decide whether to keep it

Repeat both versions under the same conditions, alternating their order. Report sample counts, median latency, throughput and relevant resource costs. Give p95 or p99 only with enough samples to describe the tail. If the change is within run-to-run variation, say so.

Report before and after values, tradeoffs and untested cases. If the harness changed, rerun both versions with the same harness. Prefer deterministic regression tests for request counts, bytes copied or maximum concurrent work. Keep noisy timing thresholds out of unit tests.
