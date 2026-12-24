---
name: blood-security
description: Review a Blood capability change, untrusted input boundary, new dependency, native interface or handling of sensitive data.
---

# Review a trust boundary

Trace a concrete input from its source to the resource it controls. Identify the least access the operation needs and the expected failure when the resource is unavailable.

- Review `package.blood`, the workspace root if present, and `package.lock` together. Check the [permission model](../blood/references/packages.md) for transitive grants, test privileges and FFI. A capability declaration alone does not establish path, network destination or data access policy.
- Validate length, sign and upper bounds before converting integers or reserving storage. Integer conversions can wrap. Check UTF-8 boundaries and nesting depth. Use typed failures for invalid inputs. Use `std.SecureMap` for untrusted keys and bound the number of entries.
- Keep secrets out of errors, fixtures, traces and command lines. Test diagnostics with synthetic values and verify redaction. Avoid passing unchecked paths or arguments across host boundaries.
- Keep native calls isolated and document ownership, lifetime, accepted sizes and error handling. Use `mise run blood -- guide ffi` to check the contract.
- Upstream warns against production use of its unaudited crypto and TLS packages. State the limitation explicitly and surface any production dependency for review.

Use local controlled providers for rejection and resource-limit tests. Explain residual risk in terms of actual callers, data and permissions.
