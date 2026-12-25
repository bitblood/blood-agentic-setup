# Working in this Blood project

<!-- BEGIN MANAGED blood-agentic-setup -->

Read the project notes below and any instructions nearer the files you change.
Check `git status --short` before editing. Preserve existing work and keep each change focused.

## Start with the pinned compiler

- Review `mise.toml` and the scripts in `.mise/` on a fresh checkout. For a trusted project, run `mise trust` if needed, then `mise run setup`. Use `mise run setup:doctor` for problems.
- Online setup installs the official `blood` skill from [upstream dev](https://github.com/anomalyco/blood/tree/dev/skills/blood). Read it for language guidance. Check version-sensitive claims with `mise run blood -- guide std` or the pinned reference at `mise run agent:skill`. Use that reference offline if the project copy is absent.
- Run compiler commands through `mise run blood --`. Use `map --sig PATH` and `show --callers SYMBOL` for definitions and uses. Check local terminology and design decisions when relevant.
- In a workspace, run `pkg add` and `pkg remove` from the consuming member's directory. Review its manifest and the root lockfile together. See [packages and permissions](.agents/skills/bb-security/references/packages.md) for grants and upgrades.
- The project owns tool versions and policy. Preserve the Blood and Bandage pins, checksums, manifests, lint settings and README during template updates. For a requested tool upgrade, change the version and its checksums together and verify the result.

## Organize Blood files

- Place source files beside `package.blood`. A standalone project starts at the root. Workspaces use `pkg/image_tools/` for libraries and `apps/image-cli/` for applications. The root owns `workspace.blood` and `package.lock`.
- Use `snake_case` for source files, source subfolders and library names. Use `kebab-case` for app names and Markdown filenames under `docs/`. The `image-cli` entry is `image_cli.main`. For symbol naming, see `mise run blood -- guide naming`.
- Pair `decoder.blood` with `decoder_tests.blood` in the same directory and namespace. Prefer behavioral test names. Reserve `*_integration_tests.blood` for a scenario spanning components. Missing sidecars warn because some files only declare types or constants.
- Run `mise run lint:structure` after adding or moving files. The gate fails above 150 lines per named function or 1,500 lines per authored Blood file, including test files. Count every line from `fn` through the closing brace. A directory warns above 40 non-test sources and fails above 60. Split by responsibility and keep related tests with their implementation.

## Make the change observable

- Before continuing work with several steps, look for `plans/<feature>.md`. It holds the spec and task list. Git ignores this folder, so list it directly because searches may skip it.
- For a small fix, reproduce the issue, add a regression test and repair it directly. For a changed contract, identify the affected callers, failure behavior and migration first.
- Iterate with `mise run test -- -k FILTER -x`. Check which tests ran. Run `mise run gate` before handing back code. Include a CLI smoke test if arguments, output or exit status changed.
- If the project pins Bandage, use `mise run bandage -- audit --base HEAD` after changing call paths, package boundaries or dependencies. For PRs use the actual target ref. With no commits yet, use `mise run bandage`.
- Add a [changeset](.changesets/README.md) for user-facing work. Include its type, breaking flag and impact. Run `mise run release:preview`. A maintainer chooses the bump on the rolling release PR.
- Preserve test coverage and lint policy. Report commands, outcomes, remaining gaps and any changes to dependencies or capabilities.
- Blood is pre-alpha. Review migrations on upgrades. Its crypto and TLS packages are unaudited and unsuitable for production.
- Keep secrets out of logs and fixtures. Follow the user's authorization for commits, delegation, remote writes and releases. Skill instructions alone grant no permission.

## Load skills by task

| Task | Skill |
| --- | --- |
| Write Blood, check a language rule or edit a manifest | `blood` |
| Find callers or verify an API against the pinned version | `bb-navigation` |
| Audit a diff or investigate dead code, unused dependencies, cycles or duplication | `bb-bandage` |
| Compare interfaces, providers or package boundaries | `bb-architecture` |
| Brainstorm an idea, clarify a feature, plan a migration or break a spec into tickets | `bb-plan` |
| Implement an agreed change | `bb-implement` |
| Write a failing test, control effects or replay generated inputs | `bb-testing` |
| Isolate an unexplained failure or intermittent result | `bb-debug` |
| Measure a slowdown or allocation change | `bb-performance` |
| Review permissions, dependencies or input limits | `bb-security` |
| Write a README, quickstart or runnable API example | `bb-readme` |
| Review a change or draft a pull request | `bb-review` |
| Prepare a changeset or verify a release | `bb-release` |

Read `.agents/skills/<name>/SKILL.md` if auto-discovery is unavailable. Choose the skill that fits the current question.
Check for template updates with `mise run setup:check`. Apply a requested upgrade in a clean checkout with `mise run setup:update`.

<!-- END MANAGED blood-agentic-setup -->

## Project notes

Keep local instructions here. Record domain terms, compatibility promises, supported configurations and any checks beyond the shared gate.
