# Blood Agentic Setup

A small template for Blood projects: tests, one check command, skills for any coding agent, and releases from a labeled PR.

## Set up with a coding agent

Give your agent this message:

> Set up a new Blood project by following "Set up a repository" in https://github.com/bitblood/blood-agentic-setup/blob/trunk/README.md. Ask me the questions in step 1 first.

## Set up a repository

Do the steps in order. Each ends with a check; stop and fix a failed check before you go on.

**For agents:** run the commands yourself. Ask before you make anything public, install software or change organization settings. Steps marked **Owner** need a person in the browser. Never print tokens.

### 1. Choose

| Question | Default |
| --- | --- |
| Project name: lowercase words with hyphens, such as `hello-tools` | None, ask |
| Command-line app (`cli`) or `library`? | `cli` |
| Several packages in one repository (`workspace`)? | `false` |
| License: `Apache-2.0`, or empty to add your own | `Apache-2.0` |
| GitHub owner, a user or an organization | None, ask |
| Private or public? On GitHub's free plan, branch rules work only for public repositories | `private` |
| Automatic releases from a labeled PR? | Yes |

### 2. Install the tools

You need [Git](https://git-scm.com/), [mise](https://mise.jdx.dev/getting-started.html), [uv](https://docs.astral.sh/uv/getting-started/installation/), Clang 16+ and, for the commands below, the [GitHub CLI](https://cli.github.com/). mise installs Blood and Bandage later. This works on Linux and on Macs with Apple Silicon.

```sh
git --version && mise --version && uvx --version && clang --version && gh auth status
```

**Check:** every command works and `gh` is logged in. If not, run `gh auth login`.

### 3. Create the project

The folder must not exist yet. Leave out options that keep their default.

```sh
curl -fsSL https://raw.githubusercontent.com/bitblood/blood-agentic-setup/trunk/setup.sh |
  bash -s -- hello-tools --data project_type=cli --data workspace=false --data project_license=Apache-2.0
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

Skip this step if you don't want automatic releases.

1. **Owner, only for an organization:** open `https://github.com/organizations/YOUR-ORG/settings/actions`. Under "Workflow permissions", turn on **Allow GitHub Actions to create and approve pull requests** and save. This allows every repository in the organization to use it.
2. Turn on the same setting for this repository, then turn on releases:

```sh
gh api -X PUT "repos/$REPO/actions/permissions/workflow" \
  -f default_workflow_permissions=read -F can_approve_pull_request_reviews=true
gh variable set ENABLE_RELEASES --body true -R "$REPO"
```

**Check:** both commands work. An error with "organization does not allow" means the owner has not done part 1 yet.

### 6. Push

```sh
git push -u origin trunk
gh run list -R "$REPO"
```

**Check:** after about a minute, the CI run succeeds. With releases on, `gh pr list -R "$REPO"` also shows "Release: choose a version". Leave that PR open until you want to release.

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

**Check:** `gh api "repos/$REPO/rules/branches/trunk" --jq '.[].type'` lists `pull_request` and `required_status_checks`. An error about upgrading means the free plan does not support this for a private repository. The project still works, but nothing stops a merge with a failed check.

### GitHub settings at a glance

The same settings in the browser, for anyone who prefers clicking:

| Setting | Where | Value |
| --- | --- | --- |
| Actions may create PRs | Organization, then repository: Settings > Actions > General > Workflow permissions | On. Keep "Read repository contents" selected |
| Releases | Repository: Settings > Secrets and variables > Actions > Variables | `ENABLE_RELEASES` = `true` |
| Branch protection | Repository: Settings > Rules > Rulesets > New branch ruleset | Active, on the default branch: require a pull request, and require the status check `gate` |

No secrets or tokens are needed. The release labels are created automatically.

### Next

Replace the greeting example with your own code, and describe the project in `README.md` and under "Project notes" in `AGENTS.md`. Everyone who clones the repository runs `mise trust` and `mise run setup` once.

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

Turn them on in [step 5](#5-allow-releases).

1. After each merge, the release PR lists the merged PRs and their authors since the last version. Work pushed without a PR is not listed.
2. A maintainer adds one label: `release:patch`, `release:minor` or `release:major`. The PR title shows the new version. New merges keep the label.
3. Merge once `gate` is green. The gate runs again and the version is tagged and published. CLIs include Linux builds for amd64 and arm64.

Without the branch rule from [step 7](#7-protect-the-branch), merging without a label publishes nothing. Branches must be named `main`, `master` or `trunk`.

## Update a project

Commit your work, then run `uvx copier update --defaults` in the project. It fetches the latest version of this template's `trunk`. It updates the skills, workflows, `AGENTS.md` and `.gitignore` and keeps your additions to them. If you both changed the same lines, Git shows a conflict.

Updates never touch code, README, license, manifests, `mise.toml`, `bandage.toml` or `blood-lint.json`. Change tool versions yourself in `mise.toml`.

## Test this template

```sh
bash tests/release.sh
bash tests/template.sh
```
