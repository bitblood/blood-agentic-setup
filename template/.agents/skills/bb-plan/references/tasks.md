# Split a spec into tasks

Each task delivers one behavior from input to output, fits in one fresh agent session and passes `mise run gate` on its own. Splitting by layer breaks that rule. In a CLI, a public function with a test but no caller fails lint as `unwired_export`, so add the function and its use together.

```markdown
- [ ] **1. Export one greeting.** `hello-tools --csv Ada` prints a header and one row.
  - Check: a CLI test compares stdout exactly.
  - Blocked by: none
- [ ] **2. Quote special characters.** A name containing a comma stays in one field.
  - Check: a test covers a comma and a double quote.
  - Blocked by: 1
```

- Put a refactor that makes the change easier first, as its own task with unchanged behavior.
- List only real blockers, so independent tasks stay visibly independent.
- For a change that breaks many callers, add the new form, move callers in groups, then remove the old form. Each group is a task.

Show the numbered list and ask whether any task should be split, merged or reordered before saving files or creating issues.
