---
name: blood-architecture
description: Choose Blood package boundaries, service layers, public data types or a concurrency model when designing or restructuring a feature.
---

# Design a Blood boundary

Name the behavior and list which parts can fail, block or consume a resource. Sketch one caller and one test before extracting an interface.

- Keep domain rules in ordinary functions and data. A file or subdirectory can keep its package namespace. Introduce a new manifest when a capability, native library, optional dependency or public reuse boundary justifies one.
- Express mutually exclusive states with an enum. Give invalid input a typed failure. Reserve a trap for an invariant the caller can establish. Make ownership and failure visible in public signatures.
- Isolate effects behind small services. Put required services in `needs` and choose concrete providers at `main` or test roots. Check the same operation with a controlled provider. Use `mise run blood -- guide effects` for layer ordering and cleanup.
- For concurrent work, decide who owns each resource and how the work ends. See [task lifetime and backpressure](references/concurrency.md).
- Before changing an existing boundary, inspect `map --deps` and `show --callers` through `mise run blood --`. Compare old and new permissions and explain how existing users migrate.

Record a meaningful tradeoff, the affected packages and the smallest test that demonstrates the design. Keep written plans proportionate to the decision.
