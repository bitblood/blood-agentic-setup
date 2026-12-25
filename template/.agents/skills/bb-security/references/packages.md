# Packages and permissions

Start with `mise run blood -- guide packages`. Check `workspace.blood` for membership, the toolchain and transitive permissions. In a single package these settings live in `package.blood`. Keep the project version distinct from the compiler version.

## Adding a dependency

In a workspace, run `mise run blood -- pkg add ...` or `pkg remove ...` from the consuming member directory, for example `apps/my-app/`. The wrapper preserves that directory for `pkg` commands. The dependency's `--path` selects a package inside the fetched repository. Verify changes in the consuming member's `package.blood` and the shared `package.lock` at the workspace root.

1. Check the standard library, existing packages and the official package list in the guide. Keep test helpers in sibling `*_tests.blood` files and dependencies used solely by tests in `test_deps`.
2. Inspect the proposal with `mise run blood -- pkg add NAME --dry-run`. A `.Blood` source follows the compiler's release tag. A workspace member can resolve by name or by a relative `.Path`. For Git sources, select a reviewed tag or revision and set `path` for a nested package.
3. Identify the operation behind each capability request. An explicit `caps: []` keeps a pure package capability-free. Omitting `caps` lets the services it needs determine the ceiling. Test-only access belongs in `test_caps`.
4. External code starts with no permissions. A direct dependency uses `Dep.caps`. A transitive grant starts at that dependency and lists the route in `via`. Keep grants in the root manifest. Check both package and edge permissions across workspace boundaries. Consult `guide ffi` before introducing native calls.
5. For an agreed manifest change, run `mise run blood -- pkg lock` and inspect the `package.lock` diff. Explain additions with `pkg why NAME` and `pkg info NAME`. Review fetched revisions and permissions before running code. Run the gate and check the lock stays stable.

After moving or removing a dependency, run `mise run bandage -- dead-code`. For an unused or test-only dependency, confirm which namespace the package provides and which callers use it. See [Bandage](../../bb-bandage/SKILL.md) before changing an externally consumed API.

## Changing the compiler

Read the matching release notes, upgrade guide and API diff. Change the toolchain pin and the setup's verified archive metadata together. Run `mise run setup` and check `mise run blood -- --version`. The project skill follows upstream `dev` independently. For projects using `.Blood`, inspect `mise run blood -- pkg update --dry-run` and update the applicable dependencies deliberately. Check for unrelated lockfile changes. Verify affected packages on the supported targets.
