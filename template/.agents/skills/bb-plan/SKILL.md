---
name: bb-plan
description: Brainstorm an idea, or turn a Blood feature request, issue or migration into a spec, implementation plan or ordered tickets. Use when weighing options or deciding scope, behavior, dependencies and acceptance tests.
---

# Plan from a caller's example

Read the request, related decisions, manifests and nearest tests. Compare what a caller can do today with the proposed behavior. For an incoming bug report, check whether the current version still exhibits it. Separate a confirmed bug from a request for a new contract.

## Resolve the consequential decision first

Use concrete inputs to expose ambiguous terms. In the starter CLI, “no name” could mean no argument, an empty argument or spaces. With no argument the user gets `Hello, world!`. Passing `" "` writes a diagnostic to stderr and exits 2. A request to change the default greeting might affect only the first case.

Check existing definitions, tests and docs before asking. When two plausible answers affect callers differently, show the difference, recommend one and ask about that choice. For a large effort, identify what the answer unlocks. Leave unrelated uncertainties for later. When asked to summarize an agreed design, preserve the decisions already made.

## Choose the requested output

- **Open idea** — [explore the options](references/brainstorm.md) and let the user pick a direction before writing a spec.
- **Spec** — follow [the one-page format](references/spec.md). Describe the caller's problem, examples of success and failure, public types or CLI output, compatibility promises, acceptance checks and exclusions. Mark unsettled choices explicitly.
- **Plan or tickets** — follow [the task format](references/tasks.md). Give each step a demonstrable result, a way to verify it and only its actual prerequisites. Start with one path from input through the real interface to output. Keep independent work visibly independent.
- **Feature request** — follow `.github/ISSUE_TEMPLATE/feature_request.md` when present. Show the caller's problem, a concrete example and the limits of the current workaround.
- **Wide migration** — if one switch would break callers, introduce a compatible form, migrate consumers in verifiable groups, then retire the old form when the compatibility policy permits. Include stored data, permissions, external consumers and rollback where relevant.

## Keep the plan where the next session can find it

Draft in the response. Once the user agrees to work with several tasks, save the spec and its tasks together as `plans/<feature>.md` in the project root. Git ignores `plans/`, so these notes stay on this machine and cannot be restored from history. Use one file per feature. If it outgrows a page or two, look for two features. Create issues or tracked documents only when the user asks.

A clear local fix can go straight to a regression test when implementation is in scope.
