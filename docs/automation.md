# Checks, upgrades and releases

A Blood library is consumed from a Git commit. The release tag identifies
that commit. The GitHub Release adds notes and optional files. Keep published
tags immutable and issue a new version for corrections.

## What other projects do

- [Blood's package guide](https://github.com/anomalyco/blood/blob/v0.0.22/docs/guide/packages.md)
  documents Git tags and paths. The compiler maintainers also [review API
  differences, migration notes and archives](https://github.com/anomalyco/blood/blob/v0.0.22/docs/releasing.md)
  before publishing. The compiler itself and individual apps have different
  release processes.
- [Google's Release Please action](https://github.com/googleapis/release-please-action/blob/main/.github/workflows/release-please.yaml)
  uses its own automation. Its [changelog](https://github.com/googleapis/release-please-action/blob/main/CHANGELOG.md)
  records versions and changes. The workflow below uses the same release PR
  model and a Blood manifest updater.
- [Release-plz](https://release-plz.dev/docs/config#the-release_always-field)
  offers a similar approach for Cargo projects. The Blood template follows
  Git distribution and has no registry publishing step.

## CI and distribution of shared changes

Pull requests, pushes to the default branch and manual checks run the Blood
gate on Ubuntu. The job has read-only access. It verifies the selected compiler
archive, release metadata and tracked files. Project changes should include any
required lockfile update. Require the check on the protected default branch
and review edits to CI and its scripts.

Choose the workflow source when generating a project.

| Choice | Behavior |
| --- | --- |
| Leave `setup_repository` blank | Each consumer has a local copy of the reusable workflows. CI is independent of the setup repository. |
| Set `setup_repository=owner/blood-agentic-setup` | Each caller references the selected template's full Git commit. The workflow host must [allow access](https://docs.github.com/en/actions/reference/workflows-and-actions/reusing-workflow-configurations). |

Use the same Git repository for the workflow host and the template source.
Commit `.copier-answers.yml`, executable tasks and regular skill files. Keep
template tags immutable and separate from the product's tags.

- For manual upgrades, run `mise run setup:check`, then `mise run setup:update`
  or request a particular release with `mise run setup:update -- v1.2.0`.
  Resolve any conflicts, review the whole diff and rerun the gate.
- For automatic PRs, generate from a reachable Git URL and enable
  [Renovate's Copier manager](https://docs.renovatebot.com/modules/manager/copier/)
  on each consumer. Grant the bot read access to the template and permission
  to update workflows. It proposes a reviewed change including the new caller
  pins. Automatic merge is off. Local absolute paths disable this manager.
  Start with one project before rolling an update out across the rest.
- Upgrade the compiler as a separate review. Check the [official release](https://github.com/anomalyco/blood/releases)
  and its `SHA256SUMS.txt`, migration guide and API differences. Keep the
  toolchain pin in the root manifest, checksums and compiler-specific guidance
  together. Recheck `.Blood` dependencies and capability ceilings.

## Changelog and version policy

One release stream covers the starter package, at the root or in its workspace
directory. The repository tag captures the entire Git tree. Decide how to
version additional independently released members before adding them to the
release configuration.

Use Conventional Commit subjects on the default branch. For squash merges
choose a PR title that describes the user-visible change. State what breaks
and how to migrate in a `BREAKING CHANGE:` footer.

| Commits since the previous tag | During 0.x | From 1.0 |
| --- | --- | --- |
| `fix:` or `perf:` | Patch | Patch |
| `feat:` | Patch | Minor |
| A breaking change such as `feat!:` | Minor | Major |
| Only `chore(contributors):` updates | No release PR | No release PR |

The first proposed release is `v0.1.0`. The starter's `package.blood` and
`version.txt` start at `0.1.0`. The zero in `.release-please-manifest.json`
means that no version has shipped. Release Please creates `CHANGELOG.md` on
the first release PR. Each later PR updates the changelog and all three version
records together. Its [generic updater](https://github.com/googleapis/release-please/blob/main/docs/customizing.md#updating-arbitrary-files)
recognizes the trailing `// x-release-please-version` comment. Keep it on
the version line only. The compiler pin, permissions and dependency lock
are independent of this version.

A local preview needs Git history, tags and jq. Run `mise run release:preview`
to check the records and see candidate commits. Release Please computes the
actual version and notes from GitHub history. For a planned 1.0 launch,
review the explicit [Release-As override](https://github.com/googleapis/release-please#how-do-i-change-the-version-number)
in a dedicated commit.

## Enable the review and publication workflow

1. Allow GitHub Actions to create pull requests. Protect the default branch
   and require review. Set the repository Actions variable `ENABLE_RELEASES`
   to `true`. Leave it unset for local development or manual releases.
2. On each verified default-branch push, Release Please looks for a merged
   release PR and prepares or refreshes the next PR when needed.
   [GitHub requires approval](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow)
   to run checks on PRs opened or updated by `GITHUB_TOKEN`. A scoped GitHub
   App installation token is an option if the team needs hands-free checks.
   The built-in token also suppresses follow-on tag workflows. This workflow
   completes the release within the same run.
3. Review the version, migration guidance, compiler compatibility, dependency
   pins, permission changes and any altered data formats. The `blood-release`
   skill can help compare the actual diff with the notes. Release Please reads
   GitHub release notes from the PR body. Keep that body consistent with the
   reviewed `CHANGELOG.md` and retain the generated release metadata.
4. Merge the reviewed release PR. The next verified push stages a draft.
   A separate read-only job checks out its exact commit and validates the
   proposed tag, manifest, changelog and gate. For `distribute=true` it
   builds native Linux x86-64 and Apple Silicon macOS archives for the starter
   CLI. The publication job verifies the draft and target, checks for tag
   collisions, attaches any archives and `SHA256SUMS.txt`, publishes the
   draft and checks the final tag's commit. The release notes include the
   tested Blood version and an installation command for libraries.
5. On a failed verification, inspect the draft before starting another
   release. Rerun failed jobs for a transient failure. For code changes,
   resolve the draft and release labels with a maintainer before proposing a
   corrected release. Never move a published tag to another commit.

Use `ENABLE_CONTRIBUTORS=true` separately to propose [credit updates](contributors.md).
Contributor PRs touch only `CONTRIBUTORS.md`. The conventional
`chore(contributors):` subject keeps that bookkeeping out of release notes.

## Install from a specific release

For a hypothetical repository `team/data-tools` containing a workspace
member called `small_work` in `pkg/small-work`, the released tag is enough.
Run these commands in the consuming package's directory. When the consumer
is a workspace, first change into the member that will use the dependency.

```sh
mise run blood -- pkg add github:team/data-tools@v0.1.0 --name small_work --path pkg/small-work
mise run blood -- pkg fetch
mise run gate
```

For a root library leave out `--path`. Match `--name` to the Blood package
name even when the repository has a different spelling. Review the consumer's
manifest and `package.lock` together. The lock records the selected commit and
content hash. Verify a new version in the consuming project before merging.
The [consumer test](../tests/consumer.sh) exercises root and workspace libraries
with real local Git tags and an offline lock replay.

## Verify the automation locally

From the setup repository, run the following with Bash, Git, Clang, Ruby, jq,
mise, uvx and Node.js with npm. Node is only needed for the optional test of
the exact Release Please engine. CI enables that test.

```sh
CHECK_RELEASE_ENGINE=1 mise exec github:rhysd/actionlint@1.7.12 -- bash tests/template.sh
bash tests/consumer.sh
```

The suite renders both project types and layouts, checks GitHub workflows,
runs compiler examples, packages a native CLI and exercises upgrades and
conflicts. The release tests simulate GitHub's read APIs and publication
commands locally. They never create a remote resource. A hosted run remains
necessary to verify repository permissions and runner availability.
