---
name: blood-implement
description: Implement an agreed Blood feature or bug fix in small behavior-driven steps, including user-facing CLI or library changes.
---

# Implement a change

1. Confirm what the caller should observe. Read the affected manifest, existing tests and the function signature with `mise run blood -- show --sig SYMBOL`. For unfamiliar syntax consult the [language skill](../blood/SKILL.md).
2. Add one example at the affected boundary. For a regression, run `mise run test -- -k FILTER -x` first and verify it fails for the reported reason. A compiler error or an empty filter needs separate attention.
3. Make that case pass with the smallest coherent implementation. Keep the pure calculation separate from host I/O. For a CLI, `std.os.args()` starts at the first user argument. Test absence before indexing. A `u8` result from `main` controls exit status.
4. Add coverage for meaningful edge cases. Keep test helpers out of production sources. If the public shape changed, inspect consumers and refresh their examples.
5. For a user-facing change, add a short [changeset](../../../.changesets/README.md) with its type, breaking flag and impact. Keep version selection on the release PR. Run `mise run release:preview` to check the notes.
6. Review the diff, run `mise run gate` and exercise a changed entry point with real arguments. Include any unresolved question or untested platform in the handoff.
