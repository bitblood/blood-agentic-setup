# A first library example

This example uses two local projects from the Blood template. The library lives in
`small-lib/` and has a Git tag named `v0.1.0`. The app lives beside it in
`sample-app/`. Both use the same pinned compiler. For a published README, use the
real release URL and tag so users only need their own app.

## Greet a customer

Use `small_lib.greeting(" Ada ")` to turn a name from a form into
`"Hello, Ada!"`. The library trims extra spaces. If the customer left the
name blank, it gives you no greeting, so you can skip that line.

1. Open the `sample-app/` directory in your terminal. Once you have reviewed
   and trusted its mise configuration, install the library in the app.

   ```sh
   mise run setup
   library=$(cd ../small-lib && pwd -P)
   mise run blood -- pkg add "file://$library" --tag v0.1.0 --name small_lib
   ```

2. Save this test as `customer_integration_tests.blood`. The first line names the app.
   The prefix `small_lib` identifies the package you just added.

   ```blood
   namespace sample_app

   test "greet a customer" {
       assert small_lib.greeting(" Ada ") == .Some("Hello, Ada!")
       assert small_lib.greeting("   ") == .None
   }
   ```

3. Run the test from `sample-app/`.

   ```sh
   mise run test -- -k 'greet a customer' -x
   ```

You should see one passing test. The function returns a value without printing
it. `.Some` holds the greeting and `.None` means the input was blank.
Try changing `Ada` to `Jože` in both the input and the expected greeting,
then run the test again.

If the test runner finds no matching tests, check that the filename ends in
`_tests.blood` and that the text after `-k` matches the test name. List the
matches with `mise run test -- -k 'greet a customer' --list`.

## Why this order works

- [GitHub's README guide](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-readmes) covers purpose, getting started, help and links to other files.
- [Robillard and DeLine's study of API learning](https://www.microsoft.com/en-us/research/publication/field-study-api-learning-obstacles/) connects examples to the scenarios developers need to solve.
- [Google's sample code guide](https://developers.google.com/tech-writing/two/sample-code) explains how prerequisites, execution steps and expected results make examples usable.
- [Diátaxis on tutorials](https://diataxis.fr/tutorials/) describes giving learners an early result and a sequence of small actions.
- The [Rust regex README](https://github.com/rust-lang/regex#usage) shows a useful progression from one match to several. The [Serde JSON README](https://github.com/serde-rs/json) explains which approach fits each task.
