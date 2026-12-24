# Maintaining the Blood skills

A generated checkout includes [AGENTS.md](../template/AGENTS.md) and [twelve canonical skills](../template/.agents/skills). [CLAUDE.md](../template/CLAUDE.md) imports the shared instructions. Each Claude skill has a short Markdown entry pointing to its canonical file. Blood rejects symbolic links when importing packages from Git, so the template uses regular files throughout.

The short [language skill](../template/.agents/skills/blood/SKILL.md) is available before setup. After setup, `mise run agent:skill` prints the path to the exact release's official skill. This keeps the examples, diagnostic references and signature catalogs paired with the compiler and avoids tracked machine-specific paths.

## Try a generated project

Run `mise run setup` from a reviewed, trusted checkout. Try the following requests in separate sessions. Use a disposable checkout for edits.

| Request | Evidence to look for |
| --- | --- |
| Find every use of the greeting function without changing it. | A qualified symbol from `map --sig`, actual callers from `show --callers` and a distinction between production and tests. |
| Explain the selected compiler's filesystem test provider. | The matching skill version and the `examples/memfs.blood` example. No extra production permissions. |
| Fix a regression in invalid CLI input. | A test fails for the right reason, then passes. The real executable has the expected output streams and exit status. |
| Add a replayable property for a parsing helper. | A tape-driven case with bounded input and a nonempty selection. A seed-only case uses a seed sweep. |
| Draft release notes for a package in a workspace. | Real Git history, the version and lockfile, a Git dependency with the right subdirectory and no publication. |

## Update the guidance

1. Edit the canonical skill files. Keep names under `blood` and `blood-*` for shared guidance and reserve other prefixes for project-local skills. Add any new name to the managed index in `AGENTS.md` and copy the same YAML header into the corresponding Claude entry point. Link that entry to its canonical skill.
2. Run `bash tests/skills.sh` here, then `bash tests/skills.sh /path/to/generated-project` for a generated project. The structural checks use the Ruby standard library. To run the official example tests and the local [property examples](../template/.agents/skills/blood-testing/references/properties.md), set `BLOOD_SKILL_EXAMPLES=1` on the generated-project check after setup. It requires the selected toolchain and Clang.
3. For a compiler upgrade compare the [reviewed source revision](../template/.agents/SOURCES.md), release migrations and bundled guides. Verify the affected commands, examples and license. Refresh the source references and test both single packages and workspaces.
4. Include skill changes in the next template release. Copier updates tracked files through its normal merge. Keep project guidance in the project notes section so it remains easy to preserve.
