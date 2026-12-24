---
name: blood-plan
description: Break a multi-step Blood feature or migration into a reviewable implementation plan with observable acceptance criteria.
---

# Plan around a working example

Begin with a realistic input, the expected result and one hard failure. For a CLI include output streams and exit status. For a package include a caller and its failure handling.

Check the affected signatures, callers, manifests and existing tests. Identify whether the change affects persisted data, permissions, a release contract or other repositories. Resolve questions from the source first. Ask the owner only about consequential decisions the evidence cannot settle.

Start with the smallest path through the real interface. For each further step name the behavior it adds, the relevant files, required earlier changes and a test or command that can establish success. Mark any work requiring separate authorization, such as a toolchain upgrade or a remote operation.

A plan can stay in the response unless a durable artifact is requested. For a settled local fix, go directly to a regression test when implementation is in scope.
