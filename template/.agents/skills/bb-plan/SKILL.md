---
name: bb-plan
description: Brainstorm an idea, or turn a feature request into a short spec and task list. Use before work that is unclear or takes several steps.
---

# Plan a change

Read the request, the code it touches and the nearest tests first. A small, clear fix needs no plan.

## If it is unclear what to build

1. Name the problem behind the idea. Look for a simpler way to solve it.
2. Ask at most four questions at a time, each with a recommended answer. Look up what the code can tell you.
3. Compare two or three options, including doing nothing. Recommend one and say what decides it.
4. Name the weakest assumption and the likeliest failure. Let the user choose before you write a spec.

For complex functionality, compare how established libraries handle the same caller scenario. Check their public documentation or source for defaults, failure behavior and costs. Cite the relevant examples and explain which tradeoffs fit this project. Skip the survey for routine changes.

## Write the spec

Keep it to one page. Skip a section that has nothing to say.

```markdown
# Export greetings as CSV
## Problem
## Examples        exact command or call and its result, including one failure
## Contract        public signatures, output, new permissions, compatibility
## Decisions       what was chosen and why; mark open questions **Open**
## Out of scope
## Tasks
- [ ] **1. Export one greeting.** `hello-tools --csv Ada` prints a header and one row.
  - Check: a CLI test compares stdout exactly.
  - Blocked by: none
```

- Each task delivers one behavior from input to output, fits in one session and passes `mise run gate` alone. Do not split by layer.
- Put a refactor that makes the change easier first, as its own task.
- When a change breaks many callers, add the new form, move the callers, then remove the old form.

For changes to package layout, check [bb-architecture](../bb-architecture/SKILL.md). For performance work, name the workload, baseline, target and acceptable tradeoffs using [bb-performance](../bb-performance/SKILL.md). Preserve public behavior unless a change is agreed.

Show the plan and ask what to change. Once agreed, save it as `plans/<feature>.md`. Git ignores that file, so it exists only on this machine.
