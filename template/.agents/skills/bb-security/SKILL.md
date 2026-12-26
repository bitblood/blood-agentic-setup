---
name: bb-security
description: Review what Blood code may access and trust. Use when adding a dependency, changing permissions, reading untrusted input, calling C code or handling secrets.
---

# Review a trust boundary

Follow one real input from where it enters to what it controls. Say what must happen when it is refused.

## Permissions

Read `package.blood`, `workspace.blood` and the `package.lock` diff together. The rules are in `blood guide packages`.

- **Write `caps` in every package.** Without it, a package's own code may use everything. `caps: []` allows nothing.
- `caps` does not limit what a caller passes in, and it says nothing about which files or hosts are used. Check those in code.
- Access only a test needs belongs in `test_caps`. Try a test provider such as `std.sys.MemFs` first.

## A new dependency

1. Look in `std` and the packages you already have first.
2. Preview it with `blood pkg add NAME --dry-run`. Name the feature behind each permission it asks for. Give it no more than that.
3. Use a tag or commit you have looked at, not a branch. Read the code of a small or unknown package.
4. Explain what else came along with `blood pkg why NAME`. C code (`allow_ffi`) needs its own reason; see `blood guide ffi`.

## Input and secrets

- Limit length, count and nesting before you reserve memory. Check the range before a conversion to a smaller integer.
- Use `std.SecureMap` when others choose the keys. Return a typed failure for bad input; do not trap.
- Do not build paths or commands from unchecked input.
- Keep secrets out of errors, logs, tests and command lines. Test with made-up values.
- Blood's crypto and TLS are unaudited. Tell the user before anything in production depends on them.

## Bound resource use

Limit total bytes in flight as well as task count. Include queued inputs, expanded data and retry buffers. Bound retries and waiting time. Check that cancellation releases resources. When a remote change may have succeeded, preserve that uncertainty and retry only if repeating the operation is safe.

## Prove it

Test one allowed and one refused case. Verify that local rejection precedes side effects and that errors reveal nothing private. Report what remains risky and for whom.
