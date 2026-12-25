# Blood Agentic Setup

Generate a Blood CLI or library in its own Git repository. The starter includes
a working implementation, focused tests, twelve agent skills and one verification
command for local work and CI. A project can be a single package or a workspace.

## Quick start

Use [mise](https://mise.jdx.dev/), [uvx](https://docs.astral.sh/uv/), Git,
Bash, curl, tar and either `shasum` or `sha256sum`. Native builds need Clang 16+.
The bootstrap supports macOS 15+ on Apple Silicon and Linux on x86-64-v3 or
arm64 with glibc 2.27+. Review [upstream platform requirements](https://github.com/anomalyco/blood/tree/v0.0.22#get-started)
for compiler and CPU details.

From this template checkout, choose a **new** destination.

```sh
./setup.sh ../hello-tools
cd ../hello-tools

# Review mise.toml, .mise/ and the compiler checksums before trusting the project.
mise trust mise.toml
mise run setup
mise run gate
dist/hello-tools Ada
```

The CLI prints `Hello, Ada!`. The generator initializes Git on `trunk` and leaves
the files ready to review and commit. It never creates a remote or publishes
a release. Only generation and template updates need uvx.

## Choose a layout

```sh
./setup.sh ../small-lib --data project_type=library
./setup.sh ../data-tools --data project_name=small-work --data project_type=library --data workspace=true
./setup.sh ../another-cli --data distribute=true
```

| Answer | Default | Effect |
| --- | --- | --- |
| `project_name` | Destination name | Lowercase ASCII, starting with a letter. Hyphens become underscores in the Blood package name and namespace |
| `project_type` | `cli` | CLI with explicit `.Env` and `.Stdio` capabilities, or a `library` with `caps: []` |
| `workspace` | `false` | With `true` the package lives in `pkg/<project_name>/` and the compiler pin moves to `workspace.blood` |
| `project_license` | `Apache-2.0` | Adds the [official license](https://www.apache.org/licenses/LICENSE-2.0.txt) at the root and in the workspace member. Set an empty value to supply a custom license |
| `distribute` | `false` | Attach CLI archives to enabled GitHub releases |
| `setup_repository` | Empty | Keep local workflows or specify a GitHub `owner/repo` to call shared workflows pinned to the template commit |

For local Git checkouts, `setup.sh` renders the latest stable tag and ignores
uncommitted template edits. Fetch tags if none are available. Use
`--vcs-ref vX.Y.Z` to select a specific tagged template revision.
For interactive prompts in a tagged checkout, run
`template/.mise/copier copy "$PWD" ../another-project` and initialize Git in the destination.

## Work with the compiler

The starter targets [Blood 0.0.22](https://github.com/anomalyco/blood/releases/tag/v0.0.22).
The native root manifest pins the version. Setup looks for a matching official
install under `~/.blood/toolchains/` and checks the recorded archive digest.
Otherwise it downloads the release archive, verifies its SHA-256 against
`.mise/blood.sha256` and installs it under the ignored `.blood/toolchains/`
with its matching standard library and official skill. It leaves the global
default alone. To supply an archive yourself, set `BLOOD_ARCHIVE` to the
tarball's absolute path before running setup. For an offline run, also set
`BLOOD_OFFLINE=1 SETUP_CHECK=0` and make sure dependencies are cached.

| Task | Use |
| --- | --- |
| `mise run setup` | Prepare the compiler and fetch locked dependencies |
| `mise run setup:doctor` | Check tool versions and locate the matching skill |
| `mise run blood -- guide std` | Read typed standard-library signatures offline |
| `mise run blood -- map --sig src/` | List symbols. Use `pkg/` in a workspace |
| `mise run blood -- show --callers hello_tools.greeting` | Find callers using the compiler's index |
| `mise run test -- -k greeting -x` | Run the selected tests and stop on the first failure |
| `mise run check` and `mise run lint` | Check the project and apply the naming lexicon to owned code |
| `mise run gate` | Check, lint and run the complete suite. CLI projects also produce a development binary |
| `mise run build` | Build an optimized CLI executable at `dist/<project_name>` |
| `mise run release:preview` | Check package metadata and read pending notes with Ruby 2.6+ |
| `mise run contributors:update` | Refresh [contributor credits](docs/contributors.md) with Git and Ruby |

The local daemon starts when `check` or `build` needs it. Use
`mise run agent:start`, `mise run agent:status` and `mise run agent:stop`
for explicit control. CI uses standalone processes. Set `BLOOD_DAEMON=0`
for the same behavior locally. A global `BLOOD_TOOLCHAIN` override can
conflict with the project pin. Extra `BLOOD_*` variables may also disable the daemon.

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
- [Agent skills](docs/agent-skills.md) and project instructions are tracked. Run
  `mise run agent:skill` to find the compiler's own `SKILL.md`, references, signatures
  and examples. The generated skill set uses regular files for portable Git imports.
- Blood is pre-alpha with breaking changes before 1.0. Its cryptography and TLS
  packages are unaudited and unsuitable for production. See the [upstream warning](https://github.com/anomalyco/blood/blob/v0.0.22/README.md).

## Use a tagged library

Blood consumes Git tags directly. In the **consuming** project, run `pkg add`
or `pkg remove` in the directory containing the intended `package.blood`.
For a workspace, first run `cd pkg/<consumer-name>`. The mise wrapper preserves
that directory for package commands. Keep `package.lock` at the workspace root.
Replace the example repository URLs with real locations.

```sh
mise run blood -- pkg add https://github.com/your-org/small-lib.git --tag v0.1.0 --name small_lib
mise run blood -- pkg add https://github.com/your-org/data-tools.git --tag v0.1.0 --name small_work --path pkg/small-work
mise run blood -- pkg fetch
mise run blood -- show --sig small_lib.greeting small_work.greeting
```

Use `--name` for the manifest's exact name. A hyphenated repository or a different
repository name cannot identify the package reliably. `--path` identifies a member
inside the **dependency's** repository. A consuming test can call either package directly.

```blood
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

Copier records the source, Git release and selected answers in `.copier-answers.yml`.
Commit this file. Local generation records the absolute path of this checkout.
Keep it available or choose a portable Git URL before generation.

```sh
mise run setup:check
mise run setup:update
# Or choose a specific newer release.
mise run setup:update -- v1.2.0
```

After the first project commit, `mise run setup` checks for a template release
at most once per UTC day. CI skips that lookup. Set `SETUP_CHECK=0` to skip it
locally. The explicit check always contacts the configured source.

`setup:update` requires a clean working tree. Only update from a source you
trust. It applies the new template, checks for conflicts, runs setup and
executes the verification gate. Review `git status` and `git diff` before
committing. If Copier reports a conflict, resolve it and rerun setup and gate.

- Source files, tests, lockfiles, licenses, README, contributor credits and
  release history are scaffolded once.
- Managed comments in `AGENTS.md` and `.gitignore` identify shared sections.
  Keep local rules outside them. Copier uses a three-way merge for shared files,
  including the Blood manifests, and reports overlapping changes.
- Review compiler upgrades separately from package releases. Match the root
  toolchain pin, `.mise/blood.sha256` and skill guidance to the new release.
  Read the release's migration notes and API diff. For `.Blood` dependencies,
  inspect `mise run blood -- pkg update --dry-run` and deliberately refresh the lock.

## Share across repositories

Once the template is hosted, generate projects with a matching Git URL and
workflow repository. Replace the illustrative coordinates below.

```sh
BLOOD_SETUP_SOURCE=https://github.com/your-org/blood-agentic-setup.git \
  ./setup.sh ../team-tool --data setup_repository=your-org/blood-agentic-setup
```

Use Git credentials configured outside the source URL. The generated workflow
caller pins the Git revision used by Copier. Enable Renovate on the consumer
repositories for reviewable template upgrades. Hosted runners need a reachable
source. A path on one developer's machine only works for local upgrades.

Releases and contributor PRs start disabled. To enable credit updates, set
`ENABLE_CONTRIBUTORS=true` as a GitHub repository variable and allow GitHub Actions
to create pull requests. Follow the [automation guide](docs/automation.md)
and [contributors guide](docs/contributors.md) to enable either independently.
The release workflow targets the generated package, including in a workspace.

## Choose a version on the release PR

Feature and fix PRs add [changesets](template/.changesets/README.md) with a type,
a breaking-change flag and a user-facing note. `mise run release:preview`
groups the pending notes without suggesting a version.

Set `ENABLE_RELEASES=true` to maintain a rolling **Release** PR. Require the
`release-selection` status and Blood checks in GitHub branch rules before merging.
The PR stays versionless until a maintainer selects exactly one label,
`release:patch`, `release:minor` or `release:major`. New changes preserve
the selection. Changing the label recomputes from the latest published
stable tag. Removing it restores the unversioned notes. Merging the selected
PR triggers verification, then a GitHub Release with the matching package tag.
See [release setup and migration](docs/automation.md#release-pr) for the full flow.

## Test this template

Run these checks before tagging a new template release. The integration suite
also needs jq, Ruby 2.6+ and actionlint.

```sh
bash tests/skills.sh
bash tests/contributors.sh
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
