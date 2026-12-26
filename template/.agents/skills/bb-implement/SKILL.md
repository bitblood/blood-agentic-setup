---
name: bb-implement
description: Build a feature or fix a known bug in Blood, test first. Use for any change to behavior.
---

# Build one behavior at a time

If `plans/<feature>.md` exists, take the first unchecked task that is not blocked.

1. **Write one failing test** at the smallest level that exposes the behavior. Default to the matching `*_tests.blood` file. For installation or packaging failures, use an independent consumer. Test through the interface a caller uses. Take the expected value from the spec or a worked example, not from the code under test.
2. **Confirm the expected failure.** Run `mise run test -k NAME -x` for unit tests or the relevant external suite for consumer tests. Check that the intended case ran and the failure matches the reported problem.
3. **Make it pass** with the smallest change. Then simplify and run it again.
4. Only then write the next test.

Use [bb-testing](../bb-testing/SKILL.md) to choose the smallest useful test. For operations that can partially complete, inject a failure mid-operation. Check what changed, how often the operation ran and what was cleaned up.

## Test effects without the real world

Replace only outside effects: `std.sys.Env.Test` for arguments, `std.sys.Stdio.Capture` for output, `std.sys.MemFs` for files, `std.sys.Clock.Test` for time. For a CLI check stdout, stderr and the exit status. A status alone cannot tell two errors apart. For generated inputs read `blood guide testing`.

## For large inputs or concurrent work

- Trace who owns each buffer. Borrow for temporary access and move owned data when the caller can give it up. Check that retries still have the data they need.
- Bound active work and queued bytes. Reserve capacity before allocating large temporary buffers. Test saturation, cancellation and first failure. Join child tasks and release permits on every exit.
- Use [bb-performance](../bb-performance/SKILL.md) to verify a claimed improvement.

## Find your way

- `blood map --sig 'my_app.*'` lists symbols. `blood show --callers my_app.greeting` finds who uses one.
- `blood guide std` has the standard library of the installed version. Check there instead of guessing.

## Finish

1. Update affected callers, examples and the README.
2. Run `mise run gate`. Check `mise tasks` and run affected offline or isolated integration suites outside the gate. Require explicit authorization for live writes. For a CLI, also build it and try one good and one bad input.
3. Review the full diff with [bb-review](../bb-review/SKILL.md) and fix what you find.
4. Check off the task. Report what you ran, what happened and what you could not verify.
