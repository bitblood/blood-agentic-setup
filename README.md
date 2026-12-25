# Blood Agentic Setup

A Blood project template with AI skills, testing, and release automation.

## Quick start

Use [mise](https://mise.jdx.dev/), [uvx](https://docs.astral.sh/uv/), Git,
Bash, Ruby 2.6+, curl, tar and either `shasum` or `sha256sum`. Native builds need Clang 16+.
The bootstrap supports macOS 15+ on Apple Silicon and Linux on x86-64-v3 or
arm64. The [Bandage binary](https://github.com/anveld-dev/bandage#quickstart)
requires glibc 2.34+ on Linux. Review [Blood platform requirements](https://github.com/anomalyco/blood/tree/v0.0.22#get-started)
for compiler and CPU details.

Run [setup.sh](https://github.com/bitblood/blood-agentic-setup/blob/HEAD/setup.sh)
from GitHub to create a CLI in a **new** directory. Replace `hello-tools` with
your project name.

```sh
curl -fsSL https://raw.githubusercontent.com/bitblood/blood-agentic-setup/HEAD/setup.sh | bash -s -- hello-tools
cd hello-tools

# Review mise.toml, .mise/ and the compiler checksums before trusting the project.
mise trust mise.toml
mise run setup
mise run gate
dist/hello-tools Ada
```

The CLI prints `Hello, Ada!`. The generator initializes Git on `trunk` and leaves
the files ready to review and commit. It never creates a remote or publishes
a release. Setup, updates and the local gate work without GitHub Actions.
To inspect the installer first, download it and run it with Bash.

```sh
curl -fsSL https://raw.githubusercontent.com/bitblood/blood-agentic-setup/HEAD/setup.sh -o setup.sh
less setup.sh
bash setup.sh hello-tools
```

For an existing project, run [the update tasks](#keep-projects-current).

## Choose a layout

Pass options after the destination. These examples use the downloaded script.

```sh
bash setup.sh small-lib --data project_type=library
bash setup.sh data-tools --data project_name=small-work --data project_type=library --data workspace=true
bash setup.sh hello-tools --data workspace=true
bash setup.sh another-cli --data distribute=true
```

| Answer | Default | Effect |
| --- | --- | --- |
| `project_name` | Destination name | Lowercase ASCII starting with a letter. Separate words with a hyphen or underscore. CLI packages and binaries use hyphens. Library names and namespaces use underscores |
| `project_type` | `cli` | CLI with explicit `.Env` and `.Stdio` capabilities, or a `library` with `caps: []` |
| `workspace` | `false` | With `true` the compiler pin moves to `workspace.blood`. Libraries start under `pkg/` and CLIs under `apps/` |
| `project_license` | `Apache-2.0` | Adds the [official license](https://www.apache.org/licenses/LICENSE-2.0.txt) at the root and in the workspace member. Set an empty value to supply a custom license |
| `distribute` | `false` | Attach CLI archives to enabled GitHub releases |
| `setup_repository` | Empty | Keep local workflows or specify a GitHub `owner/repo` to call shared workflows pinned to the template commit |

The installer and update tasks use the latest stable tag from
[bitblood/blood-agentic-setup](https://github.com/bitblood/blood-agentic-setup).
Before the repository has any tags, Copier follows the default branch and
records the commit. Renovate and shared workflow calls require published tags.
Use `--vcs-ref vX.Y.Z` to select a specific tag.
For interactive prompts in a tagged checkout, run
`template/.mise/copier copy "$PWD" ../another-project` and initialize Git in the destination.

## Organize a project

Put source and test files beside `package.blood`. In a standalone project that
means the repository root. A workspace starts with one member. Each additional
member gets its own manifest and shares the root lockfile. For example, a
workspace with both a CLI and a library could look like this.

```text
workspace.blood
package.lock
apps/hello-tools/
    package.blood
    main.blood
    main_tests.blood
pkg/small_work/
    package.blood
    greeting.blood
    greeting_tests.blood
```

Follow [Blood's naming guidance](https://github.com/anomalyco/blood/blob/v0.0.22/docs/lexicon.md).
Use `snake_case` for source files and internal directories. Keep a test in
the same directory and namespace as its implementation. Name a cross-component
scenario `checkout_integration_tests.blood`. A missing sidecar warns. An
unmatched unit test, a namespace mismatch or an inline test fails the gate.
Use `kebab-case` for Markdown files in `docs/` except `README.md`.

Run `mise run lint:structure` for a quick check. These Bitblood limits also
run in `mise run gate` locally and in CI.

| Scope | Warn above | Fail above |
| --- | ---: | ---: |
| Lines in each named function, including methods and test helpers | None | 150 |
| Lines in each authored Blood file, including tests | None | 1,500 |
| Non-test source files per directory, excluding manifests | 40 | 60 |

Function length counts every line from `fn` through the closing brace,
including the signature, comments and blank lines.

Split files by responsibility. Group related files before a directory gets
crowded. The [checker](template/.mise/tasks/lint/structure) skips hidden directories,
dependencies, vendor and generated trees. Generated files alongside authored
code can begin with `// @generated` or `// Code generated … DO NOT EDIT.`.

## Work with the compiler

The starter targets [Blood 0.0.22](https://github.com/anomalyco/blood/releases/tag/v0.0.22).
The native root manifest pins the version. Setup looks for a matching official
install under `~/.blood/toolchains/` and checks the recorded archive digest.
Otherwise it downloads the release archive, verifies its SHA-256 against
`.mise/blood.sha256` and installs it under the ignored `.blood/toolchains/`
with its matching standard library and compiler reference. It leaves the global
default alone. To supply an archive yourself, set `BLOOD_ARCHIVE` to the
tarball's absolute path before running setup. For an offline run, also set
`BLOOD_OFFLINE=1 SETUP_CHECK=0 MISE_OFFLINE=1` and make sure Bandage is
already installed through mise and dependencies are cached.

Online setup and `mise run setup:update` also fetch the complete
[official Blood skill](https://github.com/anomalyco/blood/tree/dev/skills/blood)
from `anomalyco/blood` on `dev`. Review and commit `.agents/skills/blood/` and
its generated `.claude/skills/blood/` entry in your project. The task prints
the upstream commit and leaves other skills alone. Offline setup and the
provided CI workflows keep the existing copy. So does online setup when the
download fails and a copy is already installed. The development branch can
lead the compiler, so use the pinned compiler to verify API details.

| Task | Use |
| --- | --- |
| `mise run setup` | Prepare Blood and Bandage, fetch locked dependencies and refresh the official skill |
| `mise run setup:doctor` | Check tool versions and locate the compiler reference |
| `mise run agent:skill` | Print the pinned compiler's bundled reference directory |
| `mise run agent:sync-skill` | Refresh only the official skill and Claude entry. Pass `-- --check` to compare with upstream without installing |
| `mise run blood -- guide std` | Read typed standard-library signatures offline |
| `mise run blood -- map --sig 'hello_tools.*'` | List symbols in the starter namespace |
| `mise run blood -- show --callers hello_tools.greeting` | Find callers using the compiler's index |
| `mise run test -- -k greeting -x` | Run the selected tests and stop on the first failure |
| `mise run check` and `mise run lint` | Check the project and apply the naming lexicon to owned code |
| `mise run lint:structure` | Check package layout, file names, test sidecars and size limits |
| `mise run bandage` | Find dead code, unused dependencies, cycles, repeated code and complex functions |
| `mise run gate` | Check code and changesets, lint, report complex functions and run the complete suite. CLI projects also produce a development binary |
| `mise run build` | Build an optimized CLI executable at `dist/<cli-name>` |
| `mise run release:preview` | Check package metadata and read pending notes with Ruby 2.6+ |

The local daemon starts when `check` or `build` needs it. Use
`mise run agent:start`, `mise run agent:status` and `mise run agent:stop`
for explicit control. CI uses standalone processes. Set `BLOOD_DAEMON=0`
for the same behavior locally. A global `BLOOD_TOOLCHAIN` override can
conflict with the project pin. Extra `BLOOD_*` variables may also disable the daemon.

## Check a change with Bandage

New projects start with [Bandage 0.1.0](https://github.com/anveld-dev/bandage/releases/tag/v0.1.0).
Mise uses the project's version and platform checksums in `mise.toml`.
Owners [choose when to upgrade](docs/automation.md#project-owned-tools).
Try these commands in the CLI from the quick start.

```sh
mise run bandage
mise run bandage -- trace hello_tools.greeting
mise run bandage -- audit --base HEAD
```

The trace shows that `hello_tools.main` reaches the greeting function.
The audit needs a first commit. Use `HEAD` for uncommitted changes or the
target branch for a PR. CI annotates new or worsened findings on pull
requests. Errors fail that check and warnings stay visible. The local
`gate` runs only the complexity scan from Bandage.

Run `mise run bandage -- complexity` to check branching and nesting.
New projects warn when a function's cognitive complexity exceeds 50. Owners
can change `max` under `[complexity]` in `bandage.toml`.

Edit `bandage.toml` to describe your package boundaries. Library projects
list their manifest name in `public_packages` so clients outside the
workspace count. Copier preserves existing configuration on upgrades.
See [the Bandage skill](template/.agents/skills/bb-bandage/SKILL.md) for
choosing a scan and verifying findings.

## Why these defaults

- The [upstream example](https://github.com/anomalyco/blood/blob/v0.0.22/skills/blood/examples/hello.blood)
  separates greeting logic from output. This starter makes invalid input explicit and
  tests the real CLI entry point with `std.sys.Env.Test` and `std.sys.Stdio.Capture`.
- Follow the [testing guide](https://github.com/anomalyco/blood/blob/v0.0.22/docs/guide/testing.md)
  for sibling `*_tests.blood` files, deterministic providers, seeded tests and replay.
  Target tests while editing. Run the full gate before handoff because selected tests
  may miss untested code.
- [Package permissions](https://github.com/anomalyco/blood/blob/v0.0.22/docs/guide/packages.md)
  start small. Review every added capability, transitive grant and lockfile change.
- Twelve [Bitblood skills](docs/agent-skills.md) cover project workflows.
  Copier manages the `bb-*` skills. Mise installs `blood` directly from upstream.
  Both agent directories use regular files for portable Git imports.
- Blood is pre-alpha with breaking changes before 1.0. Its cryptography and TLS
  packages are unaudited and unsuitable for production. See the [upstream warning](https://github.com/anomalyco/blood/blob/v0.0.22/README.md).

## Use a tagged library

Blood consumes Git tags directly. In the **consuming** project, run `pkg add`
or `pkg remove` in the directory containing the intended `package.blood`.
For a workspace, first enter the member, for example `cd apps/hello-tools`
or `cd pkg/small_work`. The mise wrapper preserves
that directory for package commands. Keep `package.lock` at the workspace root.
Replace the example repository URLs with real locations.

```sh
mise run blood -- pkg add https://github.com/your-org/small-lib.git --tag v0.1.0 --name small_lib
mise run blood -- pkg add https://github.com/your-org/data-tools.git --tag v0.1.0 --name small_work --path pkg/small_work
mise run blood -- pkg fetch
mise run blood -- show --sig small_lib.greeting small_work.greeting
```

Use `--name` for the manifest's exact name. A hyphenated repository or a different
repository name cannot identify the package reliably. `--path` identifies a member
inside the **dependency's** repository. Save this example as
`greeting_integration_tests.blood` beside the consuming manifest. Replace
`sample_app` with that package's namespace.

```blood
namespace sample_app

test "tagged root and workspace libraries" {
    assert small_lib.greeting("Ada") == .Some("Hello, Ada!")
    assert small_work.greeting("Jože") == .Some("Hello, Jože!")
}
```

`pkg add` records the dependency in `package.blood`. Commit the reviewed
`package.lock` as well. It fixes the tag to a commit and content hash.
To adopt a newer tag, change the dependency's `.Git` tag in the consumer manifest,
run `mise run blood -- pkg lock` and inspect the lockfile diff before the gate.
Keep symbolic links out of the Git tree. Blood 0.0.22 rejects them when exporting
packages, including links inside otherwise unrelated agent folders.

## Keep projects current

Commit `.copier-answers.yml`. It records the template source, Git revision and
project choices. From a clean project checkout, use these commands to check
for and apply the latest template changes to skills, mise tasks and workflows.

```sh
mise run setup:check
mise run setup:update
git status --short
git diff
```

The default source is `https://github.com/bitblood/blood-agentic-setup.git`.
To choose a specific tag, run `mise run setup:update -- vX.Y.Z`.

After the first project commit, `mise run setup` checks for a template release
at most once per UTC day. CI skips that lookup. Set `SETUP_CHECK=0` to skip it
locally. The explicit check always contacts the configured source.

`setup:update` requires a clean working tree. Only update from a source you
trust. It applies the new template, checks for conflicts, runs setup and
executes the verification gate. Review `git status` and `git diff` before
committing. If Copier reports a conflict, resolve it and rerun setup and gate.

### What updates change

| Owner | Files and behavior |
| --- | --- |
| Project | Source, tests, `README.md`, licenses, changelog, release version, package and workspace manifests, and `package.lock` |
| Project | `mise.toml`, `.mise/blood.sha256`, `bandage.toml`, `blood-lint.json`, `.gitattributes`, `renovate.json` and the [PR](template/.github/PULL_REQUEST_TEMPLATE.md) and [issue templates](template/.github/ISSUE_TEMPLATE) |
| Bitblood | Shared file tasks in `.mise/tasks/`, setup helpers, `bb-*` skills, CI and release workflows and scripts |
| Shared | Keep project notes outside the managed sections of `AGENTS.md` and `.gitignore`. Review the three-way merge during updates. |
| Blood upstream | Online setup refreshes the official skill from `dev` independently of the compiler version. |

Copier preserves existing project files even when their contents still match
the original defaults. Setup can install missing tools at the project's
pinned versions. Owners [upgrade Blood and Bandage separately](docs/automation.md#project-owned-tools).
Files you delete from the starter stay deleted during updates.

## Share across repositories

By default projects commit local workflow files. To call the shared workflows
in the Bitblood repository, pass its GitHub name during generation.

```sh
bash setup.sh team-tool --data setup_repository=bitblood/blood-agentic-setup
```

Use Git credentials configured outside the source URL. The generated workflow
caller pins the Git revision used by Copier. With Renovate enabled, the
[Copier rule](docs/automation.md#ci-and-distribution-of-shared-changes) groups
template changes into a single PR for review on Mondays (UTC).

Set `BLOOD_SETUP_SOURCE` to an HTTPS Git URL to use a fork. For local testing,
`BLOOD_SETUP_SOURCE="$PWD" ./setup.sh ../test-app` uses the latest stable tag
from this checkout and records its absolute path. Local paths disable the
Renovate rule because hosted runners cannot fetch them.

Releases start disabled. The release workflow targets the generated package,
including in a workspace.

## Choose a version on the release PR

Feature and fix PRs add [changesets](template/.changesets/README.md) with a type,
a breaking-change flag and a user-facing note. `mise run release:preview`
groups the pending notes without suggesting a version. On GitHub, the release
PR links the authors and co-authors GitHub can identify beside each note.
The same credits appear in the changelog and published release.

Set `ENABLE_RELEASES=true` to maintain a rolling **Release** PR. Require the
`release-selection` status and Blood checks in GitHub branch rules before merging.
The PR stays versionless until a maintainer selects exactly one label,
`release:patch`, `release:minor` or `release:major`. New changes preserve
the selection. Changing the label recomputes from the latest published
stable tag. Removing it restores the unversioned notes. Merging the selected
PR triggers verification, then a GitHub Release with the matching package tag.
See [release setup](docs/automation.md#release-pr) for the full flow.

## Test this template

Run these checks before tagging a new template release. The integration suite
also needs jq and actionlint. It creates disposable Git tags for update tests.

```sh
bash tests/skills.sh
bash tests/structure.sh
mise exec github:rhysd/actionlint@1.7.12 -- bash tests/template.sh
bash tests/consumer.sh
```

The consumer check generates two libraries and imports them into a standalone app
and a workspace member. It tags disposable local Git repositories, exercises
package addition and removal, checks both public APIs and replays the lockfiles
offline. No remote writes are involved. Use stable tags such as `v0.1.0` for
template releases and keep existing tags immutable.

To preview uncommitted changes, run the tests above or render a throwaway copy
with `template/.mise/copier copy --defaults --vcs-ref HEAD "$PWD" ../preview`.
An uncommitted preview can record a temporary Git revision. Use a tagged commit
for projects that need template upgrades or shared workflows.
