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
- [Changesets](https://github.com/changesets/changesets) records each
  user-facing change alongside its implementation. This template keeps
  version decisions on the release PR so maintainers can review the whole batch.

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

## Release PR

One release stream covers the starter package, at the root or in its workspace
directory. Its Git tag captures the entire repository. Additional independently
versioned members need separate release configuration.

### Write the note in a feature or fix PR

Add one Markdown file per user-facing change, such as `.changesets/better-help.md`.

```markdown
---
type: feature
breaking: false
---

Show a usage example when the caller requests help.
```

[The format](../template/.changesets/README.md) allows a type and breaking flag.
Include migration instructions for a breaking change. No fragment chooses a
version. Grouping and version selection are independent. Internal refactors
can omit a changeset.

Use Ruby 2.6+ and `mise run release:preview` to read the notes without editing
the project. `mise run release:preview -- --check` validates the files and
package metadata. CI runs this check on pull requests, then checks the code.

### How author links work

The local preview stays offline. The hosted **Release** PR adds links to
GitHub accounts beside each entry, for example

- Show a usage example when the caller requests help. — [@ana](https://github.com/ana), [@leo](https://github.com/leo)

The bot looks up the change that first added the changeset. For a PR with
one note it credits the authors and co-authors GitHub associates with the
PR's non-merge commits. For a PR with several notes it uses each note's
introducing commit when that commit can be identified. Direct commits use
their own linked accounts. A later edit to the note does not transfer credit.

The workflow omits bot accounts and never derives a username from a name or
email. A missing or ambiguous association can leave a note without links.
Review the links on the release PR. The published release uses the reviewed
changelog, so a second lookup cannot change the credits after merge.

### Set up GitHub

1. Allow GitHub Actions to create pull requests. Set the repository or
   organization Actions variable `ENABLE_RELEASES` to `true`. Keep it unset
   for local projects. The workflow manages the branch `release/next` and
   creates the three labels. Allow Actions to update that branch and create
   tags and releases. The bot needs to replace its own commit on `release/next`
   when the selected label or default branch changes. Keep that branch free
   of manual edits and rules preventing the bot from updating it. Review
   automation scripts on the default branch.
2. On the default branch, [require pull requests and passing checks](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches),
   including the commit status `release-selection` and Blood CI
   (`checks / verify`). Require the branch to be up to date before merging.
   Without branch protection GitHub can allow an early merge. The publication
   job independently rejects an invalid release. Allow the status to run once
   before adding it to the required checks. Remove that requirement before
   disabling automation.
3. [GitHub can require approval](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow)
   to run CI on PRs opened or updated by `GITHUB_TOKEN`. Approve the latest
   run if prompted. The selection check posts directly on the generated
   commit. Manual dispatch of **Release selection** refreshes the PR from the
   default branch. Manual runs cannot publish.

### Select the version and release

- A default-branch push with pending changesets creates or updates one
  **Release** PR. Its `CHANGELOG.md` initially has an **Unreleased** section.
  Keep corrections in the source changesets on the default branch. The bot
  rebuilds its managed branch on each refresh.
- A human maintainer with repository write, maintain or admin access selects one label on
  that PR. `release:patch`, `release:minor` and `release:major` increment
  the matching component of the highest stable `vX.Y.Z` tag reachable on
  the default branch. The first release starts from `0.0.0`, independent
  of the starter manifest's placeholder. Nobody needs to edit version files.
  The bot checks the label event and the maintainer's current permission.
  A read-only or triage user and a bot cannot authorize a release. If verification
  fails, a maintainer can remove and reapply the label before merging.
- Removing the label or applying conflicting labels restores the unversioned
  draft and blocks the required status. New changes preserve a valid selection.
  A new choice always starts from the published baseline. Review the refreshed
  PR, particularly breaking changes, data formats, compiler compatibility,
  dependency pins and permission changes. The selected PR consumes the
  changesets and records the same version in the changelog, `version.txt`
  and the starter's `package.blood`. Compiler pins and `package.lock` stay intact.
- Merge the checked release PR. After the default-branch gate passes, the
  publication job checks the exact merge, branch, selection and generated
  files against the preceding commit. An ordinary merge cannot publish.
  The selected release runs the Blood gate again on the verified SHA.
  With `distribute=true` both Linux x86-64 and Apple Silicon macOS archives
  must build. Only then does the workflow [create the release](https://cli.github.com/manual/gh_release_create)
  at that SHA, with reviewed notes, compiler version, library installation
  instructions where applicable, and binary checksums where applicable.
- For a transient failure inspect existing releases and tags before rerunning
  the failed job on the same commit. If GitHub has not associated the merge
  with its PR yet, the job retries briefly. If the association remains missing,
  confirm the merge and rerun the original Blood CI workflow for its SHA.
  Starting a new manual check cannot publish. Resolve any draft or occupied tag with a
  maintainer. Never move a published tag. Each new release needs a fresh choice.

### Overlapping merges and label changes

GitHub [may replace pending refreshes](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency).
Each refresh reads the latest default branch and the current labels. The
publication workflow runs separately for each push SHA. A feature push while
a release is building cannot cancel that release or add new code to its tag.

A new **Release** PR can collect notes during publication. If a maintainer
labels it before the previous tag exists, `release-selection` blocks the
new version. After verifying the published tag points to the merged SHA,
the workflow [dispatches a refresh](https://docs.github.com/en/rest/repos/repos#create-a-repository-dispatch-event)
using its existing contents permission. The next PR then uses the published
version as its baseline. If the dispatch fails, the release stays published
and the job reports a warning. Run **Release selection** on the default branch
or remove and reapply the label on the next PR. Avoid rerunning publication
for a tag that already exists.

### Upgrade from the original template

Upgrading from v0.1.0 or v0.2.0 retires the standalone contributor list task
and workflow. `mise run setup:update` removes the original boilerplate and
recognizable generated lists when Ruby is available. It keeps customized
acknowledgements or uncertain matches intact for manual review. A direct
Copier update leaves an existing list in place. Keep any handwritten thanks
and remove obsolete task links from your project-owned README. Existing
changelogs are preserved. Future releases credit authors beside their notes.

Before switching, finish or close any open Release Please PR and check existing
tags. Carry pending user-facing notes into changesets explicitly. A clean
`mise run setup:update` migrates the workflows, removes the Release Please
configuration and preserves the package version, lockfile and previous changelog.
A legacy version comment in `package.blood` is harmless. The first selected
release removes it while preserving other manifest content. Refresh local
README instructions as needed because that file belongs to each project.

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
mise and uvx.

```sh
mise exec github:rhysd/actionlint@1.7.12 -- bash tests/template.sh
bash tests/consumer.sh
```

The suite renders both project types and layouts, checks GitHub workflows,
runs compiler examples, packages a native CLI and exercises upgrades and
conflicts. The release tests simulate GitHub's read APIs and publication
commands locally. They never create a remote resource. A hosted run remains
necessary to verify repository permissions and runner availability.
