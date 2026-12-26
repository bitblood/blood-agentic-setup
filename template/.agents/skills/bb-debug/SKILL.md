---
name: bb-debug
description: Find the cause of a compiler error, crash, wrong result, flaky test or slowdown. Use when the cause is not yet known.
---

# Find the cause before fixing

1. **Reproduce it.** Get one command that fails with the reported symptom. If you cannot, say what you tried and what is missing. An obvious compiler error needs no more than this.
2. **Make it smaller.** Remove one input or step at a time while it still fails. Keep a similar case that passes.
3. **List about three possible causes,** likeliest first, each with a result that would rule it out. Share the list and carry on.
4. **Test one cause at a time.** Change one thing per check.
5. **Fix it test first.** Run the regression test against the original implementation and confirm it fails with the reported symptom. Apply the fix and rerun the same test and original command. If the fix already exists, use an isolated copy of the earlier code. Preserve local edits. See [bb-testing](../bb-testing/SKILL.md). If no test can reach the real failure, say so.

Mark temporary output with a unique tag such as `[debug-a4f2]` and remove every match afterwards. Asked only for a diagnosis? Report the cause and evidence and leave the code alone.

| Symptom | Try |
| --- | --- |
| Confusing compiler error | Fix the first diagnostic. `blood --json check` gives details |
| Trap | `blood guide traps` |
| Flaky test | Repeat it with `BLOOD_NO_VERDICT_CACHE=1 mise run test -k NAME`. Keep the seed and count failures |
| Slow program | Measure first: `blood profile ENTRY --lines`. Reproduce with [bb-performance](../bb-performance/SKILL.md) and separate CPU, queue and I/O time |
| It worked before | `git bisect` from a clean tree, with the user's agreement. Exit 125 for commits that do not build |
