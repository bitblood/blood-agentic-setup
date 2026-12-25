---
name: bb-release
description: Write or review a Blood changeset, the rolling release PR, version metadata, changelog or tagged library installation instructions without publishing.
---

# Prepare a release

Start at the stage the user is working on. A feature PR needs a note and preview. A release PR needs a comparison with the changes since the last published tag. Install instructions need evidence from a real consumer.

## Write the caller's note

For a user-facing change, write a uniquely named `.changesets/<slug>.md` in the same PR. Follow [the changeset format](../../../.changesets/README.md). Use one type and a boolean `breaking` flag. Explain the effect on callers and any migration. Omit release decisions, version hints and bump fields. Internal chores can omit a changeset.

For example, if a CLI used to treat blank names as missing, say “Passing spaces now prints an error and exits 2. Omit the argument to keep the default greeting.” Mark an incompatible change as breaking. Run `mise run release:preview` and compare the notes to the actual changes. Check for omitted fixes, data format changes, new permissions and dependency changes.

## Check the rolling PR

Keep the note focused on the change. GitHub adds links to identifiable authors and co-authors on the release PR. The offline preview omits these links. Never infer a username from a name or email. Review the links alongside the note in `CHANGELOG.md` before merging.

- The rolling **Release** PR starts without a version. Correct notes through their source fragments on the default branch. The bot regenerates the PR, so direct edits there can be lost.
- Only a maintainer selects the version with one of `release:patch`, `release:minor` or `release:major` on the release PR. Do not select or suggest a version on their behalf. No label or conflicting labels block the `release-selection` status.
- If the previous tag is pending, let publication finish and the automatic refresh run. If that refresh fails, point the maintainer to **Release selection** on the default branch. Never republish an existing tag.
- After selection, verify `vX.Y.Z`, the released `package.blood`, `version.txt` and the latest changelog heading agree. Run `mise run release:preview -- --verify vX.Y.Z` with the actual selected tag. The compiler's `toolchain` field has a separate lifecycle.
- Review `package.lock` against the manifests, including any changed Git revisions and workspace grants. A version bump alone should not silently refresh dependencies. Run `mise run gate`, then check the tracked diff for unintended changes.

## Verify the published interface

Blood libraries are consumed from a Git source. Verify the exact name and path in a disposable consumer once a tag exists. Run `pkg add` in the consuming package's directory, including for a member of a workspace. For a repository named `demo-tool` exposing package `demo_tool`, choose the appropriate invocation below.

```sh
# Single package at the repository root
mise run blood -- pkg add github:OWNER/demo-tool@v0.1.0 --name demo_tool
# Workspace package in a subdirectory
mise run blood -- pkg add github:OWNER/demo-tool@v0.1.0 --name demo_tool --path pkg/demo_tool
```

Compare the consumer's lockfile commit to the tag and run a [documented public call](../bb-readme/SKILL.md). For binaries, verify filenames, target platforms, checksums and a smoke run for each tested artifact. Report missing evidence explicitly. Release automation is opt-in via `ENABLE_RELEASES=true`. Keep drafting and review separate from approving a PR, changing repository settings, tagging or publishing.
