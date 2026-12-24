# Seeds, tapes and replay

Choose a property with a simple independent expectation. For a test with only `(seed: u64)`, use `--seed N` to reproduce a case and `--seeds START:COUNT` to sweep a range. A tape adds generated values and VM shrinking. A seed-only test is skipped by `--fuzz`.

The following examples use ASCII input so every selected byte offset is a valid boundary. In a real package replace the example namespace with its own.

```blood
namespace sample

test "suffix length" (seed: u64) {
    let source = "alpha"
    let offset = seed % (source.len() + 1)
    let suffix = source[offset..source.len()]
    assert suffix.len() + offset == source.len()
}

test "suffix tape" (seed: u64, mut t: std.Tape) {
    let source = "alpha"
    let offset = t.draw<u64>() % (source.len() + 1)
    let suffix = source[offset..source.len()]
    assert suffix.len() + offset == source.len()
}
```

```sh
mise run test -- -k 'suffix length' --seeds 20:4
mise run test -- 'sample.suffix length' --seed 20 --trace --engine vm
mise run test -- -k 'suffix tape' --fuzz 4
```

Use the positional test's full namespace for a trace. If a VM failure emits a replay token, preserve it and retry with `mise run test -- 'sample.suffix tape' --replay TOKEN`. Convert the minimized case into a regression test that remains useful after the compiler changes.

For stateful models and differential comparisons, consult `mise run blood -- guide testing` before adding `verify` to `test_deps`. Assert the result of a non-asserting driver explicitly. Report the explored bounds or number of samples and distinguish them from an exhaustive proof.
