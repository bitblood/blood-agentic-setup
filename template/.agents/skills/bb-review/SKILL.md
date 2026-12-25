---
name: bb-review
description: Review local changes, a branch or a pull request, or write a PR description. Use before handing back any change.
---

# Review a change

Read the request, then the whole diff: `git diff HEAD` plus untracked files for local work, `git diff BASE...HEAD` for a branch. If someone else can review, let an agent that did not write the code do it.

1. **Does it do what was asked?** Follow one success and one failure through a real caller. Look for missing behavior and unrequested changes.
2. **Is it correct?** Check unchecked indexes, narrowing conversions, silent `??` fallbacks, missed cleanup and untrusted input without limits.
3. **Do the tests prove it?** Each new behavior needs a test that would fail without it. Look for removed or weakened tests.
4. **Does it follow `AGENTS.md`?** Check function and file length, tests beside the code, and changes to lint rules, workflows or tool versions nobody asked for.
5. **Does it need more access?** Question every new dependency and permission in `package.blood`, and read the `package.lock` diff. If either changed, follow [bb-security](../bb-security/SKILL.md).

Run `mise run gate` and `bandage audit --base BASE`. Confirm a finding with `blood show --callers SYMBOL` before removing code.

Report problems by impact, each with file, line, the input that triggers it and the result. If you find none, say what you could not check. When asked only for a review, change nothing.

## Write the PR

The title becomes the line in the release notes. There are no changeset files.

- **Title:** say what changed for the user. "Add CSV export", not "refactor writer".
- **Breaking change:** start the title with `Breaking:`, and show the old and the new use in the description.
- **One PR per change** a user would notice. Each PR gets one line.
- **Description:** the reason, a before/after example, the checks you ran and who is affected.
- **Version:** suggest `release:patch` for a fix, `release:minor` for a feature or `release:major` for a breaking change, and say why. Add the label to the release PR only when asked.
