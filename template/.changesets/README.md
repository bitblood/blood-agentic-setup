# Writing release notes

Add a short, uniquely named Markdown file for each user-facing change.
For example, `.changesets/export-csv.md` might contain this entry.

```markdown
---
type: feature
breaking: false
---

Export a query result as CSV with `--format csv`.
```

Choose `feature`, `fix`, `change`, `performance`, `security`, `deprecated`,
`removed` or `docs`. Set `breaking: true` for incompatible changes and
include migration instructions. This groups the entry under breaking changes.
Keep version numbers and bump choices out of the front matter. Internal work
and contributor credit updates can omit an entry.

Run `mise run release:preview` to see the combined notes. When releases are
enabled, the bot keeps a single PR on `release/next` current. It starts
without a version. On that PR, someone with repository write access or
higher chooses exactly one label, `release:patch`, `release:minor` or
`release:major`. Multiple labels block release. Removing the selection
restores the unversioned notes. Subsequent pushes retain the choice and
recompute from the highest stable `vX.Y.Z` tag reachable on the default
branch. Before the first tag the baseline is `0.0.0`.

Review the generated files, tests and `release-selection` status before
merging. The workflow regenerates the PR, so make corrections to the
source entries on the default branch. The selected PR removes those files
and records the release in `CHANGELOG.md`. A successful merge and another
round of checks are required for publication.
