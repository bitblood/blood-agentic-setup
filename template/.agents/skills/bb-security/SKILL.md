---
name: bb-security
description: Assess a Blood dependency, capability grant, input limit, native interface or sensitive data handling. Use when deciding what a package should be allowed to do.
---

# Review a trust boundary

Trace a concrete input from its source to the operation it controls. Compare the previous and proposed access. For each new grant, identify the caller, service, provider and dependency path. State what should happen when the operation is denied.

For example, the starter CLI needs `.Env` and `.Stdio` to read arguments and print. The library that formats a name can keep `caps: []`. If a test needs a file, check whether a test provider and test-only grants suffice before changing production access.

- Review `package.blood`, the workspace root if present, and `package.lock` together. Check the [permission model](references/packages.md) for transitive grants, test privileges and FFI. A capability declaration alone does not establish path, network destination or data access policy.
- Validate length, sign and upper bounds before converting integers or reserving storage. Integer conversions can wrap. Check UTF-8 boundaries and nesting depth. Use typed failures for invalid inputs. Use `std.SecureMap` for untrusted keys and bound the number of entries.
- Keep secrets out of errors, fixtures, traces and command lines. Test diagnostics with synthetic values and verify redaction. Avoid passing unchecked paths or arguments across host boundaries.
- Keep native calls isolated and document ownership, lifetime, accepted sizes and error handling. Use `mise run blood -- guide ffi` to check the contract.
- Upstream warns against production use of its unaudited crypto and TLS packages. State the limitation explicitly and surface any production dependency for review.

Verify a permitted case and a rejected case with controlled providers. For a rejected operation, check that it leaves the protected resource unchanged and the diagnostic reveals no sensitive data. Report residual risk in terms of the affected callers and permissions.
