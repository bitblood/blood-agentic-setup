---
name: bb-architecture
description: Design or compare Blood APIs, package boundaries, effects and task lifetimes. Use for a new public interface, a refactor across files, or code that is hard to test.
---

# Design from the caller

Start with one real caller and the test that would catch a broken promise. Look around with `blood map --deps`, `blood show --callers SYMBOL` and `bandage architecture`.

## Decide what belongs together

Start with a function in the existing package. Add a wrapper or interface when a real caller benefits from it. Wait for a concrete boundary before splitting a package.

Imagine the helper is gone. If every caller must now remember a check, a cleanup or an order of calls, keep it. If it only renames another call, remove it.

- **Decisions:** the library states facts, the caller decides. `greeting(name)` returns `.None` for a blank name. The CLI turns that into a message and an exit status.
- **States:** use an enum when only one can be true. Return `Option` when a value may be missing, and a typed failure when the caller needs the reason. Trap only on a bug.
- **Ownership:** make clear what is borrowed, changed or consumed, and what keeps a returned view alive.
- **Effects:** keep rules free of effects. Declare the rest in `needs` and choose providers in `main` or the test. See `blood guide effects`.
- **Tasks:** limit how many run and how much waits in a queue. Every task is joined or cancelled, also after the first error. See `blood guide concurrency`.
- **Files:** when three files share a prefix, consider a folder: `image_decoder.blood` becomes `image/decoder.blood`. No `utils` folders.
- **Packages:** split one only for different permissions, C code, an optional dependency or reuse by others.

## Lay out a workspace

Create only what the project needs. Keep existing standalone packages working.

- Put libraries and CLIs in `pkg/<name>/`. Keep unit tests beside their source in `*_tests.blood`. When several packages share test helpers, use `pkg/<name>-testkit/` through `test_deps`.
- Use `mise.toml` for simple project commands. When the project needs a development CLI, put it in `pkg/bdev/`. Prefer Blood for logic and benchmarks. Keep shell wrappers small and focused on external tools.
- Group external consumer tests in `pkg/bdev/consumer/`, local service suites in `pkg/bdev/emulators/` and repeatable benchmarks in `pkg/bdev/bench/`. Keep user-facing examples in `examples/`. Store experiments and raw results outside the repository.
- Check `workspace.blood` before adding manifests. Recursive globs can pull isolated fixtures into the build. Include all intended packages, run isolated consumers separately and verify the selected build and release entry still names the product. Run `mise run layout` when available. Keep standalone example manifests outside the workspace members.
- Use `mise tasks` to discover available commands. For new suites prefer `integration` for offline consumers, `emulators` for local services, `bench` for measurements and `verify` for the gate plus applicable correctness suites. Keep live writes opt-in.

## Check the choice

1. Write two possible calls, each with a success and a failure. Compare what the caller must know, the permissions, compatibility and how you would test it.
2. Unsure about an ownership or effect rule? Compile the smallest example in a temporary package.
3. Recommend one. Name the tradeoff, the callers that change and the first test.

When asked for a survey, rank problems by the work they cause today and show the first useful step. Do not refactor beyond the request.
