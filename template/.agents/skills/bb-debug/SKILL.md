---
name: bb-debug
description: Reproduce and isolate a Blood diagnostic, runtime trap, wrong result or flaky test. Use when the cause is uncertain or a reported regression needs verification.
---

# Find the smallest case that still fails

Record the pinned compiler version, command, input and expected versus actual result. Save any seed or replay token. Redact sensitive values. Build a repeatable check for the exact symptom. A command that exits nonzero for an unrelated error can hide a regression.

For example, the starter CLI rejects both a blank name and extra arguments with status 2. A check for status alone misses a mix-up between the two errors. [Exercise the blank argument](../bb-testing/references/cli.md) and inspect both streams.

When the cause is unclear, have one command that you have run and seen fail with the reported symptom before explaining it. Then list about three possible causes, most likely first, each with a result that would rule it out. Share the list and carry on without waiting for a reply. An obvious compiler error needs neither step.

## Narrow the failure

- Remove one input, dependency or setup step at a time. Keep a passing case nearby. For intermittent failures, count failures over a bounded number of trials with the same configuration. Use `BLOOD_NO_VERDICT_CACHE=1 mise run test -- -k FILTER` to force fresh verdicts. Leave the store intact. If a failure is too rare to study, raise its rate first with a [seed sweep or fuzz run](../bb-testing/references/properties.md).
- If an older revision worked, [bisect the history](references/bisect.md) or run the same input through both versions and compare the output.
- When several causes fit, choose an observation that separates them. If `greeting(" ")` already returns `.None` but the binary greets the world, inspect argument handling before changing the library. Change one variable per check.
- If reproduction fails, state what you ran, the missing condition and the smallest additional evidence needed. Label unconfirmed explanations.

## Choose a probe

| Symptom | Next check |
| --- | --- |
| Empty or refused test | List the selection. Check the namespace and first diagnostic. |
| Compile error | Run `mise run blood -- --json check`. A `callee_facts` message can follow a fault in a dependency. Inspect that definition first. |
| Ownership conflict | Trace the lender, last use of each view and conflicting move or mutation. Check `guide ownership` before adding a clone. |
| Missing provider | Compare `needs`, the provider at the root and grants on each dependency edge. |
| Trap or generated case | Check `mise run blood -- guide traps`. Preserve the exact input and use [VM tracing or replay](../bb-testing/references/properties.md). |
| Slowdown | Establish a [repeatable baseline](../bb-performance/SKILL.md) before instrumentation. |

When fixing, turn the smallest faithful reproduction into a regression test. Confirm the failure, apply the repair, rerun both the test and the original scenario. If no test can reach the real failure, report that gap instead of adding one that passes either way. Start temporary output with a unique tag such as `[debug-a4f2]`, then search for the tag and remove every match. State the confirmed cause in the handoff or PR. For a diagnosis alone, report the cause and evidence without changing production behavior.

For a bug report, follow `.github/ISSUE_TEMPLATE/bug_report.md` when present. Include the project revision, Blood version, platform, minimal input and expected and actual output. Keep sensitive details out of public issues.
