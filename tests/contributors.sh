#!/usr/bin/env bash
# Run in the setup repository. Histories and writes stay in a private fixture.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
export GIT_COMMITTER_NAME=Maintainer GIT_COMMITTER_EMAIL=maintainer@example.invalid
export MISE_TRUSTED_CONFIG_PATHS="$tmp"
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_CONFIG_COUNT

ruby -ryaml - "$root/template/.github/workflows/contributors.yml" <<'RUBY'
workflow = YAML.safe_load(File.read(ARGV[0]))
events = workflow.fetch("on") { workflow.fetch(true) }
raise unless events.keys.sort == %w[push workflow_dispatch] && events.dig("push", "paths-ignore") == ["CONTRIBUTORS.md"]
job = workflow.fetch("jobs").fetch("credits")
condition = job.fetch("if")
raise unless condition.include?("github.ref_type == 'branch'") && condition.include?("github.ref_name == github.event.repository.default_branch")
raise unless condition.include?("vars.ENABLE_CONTRIBUTORS == 'true'")
raise unless workflow["permissions"] == {} && job["permissions"] == {"contents"=>"write", "pull-requests"=>"write"}
checkout, render, pr = job.fetch("steps")
raise unless checkout.fetch("uses").match?(/\Aactions\/checkout@[a-f0-9]{40}\z/)
raise unless checkout.dig("with", "fetch-depth") == 0 && checkout.dig("with", "persist-credentials") == false
raise unless render.fetch("run").include?(".mise/tasks/contributors/update")
raise unless pr["if"] == "steps.credits.outputs.changed == 'true'"
raise unless pr.fetch("uses").match?(/\Apeter-evans\/create-pull-request@[a-f0-9]{40}\z/)
settings = pr.fetch("with")
raise unless settings["add-paths"] == "CONTRIBUTORS.md" && settings["branch"] == "automation/contributors"
raise unless settings["base"] == '${{ github.event.repository.default_branch }}' && checkout.dig("with", "ref") == settings["base"]
raise unless settings["author"].start_with?("github-actions[bot]") && settings["commit-message"].start_with?("chore(contributors): ")
RUBY

update=.mise/tasks/contributors/update
expect_exit() {
    expected=$1
    shift
    actual=0
    "$@" >"$tmp/output" 2>&1 || actual=$?
    if [[ $actual != "$expected" ]]; then
        cat "$tmp/output" >&2
        echo "Expected exit $expected, got $actual for $*" >&2
        exit 1
    fi
}
commit_as() {
    GIT_AUTHOR_NAME=$1 GIT_AUTHOR_EMAIL=$2 git commit -q --allow-empty -m 'feat: add a fixture' -m "${3:-}"
}

git init -qb fixture "$tmp/project"
cd "$tmp/project"
mkdir -p .mise/tasks
cp -R "$root/template/.mise/tasks/contributors" .mise/tasks/
cp "$root/template/CONTRIBUTORS.md" .
test -x "$update"
expect_exit 2 "$update"
grep -q 'Commit the project' "$tmp/output"
printf '\nPrivate acknowledgements kept here.\n' >> CONTRIBUTORS.md
printf '%s\n' 'Alice <alice@example.invalid> <alternate@example.invalid>' > .mailmap
git add .
commit_as 'Alice' alice@example.invalid 'Co-authored-by: Béla <bela@example.invalid>
Co-authored-by: Alias <alternate@example.invalid>
Co-authored-by: renovate[bot] <100+renovate[bot]@users.noreply.github.com>
Co-authored-by: malformed'
commit_as 'Alice alias' alternate@example.invalid 'co-AUTHORED-by: Alice <alice@example.invalid>'
commit_as 'Åce' ace@example.invalid
commit_as 'github-actions[bot]' ci@example.invalid
commit_as 'Automation' '101+dependabot[bot]@users.noreply.github.com'
commit_as 'renovate' automation@example.invalid
commit_as 'Eve@example.invalid' different@example.invalid
commit_as 'Sam [X](docs) *Bold* & Co' sam@example.invalid
commit_as 'Sam' sam@example.invalid
commit_as 'Sam' sam@example.invalid
commit_as 'Zoe [X](docs) *Bold* & Co' zoe@example.invalid
commit_as 'alice' duplicate@example.invalid
git switch -qc unmerged
commit_as 'Should Stay Hidden' pending@example.invalid
git switch -q fixture

cp CONTRIBUTORS.md "$tmp/original"
expect_exit 1 "$update" --check
cmp "$tmp/original" CONTRIBUTORS.md
mise run contributors:update
mise run contributors:update -- --check
cat > "$tmp/expected" <<'CREDITS'
<!-- BEGIN MANAGED contributors -->
- Alice
- Béla
- Sam
- Zoe &#91;X&#93;&#40;docs&#41; &#42;Bold&#42; &#38; Co
- Åce
<!-- END MANAGED contributors -->
CREDITS
sed -n '/^<!-- BEGIN MANAGED contributors -->$/,/^<!-- END MANAGED contributors -->$/p' CONTRIBUTORS.md >"$tmp/actual"
cmp "$tmp/expected" "$tmp/actual"
grep -qx 'Private acknowledgements kept here.' CONTRIBUTORS.md
cp CONTRIBUTORS.md "$tmp/current"
(
    # Local Git preferences must not change UTF-8 names or hide co-authors.
    export GIT_CONFIG_COUNT=2
    export GIT_CONFIG_KEY_0=i18n.logOutputEncoding GIT_CONFIG_VALUE_0=ISO-8859-1
    export GIT_CONFIG_KEY_1=trailer.separators GIT_CONFIG_VALUE_1='='
    if [[ $(git config --get trailer.separators) != '=' ]]; then
        # Older Git releases ignore GIT_CONFIG_COUNT. Configure the fixture only.
        git config --local i18n.logOutputEncoding ISO-8859-1
        git config --local trailer.separators '='
    fi
    "$update" --check
)
"$update" >/dev/null
cmp "$tmp/current" CONTRIBUTORS.md
test "$(git status --porcelain)" = ' M CONTRIBUTORS.md'

# Updates also work on manually maintained documents with no final newline.
printf '# Existing credits\r\n\r\nKeep this text.' > CONTRIBUTORS.md
"$update" >/dev/null
"$update" --check >/dev/null
ruby -e 'text = File.binread("CONTRIBUTORS.md"); raise unless text.start_with?("# Existing credits\r\n\r\nKeep this text.\r\n") && !text.gsub("\r\n", "").include?("\n")'

for text in '<!-- BEGIN MANAGED contributors -->' '<!-- END MANAGED contributors -->' \
    '<!-- END MANAGED contributors -->\n<!-- BEGIN MANAGED contributors -->' \
    '<!-- BEGIN MANAGED contributors -->\n<!-- BEGIN MANAGED contributors -->\n<!-- END MANAGED contributors -->'; do
    printf '%b\n' "$text" > CONTRIBUTORS.md
    cp CONTRIBUTORS.md "$tmp/invalid"
    expect_exit 2 "$update"
    cmp "$tmp/invalid" CONTRIBUTORS.md
done
mv CONTRIBUTORS.md "$tmp/moved"
ln -s "$tmp/current" CONTRIBUTORS.md
expect_exit 2 "$update"
git clone -q --depth=1 "file://$PWD" "$tmp/shallow"
cd "$tmp/shallow"
expect_exit 2 "$update"
grep -q 'full history' "$tmp/output"
git diff --exit-code
echo "Verified contributors, aliases, co-authors, output safety, full history and PR settings."
