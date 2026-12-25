# Task lifetime and backpressure

Read `mise run blood -- guide concurrency` and the compiler's example at `$(mise run agent:skill)/examples/concurrency.blood`. Draw the lifetime of the parent scope, each task and every handle shared between them.

- Use a bounded scope or `std.tasks.for_n_bounded` for a runtime limit. Join or cancel each linear task handle. Pick `all` for required siblings, `race` for the first outcome or `race_ok` for the first success. Include the all-failed path.
- Bound both queued items and bytes per item. A channel capacity of zero is unbounded. Arrange for blocked producers and consumers to wake before joining. Account for queued values that still need to be consumed.
- Keep critical sections short. Move blocking I/O and callbacks outside locks. Verify cancellation reaches each wait. Some waits, including `Semaphore.acquire`, may need a timeout.
- Test deterministic ordering with `std.tasks.Tasks.Deterministic` under `--engine vm`. For real scheduling exercise a bounded native run with `std.tasks.PoolTasks`. The deterministic provider runs inline on native builds.

Verify completion on success, first error, cancellation and closed channels. Check that each path releases its resources exactly once.
