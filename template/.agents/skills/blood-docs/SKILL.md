---
name: blood-docs
description: Write or verify Blood API documentation, README usage, runnable examples or migration instructions against a pinned release.
---

# Make the example runnable

Read the manifest and confirm the installed signature with `mise run blood -- show --sig --docs SYMBOL`. State the input, ownership transfer, required services, typed failures and result that matter to the caller. Use `///` for API documentation and `//` for implementation rationale.

Choose a small example that a reader can run from a named directory. Include prerequisite setup, a successful invocation and an expected failure. Exercise commands in an isolated generated project. For a library, turn the public example into a sibling test or a separate consumer. State any dependency, package path or capability required.

For CLI examples capture stdout, stderr and status separately. For a migration, show the behavior before and after, identify the affected version and verify the updated instructions on the target pin. Distinguish tested environments from those still awaiting validation.
