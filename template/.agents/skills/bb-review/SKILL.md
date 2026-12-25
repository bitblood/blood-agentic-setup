---
name: bb-review
description: Review a Blood worktree, branch or pull request against a request and project rules. Also use to draft a PR description from a verified diff.
---

# Review a specific change

Establish the scope before judging the code. Read the request, relevant project instructions and actual diff. Resolve any supplied base. If the range is empty or the base is unavailable, say what you checked.

- For local work, use `git status --short` and `git diff HEAD`. Read relevant untracked files separately. Before the first commit inspect the staged, unstaged and untracked files directly.
- For a branch or PR, identify the target and head commits and use `git diff BASE...HEAD` for the change since their merge base. Keep unrelated local edits out. For an explicit comparison of two snapshots use `git diff OLD NEW`.

For Blood changes, use [Bandage](../bb-bandage/SKILL.md) with the same base as the review. Run `mise run bandage -- audit --base BASE` from the reviewed checkout. A finding outside the diff can result from removing the last caller. Check that connection before attributing it to the PR.

## Make two passes

**Requested behavior.** Follow a successful case and a failure through real callers. Match each promised outcome to code and evidence. Look for missing behavior, accidental scope changes and compatibility breaks. For instance, a test of status 2 cannot tell a usage error from a blank-name error. Check both streams. If there is no spec, state which contracts you could verify.

**Project rules and correctness.** Inspect affected `needs`, `fails`, permissions and lockfile changes. Check for unchecked indices, narrowing conversions, silent `??` fallbacks, invalidated views and missed cleanup. For concurrent changes account for blocked peers. Check whether a caller could still read persisted data, whether tests actually ran and whether a [changeset](../../../.changesets/README.md) covers user-visible migration.

For new or moved files, check `mise run lint:structure` and the [project conventions](../../../AGENTS.md#organize-blood-files). Verify the sidecar exercises the corresponding behavior. A missing sidecar warning alone does not demonstrate a bug. For a large split, check that filenames describe separate responsibilities.

## Match the requested output

For review, lead with actionable findings by impact. Give the changed path and line, triggering input, consequence and evidence. Distinguish a requirement gap from a project rule or an open question. When clean, state the remaining verification gaps. Leave the tree unchanged for a review-only request.

For a PR draft, follow `.github/PULL_REQUEST_TEMPLATE.md` when present. Show the smallest useful before/after example, the checks actually run and who could be affected. Link the changeset when applicable. Leave unverified boxes unchecked. Explain whether reverting the code would also undo changes to data, dependency permissions or published interfaces. Drafting does not publish the PR.
