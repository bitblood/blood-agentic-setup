---
name: bb-testing
description: Choose and write Blood unit, property, contract, integration and consumer tests. Use for testkits, concurrency, failure injection, isolation and flaky tests.
---

# Test the promise a caller relies on

Name the input, the observable result and what must remain unchanged on failure. Choose the smallest test that can catch the bug. Add a wider test only when it covers a different risk.

| Risk | Where to test |
| --- | --- |
| A rule or boundary is wrong | A unit test beside the source in `*_tests.blood` |
| Implementations disagree | The same contract cases against each implementation, with explicit expectations for documented differences |
| Components fail together | An integration test through their real interfaces with controlled outside effects |
| A package works only inside its workspace | A separate consumer with its own manifest, using only public names and declared dependencies |
| An external service behaves differently | A local emulator for the supported behavior. Record gaps and verify against a live service only within the authorized scope |

## Choose inputs and expected results

- Start with a worked example and a failure. For a limit, try just below, at and just above it. Check the exact error and any partial result.
- For many combinations, state a property that holds across inputs. For example, sorting preserves the count of each value and puts adjacent values in order. Include duplicates and empty inputs. See `blood guide testing`.
- Record the seed and failing input. Reduce a failure to a small fixed regression case. Keep expected values independent of the implementation.
- Share setup and contract cases in a testkit only when several packages need them. Keep assertions visible and test helpers in `test_deps`. See [bb-architecture](../bb-architecture/SKILL.md).

## Control timing and failure

Use a test clock for deadlines and a signal or barrier to force the order of events. A timeout bounds a stuck test. A sleep cannot prove another task reached a particular step.

For example, hold the only worker slot, wait until a second request queues, cancel it, then release the first. Verify the cancelled request never started and a third request completes. Also test cancellation during work when the cleanup path differs.

Inject failures where the outcome changes. Try a refusal before work starts, an error after partial progress and a lost reply after completion. Check visible state, attempt count, error and cleanup. An uncertain outcome must not trigger an unsafe repeat.

## Keep runs independent

Use fresh temporary directories, ephemeral loopback ports and unique resource names. Arrange cleanup before starting work. Join tasks, stop child processes and remove only resources created by this run, including on failure. Keep live writes opt-in and use synthetic credentials for local tests.

Run the focused test, then the relevant suite. For intermittent failures repeat with `BLOOD_NO_VERDICT_CACHE=1 mise run test -k NAME`. Record attempts and failures. Check for shared state and order dependence. A passing retry alone does not resolve a failure.
