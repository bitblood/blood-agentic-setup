---
name: blood-debug
description: Diagnose a Blood compiler diagnostic, runtime trap, intermittent test or wrong output and isolate a reproducible root cause.
---

# Isolate the failure

Record the selected compiler version, smallest input, failing command and expected behavior. Keep the original error and any seed or replay token. Distinguish an empty selection, compile refusal, typed failure and runtime trap.

- For compiler errors, run `mise run blood -- --json check` and start with the first concrete cause. A `callee_facts` error can cascade from a broken dependency. Inspect its actual definition before editing callers.
- For ownership failures, identify the lender, the last use of each view and the conflicting mutation or move. Narrow a scope or transfer ownership where it belongs. Check `guide ownership` before adding a clone.
- For provider errors, compare `needs`, the provider at the root, and the permissions on each dependency edge. Widening access to silence a diagnostic can conceal incorrect wiring.
- For a trap, check `mise run blood -- guide traps`, then reproduce the exact failing input. For a seeded VM case, pass the fully qualified test name as a positional argument to `mise run test -- 'PACKAGE.test title' --engine vm --seed N --trace`.
- For unexpected cached results, retry the same selection once with `BLOOD_NO_VERDICT_CACHE=1`. Keep the original store intact. Use `--show-output` only when captured data is safe to display.

Test one explanation at a time. Turn the smallest confirmed failure into a regression case, verify it before and after the repair, and remove temporary diagnostics.
