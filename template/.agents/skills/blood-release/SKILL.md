---
name: blood-release
description: Prepare or review a Blood release PR, changelog, version or Git-based package installation instructions without publishing.
---

# Prepare a release

Run `mise run release:preview` in a checkout with complete history and tags. Inspect the diff from the preceding release tag, or from the first commit for an initial release. Conventional Commits inform release-please. Check actual user-visible effects before writing notes.

- Group changes by user impact. Document breaking changes first, with a working replacement and any data migration. Include relevant fixes, the tested Blood version, new permissions, dependency changes and supported artifacts. Link claims to commits or tests.
- Compare the proposed `vX.Y.Z` tag with `version: "X.Y.Z"` in the released `package.blood`, `version.txt`, the latest changelog heading and the matching entry in `.release-please-manifest.json`. Before the first release PR the manifest uses a `0.0.0` sentinel. Preserve the release marker on the version line. The compiler's `toolchain` field has a separate lifecycle.
- Review `package.lock` against the manifests, including any changed Git revisions and workspace grants. A version bump alone should not silently refresh dependencies. Run `mise run gate`, then check the tracked diff for unintended changes.
- Blood libraries are consumed from a Git source. Verify the exact name and path in a disposable consumer once a tag exists. Run `pkg add` in the consuming package's directory, including for a member of a workspace. For a repository named `demo-tool` exposing package `demo_tool`, choose the appropriate invocation below.

```sh
# Single package at the repository root
mise run blood -- pkg add github:OWNER/demo-tool@v0.1.0 --name demo_tool
# Workspace package in a subdirectory
mise run blood -- pkg add github:OWNER/demo-tool@v0.1.0 --name demo_tool --path pkg/demo-tool
```

For binaries, verify filenames, target platforms, checksums and a smoke run for each tested artifact. Report missing evidence explicitly. Release automation is opt-in via `ENABLE_RELEASES=true`. Keep drafting and review separate from approving a PR, changing repository settings, tagging or publishing.
