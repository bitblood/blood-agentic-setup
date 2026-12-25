---
name: bb-testing
description: Drive a Blood change with test-first development (TDD), add regression coverage or select tests. Use for provider tests, seeded properties, tape fuzzing and replay.
---

# Test one behavior through a caller

Choose the smallest interface that can actually reveal the problem. A library test can prove blank input returns `.None`. Only a CLI test can prove the caller translates it into status 2 and a diagnostic on stderr. See [the runnable blank-argument example](references/cli.md).

For a new public interface, say which boundary you will test and what that misses. Ask only if the choice changes the contract.

## Run the test-first loop

1. Write one example in the matching sidecar. For `request.blood`, use `request_tests.blood` in the same directory and namespace. Name the outcome. Use a worked result, independent rule or known fixture as the expectation. Repeating the implementation to calculate the answer can reproduce the same bug. Verify through the same interface a caller uses. Read a saved record back through the package instead of inspecting its storage.
2. Run the focused case. Confirm it fails on the intended observation. An unknown symbol, missing provider or empty selection needs a different fix. When adding coverage to working code, confirm the assertion would catch a plausible mistake.
3. When implementing, make this behavior pass and rerun the same case. Simplify while it's green. Avoid coupling the test to helper calls or their order.
4. Only then write the next test, for an input that exercises a different decision. A batch of tests written up front checks imagined behavior.

```sh
mise run test -- -k FILTER --list
mise run test -- -k FILTER -x --all-errors
mise run test -- --failed
```

Replace `FILTER` with a distinctive name. `--list` only selects tests. A production file can also select callers. An empty selection exits 2. Check picked, executed, skipped and refused counts, including cached verdicts. Use `--failed` only after a failing run.

Keep unit tests out of production files and separate test trees. When a behavior crosses components, name the scenario, for example `checkout_integration_tests.blood`. Run `mise run lint:structure` to catch misplaced tests. A missing sidecar warning calls for a coverage check. Avoid adding empty files for declarations with no behavior.

## Control what varies

Use real package code and replace only the external effects needed for the case. Each `provide` block starts fresh. Try `std.sys.MemFs` for files, `std.sys.Clock.Test` for time or `std.sys.Stdio.BrokenPipe` for a failed write. Check that the provider models a possible host outcome. Blood test blocks allow `?`.

For generated inputs choose [seeds or a replayable tape](references/properties.md). Review fixture changes explicitly and run the complete gate after the focused work.
