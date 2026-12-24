---
name: blood
description: Use when writing or changing .blood files, package.blood or workspace.blood, checking Blood syntax and ownership rules, or working on derives, effects and package dependencies.
---

# Blood in this project

Run commands at the repository root after `mise run setup`. Use the selected compiler even if another `blood` is on PATH.

```sh
mise run blood -- --version
mise run blood -- guide
mise run blood -- guide std
mise run blood -- guide list
```

Look up a specific question with `mise run blood -- guide TOPIC`. Start with `style` and `naming` when shaping public code. Use `map --sig` and `show --docs` to confirm exact local APIs. For compiler-dependent behavior, see [matching sources and examples](references/resources.md).

## Keep ownership and failure visible

- Use `pub` on exports and fields callers need, `priv` on internals. Keep the namespace short. In `csv.parse`, the path already says what is parsed. Use snake_case for functions and fields, UpperCamelCase for types and variants.
- Plain `let` permits reassignment. Ordinary parameters borrow. Pass `mut x` to change the caller's value and `move x` to transfer ownership. A view needs its lender to remain live. Choose a borrow or a move before paying for `.clone()`.
- Use `get_view` for optional access. A successful `Vec.get` clones the element and a miss fails. Direct indexing traps on invalid bounds. Validate byte offsets and UTF-8 boundaries before slicing a string.
- Write `fn read(path: str) -> str needs { std.sys.Fs } fails { std.sys.IoError, std.Malformed }`. Keep service wiring at a root such as a test or `main`. Pass failures up with `?`, handle named cases locally and use `??` only when the fallback makes sense for the entire failure set.
- Consume each linear handle once. Register `defer` for cleanup on structured exits and `errdefer` for rollback on failure. Traps skip cleanup. Keep malformed input on typed failure paths.
- Use `.Some(v)`, `.None`, guarded matches and explicit enum cases. Prefer states the type can enforce. For interpolation use `"$name"` for a variable and `"${user.name}"` for a field. Omit trailing semicolons.

## Apply the right check

For manifests and toolchain upgrades, read [packages and permissions](references/packages.md). For generated implementations run `mise run blood -- show --expanded TYPE` and test the public behavior.

Use a narrow `mise run test -- -k FILTER -x` during edits, then `mise run gate`. Selected tests can miss code outside their call graph, including an entry point.
