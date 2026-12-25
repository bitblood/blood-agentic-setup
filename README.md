# Blood Agentic Setup

A small template for Blood projects: tests, one check command, skills for any coding agent, and releases from a labeled PR.

## Create a project

You need [mise](https://mise.jdx.dev/), [uv](https://docs.astral.sh/uv/), Git and Clang 16+.

```sh
curl -fsSL https://raw.githubusercontent.com/bitblood/blood-agentic-setup/HEAD/setup.sh | bash -s -- hello-tools
cd hello-tools
mise trust
mise run setup
mise run gate
```

Add options after the name, for example `--data project_type=library --data workspace=true`.

| Option | Default | Meaning |
| --- | --- | --- |
| `project_name` | Folder name | Lowercase words with hyphens or underscores |
| `project_type` | `cli` | `cli` or `library` |
| `workspace` | `false` | Put packages under `apps/` and `pkg/` |
| `project_license` | `Apache-2.0` | Leave empty to add your own |

## What you get

| File | Use |
| --- | --- |
| `mise.toml` | Tool versions and every command |
| `AGENTS.md`, `CLAUDE.md` | Rules for coding agents |
| `.agents/skills/` | Plan, implement, debug and review. `.claude/skills/` points to them |
| `bandage.toml`, `blood-lint.json` | Limits and lint rules |
| `.github/workflows/ci.yml` | Runs `mise run gate` on every PR and merge, on Linux amd64 and arm64 |
| `.github/workflows/release.yml`, `.github/release.sh` | The release PR |

`mise run setup` downloads the [official Blood skill](https://github.com/anomalyco/blood/tree/dev/skills/blood) from its `dev` branch. Run it again for the newest version. It also installs a pre-commit hook, unless the project already has one.

## What is enforced

| Check | Before a commit | `mise run gate` and CI |
| --- | --- | --- |
| `blood check`: types and ownership | Yes | Yes |
| `blood lint .`: warnings and errors. Its "advice" is printed but passes | Yes | Yes |
| Bandage: unused code, unused dependencies, cycles, complexity over 50 | Yes | Yes |
| Tests | No | Yes |
| `blood build`, for CLIs | No | Yes |

Blood has no formatter yet, and nothing checks `snake_case`. The limits of 150 lines per function and 1,500 per file are written rules in `AGENTS.md`. Change what runs before a commit in the `pre-commit` task in `mise.toml`.

## Your own tasks

Add them to `mise.toml`:

```toml
[tasks]
seed = "blood run scripts.seed"
```

Longer scripts can go in `.mise/tasks/`. Template updates touch neither. To add a check to every PR, add it to `gate`.

## Free disk space

Blood keeps its cache in `~/.cache/blood` and never removes a project's part of it, even after you delete the project.

| Command | Deletes |
| --- | --- |
| `mise run clean` | This project's cache, `dist/` and the old `.blood/` folder |
| `mise run clean-cache` | Caches of projects that no longer exist, and shared files above 5 GB |

Both are safe for your code. The next build is slower, and `blood test --failed` forgets earlier failures. Run them when no build is running. `mise prune` removes compiler versions no project uses.

## Releases

1. Allow GitHub Actions to create pull requests (Settings > Actions > General, first in the organization, then in the repository) and set the repository variable `ENABLE_RELEASES` to `true`.
2. In the branch rules for your default branch, require a pull request and the `gate` check. The release PR then can't be merged without a label or while its version is being updated.
3. After each merge, the release PR lists the merged PRs and their authors since the last version. Work pushed without a PR is not listed.
4. A maintainer adds one label: `release:patch`, `release:minor` or `release:major`. The PR title shows the new version. New merges keep the label.
5. Merge once `gate` is green. The gate runs again and the version is tagged and published. CLIs include Linux builds for amd64 and arm64.

Without that branch rule, merging without a label publishes nothing. Branches must be named `main`, `master` or `trunk`.

## Update a project

Commit your work, then run `uvx copier update --defaults` in the project. It fetches the latest version of this template's `trunk`. It updates the skills, workflows, `AGENTS.md` and `.gitignore` and keeps your additions to them. If you both changed the same lines, Git shows a conflict.

Updates never touch code, README, license, manifests, `mise.toml`, `bandage.toml` or `blood-lint.json`. Change tool versions yourself in `mise.toml`.

## Test this template

```sh
bash tests/release.sh
bash tests/template.sh
```
