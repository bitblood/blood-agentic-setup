# Blood Agentic Setup

A small template for Blood projects: tests, one check command, skills for any coding agent, and releases from a labeled PR.

## Set up with a coding agent

Give your agent this message:

> Set up a new or existing Blood project by following "Set up a repository" in https://github.com/bitblood/blood-agentic-setup/blob/main/README.md. Ask me the questions in step 1 first.

## Set up a repository

This works for a new project and for [an existing one](#use-it-in-an-existing-project).

Do the steps in order. Each ends with a check; stop and fix a failed check before you go on.

**For agents:** run the commands yourself. Ask before you make anything public, install software or change organization settings. Steps marked **Owner** need a person in the browser. Never print tokens.

### 1. Choose

| Question | Default |
| --- | --- |
| Project name: lowercase words with hyphens, such as `hello-tools` | None, ask |
| Command-line app (`cli`) or `library`? | `cli` |
| For a CLI: publish downloads for `linux`, `macos` or both with each release (`release_cli`)? | None, [add it later](#publish-a-cli) |
| Several packages in one repository (`workspace`)? | `false` |
| License: `Apache-2.0`, or empty to add your own | `Apache-2.0` |
| GitHub owner, a user or an organization (`github_owner`) | None, ask |
| Private or public? On GitHub's free plan, branch rules work only for public repositories | `private` |
| Releases from a labeled PR? | Yes |

### 2. Install the tools

You need [Git](https://git-scm.com/), [mise](https://mise.jdx.dev/getting-started.html), [uv](https://docs.astral.sh/uv/getting-started/installation/), Clang 16+ and, for the commands below, the [GitHub CLI](https://cli.github.com/). mise installs Blood and Bandage later. This works on Linux and on Macs with Apple Silicon.

```sh
git --version && mise --version && uvx --version && clang --version && gh auth status
```

**Check:** every command works and `gh` is logged in. If not, run `gh auth login`.

### 3. Create the project

For existing code, follow [Use it in an existing project](#use-it-in-an-existing-project) instead of this step. **People** run this and answer the questions:

```sh
bash <(curl -fsSL https://raw.githubusercontent.com/bitblood/blood-agentic-setup/main/setup.sh) hello-tools
```

**Agents** pass the answers. Leave out options that keep their default:

```sh
curl -fsSL https://raw.githubusercontent.com/bitblood/blood-agentic-setup/main/setup.sh |
  bash -s -- hello-tools --defaults --data github_owner=your-name --data project_type=cli --data workspace=false \
  --data 'release_cli=[linux, macos]' --data project_license=Apache-2.0
```

Then:

```sh
cd hello-tools
mise trust
mise run setup
mise run gate
```

**Check:** the gate ends without an error. A CLI also prints `Hello, Ada!` for `dist/hello-tools Ada`.

### 4. Create the GitHub repository

Set these two values first. All later commands use them.

```sh
REPO=your-name/hello-tools
VISIBILITY=private

git add -A
git commit -m "feat: start"
gh repo create "$REPO" "--$VISIBILITY" --source . --remote origin
```

**Check:** `gh repo view "$REPO"` shows the repository. It is still empty; step 6 pushes.

### 5. Allow releases

Releases are on by default, and nothing is published until you merge a labeled release PR. GitHub only has to allow the workflow to open that PR.

1. **Owner, only for an organization:** open `https://github.com/organizations/YOUR-ORG/settings/actions`. Under "Workflow permissions", turn on **Allow GitHub Actions to create and approve pull requests** and save. This allows every repository in the organization to use it.
2. Turn on the same setting for this repository:

```sh
gh api -X PUT "repos/$REPO/actions/permissions/workflow" \
  -f default_workflow_permissions=read -F can_approve_pull_request_reviews=true
```

**Check:** the command works. An error with "organization does not allow" means the owner has not done part 1 yet.

If you don't want releases, run `gh workflow disable release.yml -R "$REPO"` after step 6 instead. Template updates keep it off.

### 6. Push

```sh
git push -u origin main
gh run list -R "$REPO"
```

**Check:** after about a minute, the CI run succeeds. `gh pr list -R "$REPO"` also shows "Release: choose a version". Leave that PR open until you want to release.

If the push asks for a password, run `gh auth setup-git`. If it is refused because of a workflow file, run `gh auth refresh -s workflow`. Then push again.

### 7. Protect the branch

This allows changes only through pull requests, and only when `gate` is green. Run it after the first push.

```sh
gh api -X POST "repos/$REPO/rulesets" --input - <<'JSON'
{
  "name": "Protect the default branch",
  "target": "branch",
  "enforcement": "active",
  "conditions": { "ref_name": { "include": ["~DEFAULT_BRANCH"], "exclude": [] } },
  "rules": [
    { "type": "deletion" },
    { "type": "non_fast_forward" },
    { "type": "pull_request", "parameters": {
      "required_approving_review_count": 0,
      "dismiss_stale_reviews_on_push": false,
      "require_code_owner_review": false,
      "require_last_push_approval": false,
      "required_review_thread_resolution": false } },
    { "type": "required_status_checks", "parameters": {
      "strict_required_status_checks_policy": false,
      "required_status_checks": [{ "context": "gate" }] } }
  ]
}
JSON
```

Raise `required_approving_review_count` to `1` if someone else must approve each PR.

**Check:** `gh api "repos/$REPO/rules/branches/main" --jq '.[].type'` lists `pull_request` and `required_status_checks`. An error about upgrading means the free plan does not support this for a private repository. The project still works, but nothing stops a merge with a failed check.

### GitHub settings at a glance

The same settings in the browser, for anyone who prefers clicking:

| Setting | Where | Value |
| --- | --- | --- |
| Actions may create PRs | Organization, then repository: Settings > Actions > General > Workflow permissions | On. Keep "Read repository contents" selected |
| Releases | Repository: Actions > Release > ... > Disable workflow | Leave on, or disable it to turn releases off |
| Branch protection | Repository: Settings > Rules > Rulesets > New branch ruleset | Active, on the default branch: require a pull request, and require the status check `gate` |

No secrets or tokens are needed. The release labels are created automatically.

### Next

Replace the greeting example with your own code, and describe the project in `README.md` and under "Project notes" in `AGENTS.md`. Everyone who clones the repository runs `mise trust` and `mise run setup` once.

## Use it in an existing project

Commit your work, then run this in the main folder of the repository. It works for Blood code, for an empty clone and for a folder without Git.

```sh
bash <(curl -fsSL https://raw.githubusercontent.com/bitblood/blood-agentic-setup/main/setup.sh) .
```

**Agents** add `--defaults` and pass answers with `--data`, as in [step 3](#3-create-the-project).

| | What happens |
| --- | --- |
| Your files | Never changed |
| Missing files | Added |
| A file that differs from the template, such as `AGENTS.md` or `.gitignore` | The template's version is added as `AGENTS.md.new` |
| Existing Blood code | Its name and type are read from `package.blood`. The greeting example and README are left out. With `--defaults`, no license is added |
| Your own README, license or code of conduct | Kept, without a second one or a `.new` file |

Then:

1. Merge each `.new` file into yours and delete it. Your agent can do this. For `mise.toml`, copy the tools and tasks you miss.
2. Run `mise trust`, `mise run setup` and `mise run gate`. Existing code may have findings; fix them, or adjust `bandage.toml` and `blood-lint.json`.
3. Commit on a branch and open a pull request. Remove older workflows that do the same as `ci.yml` or `release.yml`.
4. Do steps [5](#5-allow-releases) and [7](#7-protect-the-branch) for the GitHub settings.

**Check:** `git diff` shows only your merges, and the gate ends without an error.

**Workspaces:** pass the CLI or library to release, such as `--data project_name=tool --data project_type=cli`. It must be in `apps/` or `pkg/`; otherwise setup tells you which paths to correct. **Releases** read `version: "0.1.0"` from `package.blood` and continue from your latest `v1.2.3` tag.

## What you get

| File | Use |
| --- | --- |
| `mise.toml` | Tool versions and every command |
| `AGENTS.md`, `CLAUDE.md` | Rules for coding agents |
| `.agents/skills/` | Plan, design, implement, debug, secure, document and review. `.claude/skills/` points to them |
| `bandage.toml`, `blood-lint.json` | Limits and lint rules |
| `CODE_OF_CONDUCT.md` | The same one Blood uses. Change it as you like; updates keep your version |
| `.github/workflows/ci.yml` | Runs `mise run gate` on every PR and merge, on Linux amd64 and arm64 |
| `.github/workflows/release.yml`, `.github/release.sh` | The release PR |
| `install.sh` | Installs your CLI. Only with `release_cli` |

`mise run setup` downloads your dependencies and the [official Blood skill](https://github.com/anomalyco/blood/tree/dev/skills/blood) from its `dev` branch. Run it again for the newest version. It also installs a pre-commit hook, unless the project already has one.

## What is enforced

| Check | Before a commit | `mise run gate` and CI |
| --- | --- | --- |
| `blood check`: types and ownership | Yes | Yes |
| `blood lint .`: warnings and errors. Its "advice" is printed but passes | Yes | Yes |
| Bandage: unused code, unused dependencies, cycles, complexity over 50 | Yes | Yes |
| Tests | No | Yes |
| `blood build`, for CLIs | No | Yes |

Blood has no formatter yet, and nothing checks `snake_case`. The limits of 150 lines per function and 1,500 per file are written rules in `AGENTS.md`. Change what runs before a commit in the `pre-commit` task in `mise.toml`.

## Develop

| Command | Use |
| --- | --- |
| `mise run dev Ada` | Run the current code of a CLI. Put `--` before options: `mise run dev -- --help` |
| `mise run test -k NAME` | Run matching tests |
| `mise run build` | Build `dist/<name>` for your own computer |
| `mise run gate` | Everything CI checks |

To use your build from other folders, link it once with `ln -s "$PWD/dist/hello-tools" ~/.local/bin/`. Each `mise run build` then updates it. You need no release to test your changes.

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

They need the setting from [step 5](#5-allow-releases).

1. After each merge, the release PR lists the merged PRs and their authors since the last version. Work pushed without a PR is not listed.
2. A maintainer adds one label: `release:patch`, `release:minor` or `release:major`. The PR title shows the new version. New merges keep the label.
3. Merge once `gate` is green. The gate runs again and the version is tagged and published. With [`release_cli`](#publish-a-cli), your CLI is built and attached.

Without the branch rule from [step 7](#7-protect-the-branch), merging without a label publishes nothing. Branches must be named `main`, `master` or `trunk`. Forks do not release.

### Release notes

There are no changeset files. The title of each merged PR becomes one line, so write it for users: "Add CSV export", not "refactor writer". Start it with `Breaking:` when users must change something.

| To change the notes | Edit |
| --- | --- |
| Before publishing | The title of the original PR, also after it is merged |
| After publishing | The release: **Releases** > pencil icon, or `gh release edit v1.2.0 --notes-file notes.md` |

Do not edit the text of the release PR. It is replaced after each merge or label change, and publishing does not use it.

## Publish a CLI

A new CLI project builds and tests its program but publishes only a version tag and notes. To add downloads, choose the systems when you create the project or at any time later:

```sh
uvx copier update                                                    # people: answer the questions
uvx copier update --defaults --data 'release_cli=[linux, macos]'     # agents
```

This adds `install.sh` and the build jobs to `release.yml`. Review and merge it like any change. The choice is saved in `.copier-answers.yml`; `release_cli=[]` removes everything again.

| Choice | Each release includes |
| --- | --- |
| `linux` | Builds for amd64 and arm64. Each is one file without system libraries, so it also runs on Alpine and older systems. amd64 needs a processor with AVX2, about 2013 or newer |
| `macos` | A build for Apple Silicon with macOS 15 or newer. In private repositories, GitHub charges more for Mac minutes |
| Either | `SHA256SUMS.txt` and `install.sh` |

Write the choice as a list, also for one system: `release_cli=[linux]`. The Linux build passes `--target` to your `build` task and uses musl, so C libraries you link must be available for musl.

Each release shows its install command. `install.sh` works only while the repository is public:

```sh
curl -fsSL https://github.com/your-org/my-cli/releases/latest/download/install.sh | sh                 # latest version
curl -fsSL https://github.com/your-org/my-cli/releases/latest/download/install.sh | sh -s -- 1.2.0     # one version
mise use -g github:your-org/my-cli                                                                     # with mise
```

`install.sh` picks the file for the computer, checks its checksum and installs to `~/.local/bin`, or to `INSTALL_DIR`. mise may hide a release for its first 24 hours; add the version, such as `@1.2.0`, to get it sooner. PR checks run only on Linux, so a problem on Macs first shows up in the release, which is then not published.

GitHub sometimes has no free Mac for a while and cancels that build. Nothing is published then. Run it again with `gh run rerun RUN_ID --failed`, or **Re-run failed jobs** on the run's page.

## Update a project

Commit your work, then run one of these in the project:

```sh
uvx copier update --defaults     # get the latest template, keep your choices
uvx copier update                # the same, but ask the setup questions again
```

Then review the changes with `git diff`, run `mise run gate` and commit. If you and the template changed the same lines, Git shows a conflict to resolve first.

| Updated, keeping your additions | Never touched |
| --- | --- |
| Skills, `AGENTS.md`, `CLAUDE.md`, `.gitignore`, workflows, `release.sh`, `install.sh` | Code, README, license, `package.blood`, `mise.toml`, `bandage.toml`, `blood-lint.json` |

- To change one choice, pass it: `uvx copier update --defaults --data 'release_cli=[linux]'`. Don't edit `.copier-answers.yml` by hand.
- Change tool versions yourself in `mise.toml`. New template tasks, such as `dev = "blood run NAMESPACE.main --"`, are also yours to add.
- Updates come from the latest version of this template's `main`.
- `setup.sh` is only for the first time. In a project that already has `.copier-answers.yml`, it stops and points to `copier update`.

**If your project used `ENABLE_RELEASES`:** releases are now on without that variable, so you can delete it. To keep CLI downloads, choose [`release_cli`](#publish-a-cli).

## Test this template

```sh
bash tests/release.sh
bash tests/template.sh
```
