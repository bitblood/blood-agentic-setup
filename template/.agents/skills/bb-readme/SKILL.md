---
name: bb-readme
description: Write or review README.md files, especially Blood library quickstarts for first-time users. Use for installation, runnable examples, API usage, troubleshooting, and migration notes.
---

# Write a README a new user can follow

Start with the task a reader came to do. A developer who knows basic programming should be able to try the library without knowing its internals or how this repository is built.

## Show the result first

1. Name the library and describe one concrete outcome in a sentence. Prefer “Turn a name into a greeting and skip blank names” to “A flexible string processing toolkit.”
2. Put a small, realistic input and its result near the top. For a library, show the public call a user would write in their own application. For a CLI, show the command and its output. Label a preview if it needs setup.
3. Give one path from installation to that result. Keep contribution steps, design history, release automation and long option lists below it. See the [worked example and sources](references/library-example.md).

## Make the first run reproducible

- Check the released manifest, public tests and `mise run blood -- show --sig --docs SYMBOL`. Confirm the actual package name, exported symbols, compatible compiler, required services and available tag. Distinguish unreleased behavior.
- Name the starting directory, tools and files the reader needs. In a workspace, run `pkg add` from the consuming member. Explain that `--path` locates a package inside the dependency repository. Use a published URL and tag when available. Clearly label local examples or substitutions.
- Give short, numbered actions with a filename, a complete example and the command to run it. Include the namespace and setup. Separate commands from output. Avoid shell prompts, unexplained placeholders, hidden state and ellipses in runnable code.
- Explain the first unfamiliar term where it appears. Describe what the caller gets back, including absent values or typed failures. Mention ownership, capabilities and side effects when they change what the reader must do.

## Help the reader adapt it

- Change one input and show how the result changes. Include a realistic edge case. For a common failure, name the symptom, likely cause and a concrete fix the reader can verify.
- Organize further examples by task, such as “Read several records.” Link to detailed API docs, examples, compatibility notes, help, contributing instructions and the license where they exist. Use relative links for repository files.
- Keep sentences short and headings descriptive. For a migration, show the old and new calls with the affected versions. Keep API details in `///` comments and implementation rationale in `//` comments.

## Verify the published instructions

Use a clean, separate consumer and follow the README in order. Run the exact code blocks with the documented version. Check the result and the edge case, or stdout, stderr and exit status for a CLI. Verify links and filenames. Prefer testing the README snippet directly in CI so a second copy cannot drift.

Before handing off, check that a newcomer can answer “Where do I run this?”, “What will I see?” and “What can I change?” Report any step you could not verify.
