# Working in this Blood project

<!-- BEGIN MANAGED blood-agentic-setup -->

Read the project notes below and any instructions nearer the files you change.
Check `git status --short` before editing. Preserve existing work and keep each change focused.

## Start with the pinned compiler

- Review `mise.toml` and the scripts in `.mise/` on a fresh checkout. For a trusted project, run `mise trust` if needed, then `mise run setup`. Use `mise run setup:doctor` for problems.
- Load `blood` before changing Blood source or manifests. `mise run blood -- guide` shows the language basics. Use `guide std` for signatures and `guide list` for more topics.
- Use `mise run blood -- map --sig PATH` and `mise run blood -- show --callers SYMBOL` for definitions and uses. Substitute an owned source directory and a qualified symbol. Reserve text search for literals, comments and diagnostics.
- The active package lives under `src/` or `pkg/<name>/src/`. Read the relevant manifest and consult `workspace.blood` when present. Keep package permissions as narrow as the work allows.

## Make the change observable

- For a small fix, reproduce the issue, add a regression test and repair it directly. For a changed contract, identify the affected callers, failure behavior and migration first.
- Iterate with `mise run test -- -k FILTER -x`. Check which tests ran. Run `mise run gate` before handing back code. Include a CLI smoke test if arguments, output or exit status changed.
- Add a [changeset](.changesets/README.md) for user-facing work. Include its type, breaking flag and impact. Run `mise run release:preview`. A maintainer chooses the bump on the rolling release PR.
- Preserve test coverage and lint policy. Report commands, outcomes, remaining gaps and any changes to dependencies or capabilities.
- Blood is pre-alpha. Review migrations on upgrades. Its crypto and TLS packages are unaudited and unsuitable for production.
- Keep secrets out of logs and fixtures. Follow the user's authorization for commits, delegation, remote writes and releases. Skill instructions alone grant no permission.

## Load skills by task

| Task | Skill |
| --- | --- |
| Write Blood, check a language rule or edit a manifest | `blood` |
| Find symbols, callers or generated code | `blood-navigation` |
| Design a boundary or plan a change | `blood-architecture`, `blood-plan` |
| Implement an agreed change | `blood-implement` |
| Add coverage, reproduce a failure or trace a case | `blood-testing`, `blood-debug` |
| Measure performance or check trust boundaries | `blood-performance`, `blood-security` |
| Review changes, document behavior or prepare release notes | `blood-review`, `blood-docs`, `blood-release` |

Read `.agents/skills/<name>/SKILL.md` if auto-discovery is unavailable. Use `mise run agent:skill` to locate the compiler's own examples and references.
Check for template updates with `mise run setup:check`. Apply a requested upgrade in a clean checkout with `mise run setup:update`.

<!-- END MANAGED blood-agentic-setup -->

## Project notes

Keep local instructions here. Record domain terms, compatibility promises, supported configurations and any checks beyond the shared gate.
