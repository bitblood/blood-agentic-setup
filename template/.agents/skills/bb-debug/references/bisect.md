# Find the commit that introduced a failure

Use this when a case passed at an older revision and fails now. Bisecting checks out other commits, so start from a clean tree and get the user's agreement in a shared checkout.

Put the failing case in a new, untracked file such as `regression_integration_tests.blood` beside the package's sources, so it stays in place at every commit. Save this script outside the repository and replace `FILTER` with the test's name.

```sh
BLOOD_SKILL_SYNC=0 SETUP_CHECK=0 mise run setup || exit 125
status=0
mise run test -- -k 'FILTER' -x || status=$?
if [ "$status" = 2 ]; then exit 125; fi
exit "$status"
```

A failed test exits 1. Exit 2 means nothing ran, either because the code does not compile or because no test matched. Git treats both as bad, so without the 125 it can blame a commit that merely fails to build. Setup comes first because an older commit can pin another compiler.

Run the script once on the current commit and once on the old one. Expect 1 and then 0. Then let Git search.

```sh
git bisect start BAD GOOD
git bisect run bash /path/to/probe.sh
git bisect reset
```

Read the reported commit's diff and explain how it causes the symptom. If skipped commits leave several candidates, report the range.
