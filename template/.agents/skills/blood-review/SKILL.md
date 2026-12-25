---
name: blood-review
description: Review a Blood diff against the requested behavior, compatibility promises, capability limits and verification evidence.
---

# Review a change

Read the request and actual diff, including manifests and tests. Trace a representative successful call and a failure through the affected code. Check how a caller would detect the difference.

1. Compare behavior with the request. Look for missed edge cases, unrequested changes, incompatible public signatures, altered wire or disk formats and CLI stream or status changes.
2. Check ownership and failure paths. Inspect new copies, unchecked indices, narrowing conversions, silent `??` fallbacks and cleanup on early returns. For concurrent changes check blocked peers and cancellation.
3. Compare permissions and dependency pins. Explain which service needs each new grant, including transitive paths and test-only access.
4. Check user-facing changes have an accurate [changeset](../../../.changesets/README.md) and any required migration instructions.
5. Verify the tests would detect a broken implementation. Check the actual selection and the scope of the final gate. Call out unverified entry points or platforms.

Prioritize findings by observed impact. Cite a path and line, a triggering case and its consequence. Separate open questions from demonstrated issues. If no actionable issue was found, state the remaining coverage gaps. A review request alone does not call for edits.
