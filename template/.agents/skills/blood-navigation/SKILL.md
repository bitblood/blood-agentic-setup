---
name: blood-navigation
description: Find a Blood definition, implementation, dependency, caller or generated method in the compiler's semantic store.
---

# Navigate a Blood project

Start at the root and narrow the query. Use `src/` for a single package or `pkg/NAME/src/` for a member. Replace placeholders with actual paths, qualified names and glob patterns.

```sh
mise run blood -- map --sig PATH
mise run blood -- map --deps PATH
mise run blood -- map --kind test PATH
mise run blood -- show --sig --docs SYMBOL
mise run blood -- show --callers SYMBOL
mise run blood -- show --callers --kind all TYPE
mise run blood -- show --expanded TYPE
```

- Quote symbol patterns so the shell leaves them intact. For a standard-library example, try `mise run blood -- map --sig 'std.text.join'`.
- Follow the definition into its specific callers, tests and interfaces. A list of direct calls can miss type uses, trait relationships and consumers in other repositories. State the scope of any impact claim.
- Use the disk-backed project with its selected compiler. If the store is absent or stale, run `mise run check` and address the first diagnostic. `--frozen` skips disk synchronization.
- For repeated checks or builds, `mise run agent:start` starts the optional daemon. Inspect it with `mise run agent:status` and stop a daemon you started with `mise run agent:stop` when appropriate.

Return the location and observed contract. Text search is useful for diagnostic messages, fixture values and prose.
