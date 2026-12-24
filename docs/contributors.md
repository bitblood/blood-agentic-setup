# Contributor credits

The generated [CONTRIBUTORS.md](../template/CONTRIBUTORS.md) has a managed section for Git authors and co-authors and room for handwritten thanks. This follows the distinction between code history and wider community work in [scikit-image's acknowledgements](https://github.com/scikit-image/scikit-image/blob/main/CONTRIBUTORS.md). Node.js has also used [bot-maintained author lists and mailmap corrections](https://github.com/nodejs/node/blob/main/doc/changelogs/CHANGELOG_V17.md).

## Local workflow

From a trusted generated repository with at least one commit and full history, use Git 2.29+ and Ruby 2.6+.

```sh
mise run contributors:update
git diff -- CONTRIBUTORS.md
mise run contributors:update -- --check
```

The [task](../template/.mise/tasks/contributors/update) also runs directly as `.mise/tasks/contributors/update`. It needs no GitHub account, network access, language compiler or external gems. Check mode exits 0 when current, 1 for pending changes and 2 for refused inputs such as a shallow checkout. It writes nothing. Pull full history into an incomplete checkout before updating the list.

[Git shortlog](https://git-scm.com/docs/git-shortlog) collects commit authors and valid `Co-authored-by` trailers reachable from `HEAD`, including merged histories. Unmerged branches stay out. Use the project's [mailmap](https://git-scm.com/docs/gitmailmap) to combine aliases. Prefer public or noreply addresses when editing this tracked file.

The task keeps names in alphabetical order with no contribution counts or email fields. For a shared address, the most frequent spelling wins with alphabetical tie-breaking. Duplicate display names collapse case-insensitively. Review the diff for shared accounts and distinct people with the same name. Display names resembling email addresses are omitted. Common bot names and bot suffixes are filtered heuristically. Add omitted or non-code contributors by hand outside the markers. Git history alone cannot verify authorship.

If a project already has a contributors file without markers, the first update appends a section. Unpaired, reversed or duplicate markers stop the update. Preserve both markers on their own lines.

## GitHub automation

1. Allow GitHub Actions to create pull requests under **Settings → Actions → General → Workflow permissions**. An organization policy may control this setting.
2. Set the repository or organization Actions variable `ENABLE_CONTRIBUTORS` to `true`. This setting is independent of release automation.
3. Run **Contributors** on the default branch, or push a change to that branch. Pushes touching only `CONTRIBUTORS.md` are ignored.

The [workflow](../template/.github/workflows/contributors.yml) checks out the latest default branch with complete history and invokes the same executable. A changed list opens or updates a single [reviewable pull request](https://github.com/peter-evans/create-pull-request) from the reserved `automation/contributors` branch. Only `CONTRIBUTORS.md` is staged. No action runs on pull request code. The job receives only contents and pull-request write permissions through the built-in token. Merge follows repository policy.

GitHub [limits workflow triggers from its built-in token](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow). Bot pushes do not trigger another push workflow. Maintainers with write access may need to approve CI runs on the automation pull request.

From the setup repository run `bash tests/contributors.sh` to validate offline rendering, preservation, error handling and workflow configuration.
