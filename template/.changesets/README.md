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
Keep versions, bump choices and names out of the front matter. Internal
work can omit an entry.

Run `mise run release:preview` to see the combined notes offline. On GitHub,
the release PR, changelog and release notes link to the original authors'
GitHub profiles. A single entry in a PR credits the linked authors and
co-authors of its non-merge commits. If the PR adds several entries, each
credits its own introducing commit. Direct commits use their own authors.
Use `Co-authored-by` trailers for shared work. Bot accounts are filtered
and entries without clear attribution can appear without links. Later
wording edits keep the original credit. Keep each filename stable.

Profile links are optional. Each refresh can start up to 50 GitHub.com
queries within one minute. An API outage, a PR exceeding
100 files or 100 commits, or more than 25 authors on one commit can leave
notes without links. The bot stores the reviewed handles and source commit
IDs in its release commit message so publication can reproduce the credits
offline. The snapshot is limited to 48,000 bytes and omits email addresses.

When releases are enabled, the bot keeps a single PR on `release/next`
current. It starts without a version. Someone with repository write access or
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
