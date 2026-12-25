---
name: bb-implement
description: Build a requested Blood feature or fix a confirmed regression in a CLI, library or workspace. Use for implementing an agreed spec or ticket through working, tested changes.
---

# Deliver one observable behavior at a time

Read the acceptance examples and nearby tests. Inspect the owning manifest and `mise run blood -- show --sig --docs SYMBOL`. For several tickets, start with the first unblocked behavior and recheck dependencies after it works. Keep unrelated work out of the diff.

If `plans/<feature>.md` exists, take the first unchecked task with no open blocker. Check it off only after its gate passes, and note any decision that changes a later task. When every task is done, move lasting decisions into the PR, changeset or docs and ask before deleting the file.

Follow the [project layout](../../../AGENTS.md#organize-blood-files). Start beside `package.blood`. When creating, moving or renaming `request.blood`, keep `request_tests.blood` beside it in the same namespace. Run `mise run lint:structure` early, especially as a function approaches 150 lines or a file approaches 1,500. Extract a cohesive responsibility with its tests.

1. Choose the smallest example a caller could verify. For a bug with an uncertain cause, [isolate the failure](../bb-debug/SKILL.md) first.
2. Follow the [test-first loop](../bb-testing/SKILL.md) for that example. Run the same focused test before and after the smallest coherent change. Once green, simplify and rerun it before taking the next behavior.
3. Check how the change reaches the user. For a CLI, `std.os.args()[0]` is the first user argument. Handle absence before indexing. Keep defaults, stream selection and the `u8` exit status at the process boundary. For a library, check a real consumer can use the public signature and handle absence or failure.
4. If the contract changed, update affected callers and examples. Add a [changeset](../../../.changesets/README.md) for user-facing work and check `mise run release:preview`.
5. Check the whole diff against the request. After moving code or removing callers, [audit the change with Bandage](../bb-bandage/SKILL.md). Run `mise run gate`. For a changed CLI, exercise the built executable with valid and invalid arguments. Report the observed results, any unverified paths and remaining migration work.

Keep branch management, commits and issue updates within the user's instructions.
