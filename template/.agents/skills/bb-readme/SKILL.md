---
name: bb-readme
description: Write or review a README so a new user gets a first result. Use for a new package or CLI, installation steps, examples and migration notes.
---

# Write a README a new user can follow

Write for someone who can program but knows neither this project nor its internals.

1. **Say what it does** in one sentence with a concrete result. "Turns a name into a greeting and skips blank names", not "a flexible text toolkit".
2. **Show one real example with its output** near the top. For a CLI, the command. For a library, the call in the user's own code.
3. **Give one way to install it.** For a library: `blood pkg add github:OWNER/REPO@v1.0.0`, plus `--path` when it is in a workspace, and the permissions it asks for. For a CLI with downloads: the command from the latest release.
4. **Show one change and one failure:** a different input with its result, and the most common error with its fix.
5. **Put the rest below or in other files:** more examples by task, development, releases, license.

## Rules

- Use real names, versions and links. Mark anything that is not released yet.
- Say in which folder and file each step happens. Keep commands separate from their output, without a `$` prompt.
- Explain a special term where it first appears. Say what the caller gets back, also when a value is missing.
- For a breaking change, show the old and the new call and the version.
- Short sentences, clear headings. API details belong in `///` comments.

## Check it

Follow the README from the top in a new, empty folder, exactly as written. Compare the output. When nothing is released yet, install from a local tag: `blood pkg add "file:///path/to/repo" --tag v0.1.0 --name NAME`.

A new user must be able to answer: where do I run this, what will I see, what can I change? Report any step you could not run.
