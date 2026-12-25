# Distinguish an omitted name from a blank one

The starter CLI defaults to `world` only when there is no argument. A user who passes spaces should get a diagnostic. Testing just the return code would also accept the usage error for too many arguments.

In a generated `sample-app` CLI, append this test to `main_tests.blood` beside `main.blood` (under `apps/sample-app/` in a workspace). Keep the existing namespace line only once. For a different project, use its namespace and actual contract.

```blood
namespace sample_app

test "blank argument reports a missing name" {
    provide { std.sys.Env.Test, std.sys.Stdio.Capture } {
        std.sys.Env.Test.push_arg("   ")
        assert main()? == 2
        assert std.sys.Stdio.Capture.stdout_text()?.is_empty()
        assert std.sys.Stdio.Capture.stderr_text()? == "Expected a non-empty name.\n"
    }
}
```

Run from the root. The first command checks the selection. The second runs the case.

```sh
mise run test -- -k 'blank argument reports a missing name' --list
mise run test -- -k 'blank argument reports a missing name' -x
```

Expect one passing test on the unmodified starter. The test drives the real `main` with an in-memory argument list and captured output. If it fails, run the sibling `greeting rejects blank input` test. A passing library test narrows the search to how the CLI reads the argument or handles `.None`.

For the process check, run `mise run gate` and then `dist/sample-app "   "`. Expect status 2, empty stdout and the diagnostic above on stderr. Run `dist/sample-app` with no arguments as a control. Expect status 0 and `Hello, world!` on stdout.
