# Write a one-page spec

Summarize what the conversation and code already settle. Ask only about a choice that changes what callers see. Leave out a section that has nothing to say.

```markdown
# Export greetings as CSV

## Problem
Who is stuck, what they try today and why it falls short.

## Examples
The exact call or command, its input and its result. Include a failure with its error or exit status.

## Contract
Public signatures or CLI output, `needs`, `fails`, new capabilities and compatibility promises.

## Tests
The boundary to test, preferably one that exists, and what it cannot catch.

## Decisions
What was chosen and why. Mark open questions with **Open**.

## Out of scope
Related work this leaves alone.

## Tasks
```

Name modules and symbols rather than file paths or line numbers, which go stale. Include code only when it states a decision more precisely than prose, such as an enum of allowed states.

Fill in **Tasks** using [the task format](tasks.md).
