---
name: bb-review
description: Review local changes, a branch or a pull request for correctness and regressions. Use before handing back any change.
---

# Review a change

Read the request, then the whole diff: `git diff HEAD` plus untracked files for local work, `git diff BASE...HEAD` for a branch. If someone else can review, let an agent that did not write the code do it.

1. **Does it do what was asked?** Follow one success and one failure through a real caller. Look for missing behavior and unrequested changes.
2. **Is it correct?** Check unchecked indexes, narrowing conversions, silent `??` fallbacks, missed cleanup and untrusted input without limits.
3. **Do the tests prove it?** Each new behavior needs a test that would fail without it. Look for removed or weakened tests. Use [bb-testing](../bb-testing/SKILL.md) to check coverage of failure paths.
4. **Does it follow `AGENTS.md`?** Check function and file length, tests beside the code, and changes to lint rules, workflows or tool versions nobody asked for.
5. **Does it need more access?** Identify dependencies and permissions the change makes unnecessary. Question every new dependency and permission in `package.blood`, and read the `package.lock` diff. If either changed, follow [bb-security](../bb-security/SKILL.md).
6. **Can callers rely on the same behavior?** Compare equivalent paths for defaults, errors, ordering and cancellation. Check that a new abstraction removes a real burden from callers.
7. **What happens under load?** Trace copies, queued bytes and task lifetimes through retries and early exits. Check performance claims against [bb-performance](../bb-performance/SKILL.md).

For a public API, try the smallest external call, including error handling. Flag avoidable setup, copies or ordering requirements. Check whether each new public symbol needs to be public. External callers may depend on existing exports even when a local search finds no uses.

Check workspace membership against [bb-architecture](../bb-architecture/SKILL.md). Identify any affected examples or external suites the gate misses and verify them offline or in isolation. Require explicit authorization for live writes.

Run `mise run gate` and `bandage audit --base BASE`. Confirm a finding with `blood show --callers SYMBOL` and check impact with `bandage trace --cut SYMBOL` before removing code.

Report problems by impact, each with file, line, the input that triggers it and the result. If you find none, say what you could not check. When asked only for a review, change nothing.
