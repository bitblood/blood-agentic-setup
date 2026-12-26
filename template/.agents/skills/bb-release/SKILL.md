---
name: bb-release
description: Prepare a release by choosing the version and writing its release file. Use when the user asks to release, publish or write release notes.
---

# Prepare a release

Merging `releases/v1.2.0.md` publishes v1.2.0. The file name is the version and the text is the release notes. Do this only when the user asks for a release.

1. **See what changed.** Run `git fetch --tags`, then `git log --oneline LAST..origin/main` with the last `v` tag, and read the diff behind anything unclear. Without a tag, this is the first release.
2. **Choose the version.** A fix is a patch, a new feature a minor, a change that breaks someone's use a major. Below 1.0.0, a breaking change is a minor. Say why, and let the user decide if it is not clear.
3. **Write the file** for the people who use this project:

   ```markdown
   ## Highlights
   - **Export to CSV:** run `hello-tools --csv Ada` to get a header and one row.

   ## Breaking changes
   - `greeting` returns `.None` for a blank name. Before, it returned an empty text.

   ## Fixes
   - No more crash on an empty file.
   ```

   Leave out empty sections and anything users do not notice, such as refactoring, tests and CI. For a breaking change, show what to do now. Nothing is added automatically, so check that no visible change is missing. Try the commands you show.
4. **Check it** with `bash .github/release.sh check` and `mise run gate`.
5. **Verify the candidate.** Follow [bb-testing](../bb-testing/SKILL.md) and [bb-readme](../bb-readme/SKILL.md). Install the candidate library in a fresh external project and run its offline examples. For a CLI, run the candidate binary outside the source tree. Use a disposable local repository for any test tag.
6. **Check portability.** Read the supported targets and workflow matrix. Check available results for this revision across supported systems and architectures, including macOS, Linux, arm64 and amd64 where applicable. Distinguish builds from executed tests. Report any gaps.
7. **Open a PR** with only this file, titled `Release v1.2.0`. The user merges it. Afterwards, check the run of the Release workflow and the published page.

If a build fails after the merge, nothing is published. Rerun it with `gh run rerun RUN_ID --failed`. If the code is wrong, fix it in a PR. Merging the fix tries the release again. Never move or reuse a published version. Correct a typo with `gh release edit v1.2.0 --notes-file FILE`.
