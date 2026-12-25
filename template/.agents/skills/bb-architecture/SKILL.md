---
name: bb-architecture
description: Design or compare Blood APIs, package boundaries, service providers and task lifetimes. Use for architecture surveys, refactors or a design that is hard to test.
---

# Design from the calling code

Find one real caller and the test that should catch a broken contract. Inspect `mise run blood -- map --deps PATH` and `mise run blood -- show --callers SYMBOL`. Check project terminology and earlier design decisions. For a broad survey, start where a recent change forced several callers to repeat the same work.

## Decide what belongs together

For a structural survey, run `mise run bandage -- architecture` to identify cycles and boundary violations. For repeated logic, use `mise run bandage -- duplication`. [Verify the findings](../bb-bandage/SKILL.md) against actual callers and maintenance history before recommending a split.

Imagine removing a proposed helper. What must every caller now remember? Repeated validation, cleanup or ordering rules are good reasons to concentrate behavior. A wrapper that only renames another call may add work for readers.

In the starter, `greeting(name: str) -> Option<str>` owns trimming and blank detection. The CLI chooses a default for a missing argument and translates `.None` into a diagnostic and exit code. Putting that default in the library would take the choice away from a caller that wants to skip blank names.

- Model exclusive states with an enum. Use absence for an ordinary missing value and a typed failure when callers need the reason. Reserve traps for violated invariants. Show which inputs are borrowed, mutated or consumed and what keeps a returned view alive.
- Keep pure rules callable without providers. Declare effects in `needs`, select providers at an entry point or test root, and check cleanup on failure. Use `mise run blood -- guide effects` for layer ordering. For tasks, follow [lifetime and backpressure](references/concurrency.md).
- Start beside `package.blood`. In workspaces put reusable libraries in `pkg/image_tools/` and programs in `apps/image-cli/`. Internal folders share the parent namespace. Split a package when separate grants, native dependencies, optional installation or independent public reuse justify another manifest.
- Look for three or more files with the same prefix. Consider grouping `image_decoder.blood`, `image_encoder.blood` and `image_format.blood` under `image/` with shorter names and matching sidecars. Keep the public facade in `image.blood` beside the directory. Avoid catch-all folders and numbered fragments.
- Aim for about 15 non-test files per directory and review the grouping above 25. Run `mise run lint:structure` for the [enforced limits](../../../AGENTS.md#organize-blood-files). Test files have their own line budget.

## Check the choice

For a consequential decision, sketch two plausible calls with the same success and failure inputs. Compare caller obligations, permissions, compatibility and how each could be tested. If an ownership or provider rule is uncertain, try the smallest example with the pinned compiler in a disposable package.

Recommend a design with the tradeoff, affected callers and a test at the proposed interface. For a survey, rank candidates by demonstrated maintenance cost and show the first useful change. Respect the requested scope before editing.
