---
name: bb-git
description: Split changes into focused Git commits, write commit messages, push a branch, or draft and open a concise pull request. Use bb-review for code review and bb-release for releases.
---

# Group changes by purpose

Check the user's request before committing, pushing, opening a PR or merging. Do only the actions they authorized. A request to draft a PR ends with the draft.

## Decide what belongs together

Read `git status -sb`, `git diff` and `git diff --cached`. Inspect relevant new files and recent commit subjects. Respect the project's conventions and preserve unrelated work, including anything already staged.

- Each commit should explain one change and be safe to revert on its own. Keep the implementation, regression test and directly affected examples together.
- Separate independent fixes, mechanical refactors and unrelated formatting. Two fixes with different causes usually deserve two commits.
- Keep scratch experiments, one-off benchmark scripts and generated reports outside the repository. Review new files for accidental artifacts. Keep reusable benchmark source and intentional test fixtures with the project.
- Stage specific paths or hunks. Check `git diff --cached` and `git diff --cached --check` before committing. Keep hooks enabled. Run relevant tests and check the remaining worktree afterward.

Use a short imperative subject. If the project has no convention, choose the type by the purpose of the change.

| Purpose | Example subject |
| --- | --- |
| New behavior | `feat(cli): add CSV export` |
| Bug fix | `fix(parser): preserve empty CSV fields` |
| Same behavior, simpler code | `refactor: share field parsing` |
| Tests alone | `test: cover quoted line breaks` |
| Documentation alone | `docs: explain CSV escaping` |
| Automation or maintenance | `ci: test on arm64` or `chore: update Bandage` |

Add a body when the reason or migration is hard to infer. Flag incompatible changes with `!` and explain the old and new behavior.

## Keep the PR focused

Use the requested base and branch. Check `git log --oneline BASE..HEAD` and `git diff BASE...HEAD` against the current base. A reviewer should be able to describe the outcome in one sentence. If a separate change could ship independently, propose a separate PR. Leave shared history intact.

Follow the repository's PR template. Otherwise use a specific title and a short description. For example:

> **Fix empty columns in CSV exports**
>
> Exporting a blank middle field shifted later values into the wrong column. A row with a missing city now produces `Ada,,SI`.
>
> Verified with the missing-city regression test and `mise run gate`.

Only report checks actually run. Mention relevant gaps, link the issue when known and show migration steps for breaking changes. Omit the commit-by-commit recap.

Before publishing, review the diff with [bb-review](../bb-review/SKILL.md) and run `mise run gate`. Confirm the remote and destination. For a PR, check for an existing one on the branch before creating another. Verify the resulting branch or PR and report the commit IDs or PR link and check status.
