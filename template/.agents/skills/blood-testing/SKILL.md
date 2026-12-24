---
name: blood-testing
description: Write or select Blood tests, inject deterministic host services and exercise seeded properties, tape fuzzing or replay cases.
---

# Test observable behavior

Put tests in a sibling `*_tests.blood` file. Use a public entry point and expected values independent of the implementation. Blood test blocks allow `?`. Compare actual and expected values directly so failures expose the difference.

```sh
mise run test -- -k FILTER --list
mise run test -- -k FILTER -x --all-errors
mise run test -- --failed
```

Replace `FILTER` with a distinctive name. The last command requires a preceding failing run. `--list` only selects tests, and an empty selection exits 2. Passing a production file can also select related callers. Check the picked, executed, skipped and refused counts, including cached verdicts.

Use a fresh `provide` block per case. Try `std.sys.MemFs` for files, `std.sys.Clock.Test` for time, `std.sys.Env.Test` for variables or `std.sys.Stdio.Capture` for streams. Include a realistic error such as a broken output pipe. See the toolchain's `examples/memfs.blood` via `mise run agent:skill`.

For generated inputs, choose [seeds or a replayable tape](references/properties.md). Use a real binary test as well when process startup or exit status matters. Keep fixture updates explicit and inspect their diff.
