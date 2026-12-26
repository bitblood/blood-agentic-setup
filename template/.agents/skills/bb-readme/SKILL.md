---
name: bb-readme
description: Write or review a README so a new user gets a first result. Use for a new package or CLI, installation steps, examples and migration notes.
---

# Write a README a new user can follow

Write for a junior developer who uses this project, not for its maintainers.

1. **Say what it does** in one sentence with a concrete result. "Turns a name into a greeting and skips blank names", not "a flexible text toolkit".
2. **Show one real example with its output** near the top. For a CLI, the command. For a library, start with the user's own types and values, such as filling a struct, not with JSON or setup code.
3. **Give one way to install it.** For a workspace library, use its actual manifest name and directory, for example `blood pkg add github:OWNER/REPO@v1.0.0 --name text_tools --path pkg/text-tools`. List the permissions it asks for. For a CLI with downloads, copy the command from the latest release.
4. **Show one change and one failure:** a different input with its result, and the most common error with its fix.
5. **Put the rest below, in the same file:** one short section per task, each with an example. Add a table of contents when there are more than about five sections.

## Rules

- Show, don't explain: a sentence or two, then code. Cut text the example already makes clear.
- Leave out what only maintainers need: releases, template updates, CI and internal design.
- Keep one README at the project root. Do not create a `docs/` folder or a README per package unless the user asks.
- Use real names, versions and links. When a step does not work yet because nothing is released, tell the user, not the README.
- Say in which folder and file each step happens. Keep commands separate from their output, without a `$` prompt.
- Explain a special term where it first appears. Say what the caller gets back, also when a value is missing.
- For a breaking change, show the old and the new call and the version.
- Document limits that affect a caller, including relevant defaults, memory costs and failure behavior. For measured claims, give the workload, environment and units. Distinguish measurements from guarantees.
- Short sentences, clear headings. API details belong in `///` comments.

## Check it

1. Follow the README from the top in a new, empty folder, exactly as written. Compare the output. When nothing is released yet, install from a local tag with `blood pkg add "file:///path/to/repo" --tag v0.1.0 --name NAME --path pkg/DIRECTORY`.
2. Compile every code block, also the later ones: copy each into that folder and run `blood check`. Run offline examples and compare any shown output. Use local fixtures for external effects. Get explicit permission before running examples that modify live services.

A new user must be able to answer: where do I run this, what will I see, what can I change? Report any step or code block you could not run.
