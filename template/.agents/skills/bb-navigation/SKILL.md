---
name: bb-navigation
description: Locate Blood symbols and generated methods, trace callers, or check a library or compiler API against the project's pinned version.
---

# Follow one symbol to a caller

Start at the repository root. Read the package name in `package.blood` and the namespace in source. A project named `sample-app` starts with namespace `sample_app`. Try these commands for its greeting, substituting the actual namespace and symbol. To focus on a workspace member, pass its path, such as `apps/sample-app/` or `pkg/image_tools/`, in place of the quoted pattern.

```sh
mise run blood -- map --sig 'sample_app.*'
mise run blood -- show --sig --docs sample_app.greeting
mise run blood -- show --callers sample_app.greeting
mise run blood -- map --kind test 'sample_app.*'
```

Read a real caller and its test. In the starter CLI, `main` decides what to do when `greeting` returns `.None`. A library may only have test callers in the checkout. Separate direct uses, tests and consumers you cannot inspect.

## Expand only as needed

- To find a path from an entry point, use `mise run bandage -- trace sample_app.greeting`. See [Bandage](../bb-bandage/SKILL.md) for interpreting a test-only or unreachable result.
- Inspect dependencies with `mise run blood -- map --deps PATH`. For type, trait and implementation uses, try `show --callers --kind all TYPE`. Use `show --expanded TYPE` for derived code. Run these subcommands through `mise run blood --`.
- Check library claims at the pinned version. Use `mise run blood -- --version`, `mise run blood -- guide std` and quoted patterns such as `mise run blood -- map --sig 'std.text.join'`. The downloaded skill follows upstream development. Resolve differences with the compiler and matching source or release notes. Cite the version and the definition or command that settled the question.
- For stale results, run `mise run check` and resolve the first diagnostic. `--frozen` skips disk synchronization. Search text for literals, fixture values and prose.

Report the location, observed contract and scope of the search.
