# Find the evidence for this compiler

The project task prints the path to the release's bundled language skill. Use it after setup. Its `.version` should match `mise run blood -- --version`.

```sh
skill_dir=$(mise run agent:skill)
cat "$skill_dir/.version"
ls "$skill_dir/examples" "$skill_dir/references"
```

Read only the file relevant to the question.

| Question | File under that directory |
| --- | --- |
| Entry point, output and a small test | `examples/hello.blood` |
| Files, captured streams, controlled clock and environment | `examples/memfs.blood` |
| Cleanup order on success and failure | `examples/defer.blood` |
| Task scopes, joining and cancellation | `examples/concurrency.blood` |
| Derive examples, loops and typed fallbacks | `examples/idioms.blood` |
| Detailed rules, diagnostic codes or runtime traps | `references/language.md`, `references/errors.md`, `references/traps.md` |

Treat examples as scoped demonstrations. The full idioms file uses the separate `abi` package and some byte examples use native services. Extract the relevant technique without importing unnecessary dependencies or permissions.

When a feature appears missing, check the relevant guide, the compiler's help and a minimal isolated example. For a disputed behavior, inspect the matching release tag in [the official repository](https://github.com/anomalyco/blood) and cite the file and version. If evidence is limited, report what failed and what you could verify. See [reviewed source revisions](../../../SOURCES.md).
