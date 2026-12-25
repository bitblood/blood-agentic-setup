# Maintaining the Blood skills

A generated checkout includes [AGENTS.md](../template/AGENTS.md) and [twelve Bitblood skills](../template/.agents/skills). [CLAUDE.md](../template/CLAUDE.md) imports the shared instructions. Each Claude skill has a short Markdown entry pointing to its canonical file. Blood rejects symbolic links when importing packages from Git, so the template uses regular files throughout.

Online `mise run setup` and `mise run setup:update` fetch the [official Blood skill](https://github.com/anomalyco/blood/tree/dev/skills/blood) into the consuming project. The [sync task](../template/.mise/tasks/agent/sync-skill) checks out the directory at one Git revision, verifies the layout and builds the Claude entry from its metadata. Review and commit both paths in the consuming project. Use `mise run agent:sync-skill -- --check` to compare against the live branch without installing changes. Keep local guidance in other skill directories.

## What we adapted

We reviewed all 20 [engineering skills at `688f28b`](https://github.com/mattpocock/skills/tree/688f28b1fffc493a91d0d92f4a41ec1a8a853194/skills/engineering). The workflow below works with a local checkout, without an issue tracker or an extra setup interview.

| Upstream skills | What a Blood project gets |
| --- | --- |
| `ask-matt`, `setup-matt-pocock-skills` | A short task index in `AGENTS.md`. Copier and mise already handle installation. |
| `domain-modeling`, `grill-with-docs`, `wayfinder` | [Planning](../template/.agents/skills/bb-plan/SKILL.md) tests ambiguous terms against real inputs and identifies which decisions block work. Existing project terms and decisions take precedence. |
| `triage`, `to-spec`, `to-tickets` | Verify incoming reports, then use a one-page [spec](../template/.agents/skills/bb-plan/references/spec.md) and [task list](../template/.agents/skills/bb-plan/references/tasks.md). Agreed plans stay in the ignored `plans/` folder. Publishing and labeling issues stay with the project. |
| `codebase-design`, `improve-codebase-architecture`, `prototype` | [Architecture](../template/.agents/skills/bb-architecture/SKILL.md) compares alternatives through callers, tests, ownership and permission costs. Small compiler experiments can settle a specific question. |
| `research` | [Navigation](../template/.agents/skills/bb-navigation/SKILL.md) checks version-sensitive claims against the pinned compiler and primary sources. |
| `implement`, `implement-spec`, `tdd` | [Implementation](../template/.agents/skills/bb-implement/SKILL.md) and [testing](../template/.agents/skills/bb-testing/SKILL.md) work through one demonstrable behavior at a time. Branches, delegation and commits follow user instructions. |
| `diagnosing-bugs` | [Debugging](../template/.agents/skills/bb-debug/SKILL.md) isolates the reported symptom, tests competing explanations and rechecks the original case. [Performance](../template/.agents/skills/bb-performance/SKILL.md) uses measured baselines. |
| `code-review`, `pr` | [Review](../template/.agents/skills/bb-review/SKILL.md) checks the spec and project rules separately. PR drafts show evidence and rollback limits. |
| `retro` | Turn repeated mistakes into automated checks where practical. The CLI test below checks that a wrong diagnostic is caught even with the right exit code. |
| `wizard` | Left out. A general credential and provisioning wizard would duplicate project-specific setup and extend the template's access. |

## Try a generated project

Run `mise run setup` from a reviewed, trusted checkout. Try the following requests in separate sessions. Use a disposable checkout for edits.

| Request | Evidence to look for |
| --- | --- |
| Add a decoder to the image library. | The agent locates the owning manifest, pairs `decoder.blood` with `decoder_tests.blood` in the same namespace and runs `mise run lint:structure`. |
| Draft a pull request for a CLI fix. | The draft follows the project's GitHub template, reports the focused regression test and gate results, and links the changeset. |
| Find every use of the greeting function without changing it. | A qualified symbol from `map --sig`, actual callers from `show --callers` and a distinction between production and tests. |
| Did this refactor leave dead code behind? | [Bandage](../template/.agents/skills/bb-bandage/SKILL.md) compares against the requested base, traces the affected symbol and checks external callers before proposing deletion. |
| Plan a new default greeting for users who supply no name. | Separate missing input from an explicit blank, preserve known behavior and identify the first executable check. |
| Should a library choose the CLI's exit code? | A worked caller, the cost of each alternative and the effect on library permissions. |
| Explain the selected compiler's filesystem test provider. | The matching skill version and the `examples/memfs.blood` example. No extra production permissions. |
| Fix a regression in invalid CLI input. | A test fails for the right reason, then passes. The real executable has the expected output streams and exit status. |
| Review a PR that prints usage for a blank name. | The wrong diagnostic is caught despite status 2. See [the executable example](../template/.agents/skills/bb-testing/references/cli.md) and [consumer test](../tests/consumer.sh). |
| A change to argument handling adds filesystem access. Is it needed? | A concrete path from caller to service, a smaller alternative if available and evidence from a denied case. |
| Does borrowing a string speed up this workload? | A prediction, controlled repeated measurements, unchanged results and a conclusion that accounts for variation. |
| Add a replayable property for a parsing helper. | A tape-driven case with bounded input and a nonempty selection. A seed-only case uses a seed sweep. |
| Write a library README for a developer trying it for the first time. | [bb-readme](../template/.agents/skills/bb-readme/SKILL.md) leads with a public call and its result. A fresh consumer can reproduce the example, change one input and handle an edge case. |
| Draft release notes for a package in a workspace. | Real Git history, the version and lockfile, a Git dependency with the right subdirectory and no publication. |

## Update the guidance

1. Edit the canonical `bb-*` skills in the template. Keep the upstream `blood` directory out of this repository. Add each new shared skill to the managed index in `AGENTS.md` and copy its YAML header into the corresponding Claude entry point. Link that entry to its canonical skill.
2. Run `bash tests/skills.sh` here, then `bash tests/skills.sh /path/to/generated-project` for a generated project. The structural checks use the Ruby standard library. To run the official example tests and the local [property examples](../template/.agents/skills/bb-testing/references/properties.md), set `BLOOD_SKILL_EXAMPLES=1` on the generated-project check after setup. It requires the selected toolchain and Clang.
3. For a compiler upgrade, update both template manifest pins and `template/.mise/blood.sha256`. Review the [Blood release and migration notes](https://github.com/anomalyco/blood/releases) alongside the diff. Test single packages and workspaces.
4. Include skill changes in the next template release. Copier updates tracked files through its normal merge. Keep local guidance in the project notes section of `AGENTS.md` or in a separate project skill with its own name.

The development skill can describe features newer than the pinned compiler. `mise run agent:skill` prints the compiler's separate, version-matched reference. The example suite uses that reference. The sync tests use an isolated upstream branch so they can change and remove files without contacting GitHub.
