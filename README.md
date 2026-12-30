# Blood Agentic Setup

A small template for Blood projects: tests, one check command, skills for any coding agent, and releases from one file.

## Set up with a coding agent

Give your agent this message:

> Set up a new or existing Blood project by following "Set up a repository" in https://github.com/bitblood/blood-agentic-setup/blob/main/README.md. Ask me only for the choices in step 1 that the project doesn't already answer.

## Set up a repository

This works for a new project and for [an existing one](#use-it-in-an-existing-project).

Do the steps in order. Each ends with a check; stop and fix a failed check before you go on.

**For agents:** run the commands yourself. Ask before you make anything public, install software or change organization settings. Steps marked **Owner** need a person in the browser. Never print tokens.

### 1. Choose

For an existing Blood project, let setup detect the name and type. Keep its current license.

| Question | Default |
| --- | --- |
| Project name: lowercase words with hyphens, such as `hello-tools` | None, ask |
| GitHub owner, a user or an organization (`github_owner`) | None, ask |
| First package, a command-line app (`cli`) or a `library` | `cli` |
| License: `Apache-2.0`, or empty to add your own | `Apache-2.0` |

Every project starts with a workspace. You can [add more packages](#add-a-package) at any time. Choose visibility when creating the GitHub repository and [download platforms](#publish-a-cli) when preparing a release.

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
  bash -s -- hello-tools --defaults --data github_owner=your-name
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

Choose `private` or `public` here. On GitHub's free plan, branch rules work only for public repositories. Ask the owner before making a repository public.

```sh
REPO=your-name/hello-tools
VISIBILITY=private

git add -A
git commit -m "feat: start"
gh repo create "$REPO" "--$VISIBILITY" --source . --remote origin
```

**Check:** `gh repo view "$REPO"` shows the repository. It is still empty; step 5 pushes.

### 5. Push

```sh
git push -u origin main
gh run list -R "$REPO"
```

**Check:** after about a minute, the CI run succeeds.

If the push asks for a password, run `gh auth setup-git`. If it is refused because of a workflow file, run `gh auth refresh -s workflow`. Then push again.

### 6. Protect the branch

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
| Branch protection | Repository: Settings > Rules > Rulesets > New branch ruleset | Active, on the default branch: require a pull request, and require the status check `gate` |

This is the only setting. No secrets or tokens are needed.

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

1. Merge each `.new` file into yours and delete it. Your agent can do this. For `mise.toml`, copy the tools you need. Shared commands live in `.mise/config.toml`.
2. Run `mise trust`, `mise run setup` and `mise run gate`. Existing code may have findings; fix them, or adjust `bandage.toml` and `blood-lint.json`.
3. Commit on a branch and open a pull request. Remove older workflows that do the same as `ci.yml` or `release.yml`.
4. Do step [6](#6-protect-the-branch) to protect the branch.

**Check:** `git diff` shows only your merges, and the gate ends without an error.

Setup leaves all code in place. A standalone package in the main folder keeps working. If packages already exist under `pkg/`, setup supplies a missing `workspace.blood` and lists nested packages outside the isolated fixture directories. Keep workspace packages under `pkg/`. Standalone examples can live in `examples/`. Review [workspace membership](#workspace-membership-and-tests) before running the gate.

Setup reads the package names and uses `entry` to identify CLIs. For CLI tasks and releases it defaults to the first CLI alphabetically, or the first library if there are no CLIs. When `pkg/` exists, setup looks there for the product. It skips untracked files ignored by Git. If it finds only isolated fixtures, it stops without writing files. Automatic selection skips standalone examples, `pkg/bdev/`, `pkg/bench/` and packages under `pkg/*-testkit/`. Select a specific package with `--data project_name=tool`. Blood checks and tests all workspace members. The gate builds only the selected CLI.

Releases continue from your latest `v1.2.3` tag. In `releases/`, only files named like `v1.2.0.md` and a `README.md` may exist.

## What you get

| File | Use |
| --- | --- |
| `pkg/` | Your code. Each library or CLI has its own folder, such as `pkg/hello-tools` |
| `workspace.blood` | Includes direct packages under `pkg/` by default |
| `mise.toml` | Tool versions and your own tasks |
| `.mise/config.toml` | Shared commands, updated by Copier |
| `AGENTS.md`, `CLAUDE.md` | Rules for coding agents |
| `.agents/skills/` | Plan, design, implement, test, benchmark, debug, secure, document, review, commit, open PRs and release. `.claude/skills/` points to them |
| `bandage.toml`, `blood-lint.json` | Limits and lint rules |
| `CODE_OF_CONDUCT.md` | The same one Blood uses. Change it as you like; updates keep your version |
| `.github/workflows/ci.yml` | Runs `mise run gate` on every PR and merge, on Linux amd64 and arm64 |
| `.github/workflows/release.yml`, `.github/release.sh` | Publish a version when you merge its [release file](#releases) |
| `install.sh` | Installs your CLI. Only with `release_cli` |

`mise run setup` downloads your dependencies and the [official Blood skill](https://github.com/anomalyco/blood/tree/dev/skills/blood) from its `dev` branch. Run it again for the newest version. It also installs a pre-commit hook, unless the project already has one.

## What is enforced

| Check | Before a commit | `mise run gate` and CI |
| --- | --- | --- |
| `blood check`: types and ownership | Yes | Yes |
| `blood lint .`: warnings and errors. Its "advice" is printed but passes | Yes | Yes |
| Bandage: unused code, unused dependencies, cycles, bugs, complexity over 50 | Yes | Yes |
| Tests | No | Yes |
| Check package locations, membership and fixture isolation | No | Yes |
| `blood build` for the selected CLI | No | Yes |

Blood has no formatter yet, and nothing checks `snake_case`. The limits of 150 lines per function and 1,500 per file are written rules in `AGENTS.md`. To customize what runs before a commit, define `pre-commit` in `mise.toml`.

### Bandage review

Pull requests get GitHub annotations for new findings compared with the base commit. The audit warns when a package gains access through its manifest or when no test reaches a new or changed function. These warnings do not block merging. The gate still checks the full workspace.

Run `mise exec -- bandage audit --base origin/main` locally, substituting your target branch. Use `mise exec -- bandage watch` for feedback on save, `mise exec -- bandage trace --cut SYMBOL` to see which callers a removal could break, and `mise exec -- bandage lint --fix --dry-run` to preview automatic lint fixes.

Bandage also reports duplication by default. To enforce a project-specific limit, run `mise exec -- bandage duplication --threshold 5` for a 5% ceiling. Define layers or package boundaries in `bandage.toml` once the project has an architecture to enforce.

## Develop

| Command | Use |
| --- | --- |
| `mise run dev Ada` | Pass `Ada` to the selected CLI. Use `mise run dev -- --help` for options |
| `mise run test -k NAME` | Run matching tests |
| `mise run build` | Build the selected CLI into `dist/` |
| `mise run gate` | Everything CI checks |

To use your build from other folders, link it once with `ln -s "$PWD/dist/hello-tools" ~/.local/bin/`. Each `mise run build` then updates it. You need no release to test your changes.

## CLI entry points

A CLI declares its entry point in `pkg/hello-tools/package.blood` with `entry: "hello_tools.main"`. This names `pub fn main()` in the `hello_tools` namespace, typically in `pkg/hello-tools/main.blood`.

The template writes that entry into `dev` and `build` in `.mise/config.toml`. Library projects omit both tasks. If you change the entry later, override those tasks in `mise.toml`.

## Workspace membership and tests

Start with the product package. All development tools, including `pkg/bdev/`, are optional.

| Location | Purpose |
| --- | --- |
| `pkg/my-tool/` | Library or CLI. Keep `decoder_tests.blood` beside `decoder.blood` |
| `pkg/my-tool-testkit/` | Shared test helpers used through `test_deps` |
| `pkg/bdev/` | Development CLI for tasks that outgrow simple commands in `mise.toml` |
| `pkg/bdev/bench/` | Repeatable benchmarks. Keep experiments and raw measurements outside Git |
| `consumer/`, `emulators/`, `live/` under `pkg/bdev/` | Isolated test projects with their own manifests |
| `examples/` | Standalone examples for users |
| `plans/` | Local notes and supporting files. Git ignores the whole directory |

New workspaces include `pkg/*`, one directory deep. Add nested packages to `workspace.blood` when you create them. For example, a library with subpackages and a benchmark can use this configuration.

```blood
Workspace {
    members: ["pkg/*", "pkg/my-library/**", "pkg/bdev/bench"]
}
```

The recursive pattern covers only the library tree. A broad `pkg/**` would also include isolated fixtures. Run `mise run layout` to find missing packages and fixtures that accidentally joined the workspace.

The gate runs workspace tests. Run standalone examples and external suites separately in isolated workspaces. Use `mise tasks` to see which commands exist. Suggested project tasks are `integration` for offline consumers, `emulators` for local services, `bench` for benchmarks and `verify` for all applicable correctness checks. Keep live writes opt-in.

## Add a package

A project can hold any number of libraries and CLIs. Each gets a folder in `pkg/`:

```sh
mise exec -- blood new --lib pkg/text-tools
mise exec -- blood new pkg/my-tool
mise run gate
```

Use hyphens for directories and binaries, and underscores for Blood names. For example, `pkg/my-tool/package.blood` declares `my_tool` with entry `my_tool.main`. Blood checks and tests new workspace members automatically. Run or build an additional CLI by its entry point.

```sh
mise exec -- blood run my_tool.main -- Ada
mise exec -- blood build my_tool.main -o dist/my-tool
```

If you publish another library, add its manifest name to `public_packages` in `bandage.toml`.

## Your own tasks

Add a line to the existing `[tasks]` section of `mise.toml`.

```toml
seed = "blood run hello_tools.seed.main"
```

This runs `pub fn main` of the namespace `hello_tools.seed`, for example in `pkg/hello-tools/seed/seed.blood`.

Longer scripts can go in `.mise/tasks/`. Template updates leave your tasks alone. A task in `mise.toml` takes precedence over a shared task of the same name in `.mise/config.toml`.

## Free disk space

Blood keeps its cache in `~/.cache/blood` and never removes a project's part of it, even after you delete the project.

| Command | Deletes |
| --- | --- |
| `mise run clean` | This project's cache, `dist/` and the old `.blood/` folder |
| `mise run clean-cache` | Caches of projects that no longer exist, and shared files above 5 GB |

Both are safe for your code. The next build is slower, and `blood test --failed` forgets earlier failures. Run them when no build is running. `mise prune` removes compiler versions no project uses.

## Releases

**Add `releases/v1.2.0.md` and merge it.** The file name is the version, and the text is the release notes:

```md
## Highlights
- **Export to CSV:** run `hello-tools --csv Ada` to get a header and one row.

## Breaking changes
- `greeting` returns `.None` for a blank name. Before, it returned an empty text.
```

Or tell your agent "prepare a release". It reads what changed since the last version, suggests the number, writes the file and opens the PR.

1. The PR check fails when the file is empty, its name is not like `v1.2.0.md`, or the version is not higher than the last one.
2. After the merge, the gate runs again. Then the version is tagged and published. With [`release_cli`](#publish-a-cli), your CLI is built and attached.
3. Merges without a new release file publish nothing.

- **Nothing is added to your text,** except the install command of a public CLI with downloads.
- **If a release fails,** nothing is published. Rerun the failed jobs, or merge a fix; that tries again.
- **To correct the text later,** edit the release on GitHub: **Releases** > pencil icon, or `gh release edit v1.2.0 --notes-file notes.md`.
- The version is only in the file name and the tag. Blood does not need one in `package.blood`, and shows `0.1.0` for a package without it.
- Branches must be named `main`, `master` or `trunk`. Forks do not release.

## Publish a CLI

By default a release publishes a version tag and notes. Downloads use the CLI selected for `mise run build`. To include downloads for the initial CLI, choose the systems before preparing the release.

```sh
uvx copier update                                                    # people: answer the questions
uvx copier update --defaults --data 'release_cli=[linux, macos]'     # agents
```

If you started with a library or want to publish a different CLI, specify the binary name too. For example, to publish `dist/my-tool` on Linux, run this after adding the CLI.

```sh
uvx copier update --defaults --data project_type=cli --data project_name=my-tool --data 'release_cli=[linux]'
```

This adds `install.sh` and the build jobs to `release.yml`. Review and merge it like any change. Copier saves the choices in `.copier-answers.yml`. Set `release_cli=[]` to remove downloads.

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
| Shared tasks and layout checks in `.mise/`, skills, `AGENTS.md`, `CLAUDE.md`, `.gitignore`, `release.yml`, `release.sh`, `install.sh` | Code, README, license, `workspace.blood`, `package.blood`, `mise.toml`, `bandage.toml`, `blood-lint.json`, `ci.yml` |

- To change one choice, pass it: `uvx copier update --defaults --data 'release_cli=[linux]'`. Don't edit `.copier-answers.yml` by hand.
- To adopt the tool versions, audit warnings and PR annotations in an existing project, copy the two tool pins from [mise.toml](template/mise.toml), merge the [Bandage rules](template/bandage.toml.jinja) into your own `[rules]` section, and copy the `Annotate new Bandage findings` step from [ci.yml](template/.github/workflows/ci.yml) if you want PR annotations. Run `mise install` and `mise run gate`.
- Updates come from the latest version of this template's `main`.
- `setup.sh` is only for the first time. In a project that already has `.copier-answers.yml`, it stops and points to `copier update`.

Copier preserves existing workspace members. If your project uses `pkg/**` and has isolated fixtures, narrow the pattern and list nested packages as shown in [workspace membership and tests](#workspace-membership-and-tests). Run `mise run layout` before the full gate.

### Adopt the shared tasks once

Older projects define the template tasks directly in `mise.toml`. Those definitions still win after an update. Once `.mise/config.toml` appears, compare the two files. Remove the old template tasks from `mise.toml`, keeping `[tools]`, your own tasks and any intentional overrides. Keep your own `dev` and `build` if they use a custom entry point.

If you still have an `apps/` directory, move its packages to `pkg/` and update workspace members and relative dependency paths. Run `mise tasks` and `mise run gate` before committing.

**From the release PR to release files:** after the update, close the open "Release" PR and add a release file when you want to publish. The `release:` labels, the variable `ENABLE_RELEASES` and the setting that lets Actions create pull requests are no longer used. To keep CLI downloads, choose [`release_cli`](#publish-a-cli).

## Test this template

```sh
bash tests/release.sh
bash tests/template.sh
```
