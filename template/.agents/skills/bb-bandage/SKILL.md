---
name: bb-bandage
description: Use Bandage to audit a Blood change or investigate dead code, unused dependencies, cycles, duplication and complexity. Interpret findings and configure bandage.toml.
---

# Choose the scan that answers the question

Run from the project root after `mise run setup`. Check the project's Bandage pin in `mise.toml` and read `bandage.toml` for project rules. If the project has no pin, report the gap and use the Blood checks available. Leave tool adoption, version changes and rule changes to the project owner. The analyzer can run while Blood has type errors. Use the compiler for exact symbol resolution and the gate for correctness.

| Situation | Command |
| --- | --- |
| First look, cleanup, configuration change or no Git history | `mise run bandage` |
| Review uncommitted changes against the last commit | `mise run bandage -- audit --base HEAD` |
| Review a branch targeting trunk | `mise run bandage -- audit --base origin/trunk` |
| Removed a caller or changed dependencies | `mise run bandage -- dead-code` |
| Moved code between packages or namespaces | `mise run bandage -- architecture` |
| Repeated logic or a hard-to-follow function | `mise run bandage -- duplication` or `mise run bandage -- complexity` |

For a PR, substitute its actual target ref or base SHA. Audit compares the current tree with the merge base. It includes local edits and can flag a newly unreachable function in an untouched file. Use a clean checkout of the reviewed head for a PR-only result. A missing ref or shallow history can prevent comparison. Report that gap if you fall back to a full scan.

## Verify the finding

For `high-complexity`, check `max` under `[complexity]` in `bandage.toml`. New projects warn above 50. Look for nested decisions you can simplify with early returns. Run `mise run lint:structure` separately to check function and file length.

1. Read the finding in context. Try `mise run bandage -- explain unused-export` with the reported rule. Use `--format json` for structured results. With default severity, exit 0 can include warnings, 1 means errors and 2 means the check could not run.
2. Follow reachability with `mise run bandage -- trace sample_app.greeting`, substituting the qualified name. In the starter CLI, the path starts at `sample_app.main`. Cross-check with `mise run blood -- show --callers sample_app.greeting` and, for cleanup, `mise run lint -- --dead`. Bandage can conflate same-named functions. Check generated methods, callbacks and external users before removing an export.
3. For dependency findings, check the consuming manifest, test-only uses, grants and lockfile. For a cycle, trace both directions before moving behavior. For duplication or complexity, identify which rule should change in one place and protect it with a behavior test.
4. Rerun the same scan after a fix, then run `mise run gate` for code changes. Report the scope, base, remaining findings and any analysis errors. A clean audit says only that the change introduced no reported regressions.

## Configure deliberately

List externally consumed libraries in `public_packages` using their manifest names. Use `entry` for verified entry points called from outside the workspace. Keep both keys above the first TOML table. Preserve existing policy. A narrow, justified exception can use `// bandage-ignore-next-line RULE -- reason` directly above the code. Avoid muting a whole rule or rewriting a baseline to clear a PR.
