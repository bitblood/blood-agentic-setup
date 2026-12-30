# Working in this Blood project

## Start

Run `mise run setup` once. It downloads the dependencies and the official Blood skill, and installs a pre-commit hook with the fast checks. If `blood` is not on your PATH, use `mise exec -- blood`.

| Command | Use |
| --- | --- |
| `mise run test -k NAME -x` | Run matching tests while you work |
| `mise run dev ARGS` | Run the selected CLI. For another, use `blood run my_tool.main -- ARGS` |
| `mise run build` | Build the selected CLI into `dist/` |
| `mise run gate` | Everything that must pass. CI runs the same |
| `mise tasks` | List all commands, including this project's own |

## Work in this order

1. Check `git status` and look in `plans/` for an existing plan. Git ignores that folder.
2. Plan anything unclear or larger than one step.
3. Write a failing test, then make it pass.
4. Run `mise run gate` until it passes.
5. Review your own diff against the request and this file.
6. Report what you ran, the result and anything you could not check.

## Skills

Read the file if your tool does not load skills by itself.

| Task | Read |
| --- | --- |
| Write Blood | `.agents/skills/blood/SKILL.md` |
| Brainstorm, write a spec, split work | `.agents/skills/bb-plan/SKILL.md` |
| Design an API, split packages, refactor | `.agents/skills/bb-architecture/SKILL.md` |
| Build a feature or fix a known bug | `.agents/skills/bb-implement/SKILL.md` |
| Choose tests, cover failures or isolate consumers | `.agents/skills/bb-testing/SKILL.md` |
| Benchmark or optimize performance | `.agents/skills/bb-performance/SKILL.md` |
| Find an unknown cause | `.agents/skills/bb-debug/SKILL.md` |
| Dependencies, permissions, untrusted input, secrets | `.agents/skills/bb-security/SKILL.md` |
| Write a README or examples | `.agents/skills/bb-readme/SKILL.md` |
| Review code or a PR | `.agents/skills/bb-review/SKILL.md` |
| Split commits, push, write or open a PR | `.agents/skills/bb-git/SKILL.md` |
| Prepare a release | `.agents/skills/bb-release/SKILL.md` |

## Code rules

- Keep functions under 150 lines, files under 1,500 lines and cognitive complexity under 50. Split by responsibility.
- Keep each workspace package in its own folder in `pkg/`. Run `blood new --lib pkg/text-tools` for a library or `blood new pkg/my-tool` for a CLI. The default `pkg/*` covers direct packages. Add nested packages to `workspace.blood` explicitly.
- Keep optional development tooling in `pkg/bdev/`. Run standalone `examples/` and isolated consumer, emulator and live fixtures separately from workspace tests.
- Use hyphens for directories and binaries (`my-tool`), underscores for package names and namespaces (`my_tool`). A CLI declares its `entry` in `package.blood`.
- Name files in `snake_case`. Test `decoder.blood` in `decoder_tests.blood`, in the same folder and namespace.
- Ask for the fewest permissions in `caps`. Run `blood pkg add` in the folder of the package that needs it.
- Do not commit symlinks. Blood cannot install a package that contains one.
- Blood is pre-alpha. Its crypto and TLS packages are not safe for production.

## Never do this unless the user asks

- Delete, skip or weaken a test to make it pass.
- Loosen `bandage.toml` or `blood-lint.json`, silence a finding, or change the gate or workflows.
- Change tool versions or add a dependency.
- Skip the pre-commit hook with `--no-verify`.
- Commit, push, add or merge a file in `releases/`, tag or publish.
- Put secrets in code, tests or logs.
- Say something works when you did not run it.

## Maintain

- Add project tasks to `mise.toml`. Shared tasks in `.mise/config.toml` come from the template.
- **Release:** merging `releases/v1.2.0.md` publishes v1.2.0 with that text. Other merges publish nothing.
- **Update the shared files:** commit your work, then run `uvx copier update --defaults`. It never touches your code, README, `package.blood`, `mise.toml`, `bandage.toml`, `blood-lint.json` or `.github/workflows/ci.yml`.

## Project notes

Add this project's own terms, promises and rules here. Template updates keep them.
