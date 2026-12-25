#!/usr/bin/env bash
# Generate every layout, run its gate, then update it from a newer template.
. "$(dirname "$0")/lib.sh"

project cli &
project cli-ws --data workspace=true &
project lib --data project_type=library &
project lib-ws --data project_type=library --data workspace=true &
wait

for name in cli cli-ws lib lib-ws; do
    cd "$tmp/$name"
    if grep -rnE '\{%|\{\{ [a-z_]+' --exclude-dir=.git . | grep -v '\${{'; then fail "$name has unrendered template code"; fi
    for skill in .claude/skills/bb-*/; do
        test -f ".agents/skills/$(basename "$skill")/SKILL.md" || fail "$skill points nowhere"
    done
    mise exec github:rhysd/actionlint@1.7.12 -- actionlint || fail "$name workflows"
    mise run gate >"$tmp/$name.log" 2>&1 || { cat "$tmp/$name.log"; fail "$name gate"; }
    test -z "$(git status --porcelain)" || fail "$name gate changed files"
    echo "ok: $name gate, $(git ls-files | wc -l | tr -d ' ') files"
done

for name in cli cli-ws; do
    cd "$tmp/$name"
    mise run build >"$tmp/$name.log" 2>&1 || { cat "$tmp/$name.log"; fail "$name build"; }
    test "$("dist/$name" Ada)" = 'Hello, Ada!' || fail "$name binary"
done
echo 'ok: binaries run'

# Bad code fails the checks, and the hook from setup stops the commit.
cd "$tmp/cli"
mise run setup >/dev/null 2>&1 || fail setup
test -f .agents/skills/blood/SKILL.md || fail 'Blood skill missing'
rejected() { # NAME TASK
    if mise run "$2" >"$tmp/log" 2>&1; then fail "$2 accepts $1"; fi
    if git commit -qam bad >/dev/null 2>&1; then fail "hook accepts $1"; fi
    git checkout -q HEAD -- .
}
printf '\nfn unused() -> u64 { 1 }\n' >>greeting.blood
rejected 'unused code' bandage
printf '\npub enum CliError { Bad }\n' >>greeting.blood
rejected 'a repeated name (cli.CliError)' lint
grep -q lex_stutter_error "$tmp/log" || { cat "$tmp/log"; fail 'naming rule not reported'; }
{
    printf '\nfn deep(x: u64) -> u64 {\n'
    for i in $(seq 30); do echo "    if x > $i { if x == $((i + 100)) { return $i } }"; done
    printf '    x\n}\n'
} >>greeting.blood
sed -i.bak 's/^    let clean = name.trim()$/&\n    if deep(clean.len()) == 7 { return .None }/' greeting.blood && rm greeting.blood.bak
mise run check >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'complexity example does not compile'; }
rejected 'complex code' bandage
grep -q deep "$tmp/log" || { cat "$tmp/log"; fail 'complexity not reported'; }
echo '' >>README.md && git commit -qam 'docs: fine' || fail 'hook rejects good code'
echo 'ok: bad code is rejected by the checks and the hook'

# Another project can install both kinds of library from a tag.
git -C "$tmp/lib" tag v1.0.0
git -C "$tmp/lib-ws" tag v1.0.0
cd "$tmp/cli"
mise exec -- blood pkg add "file://$tmp/lib" --tag v1.0.0 --name lib >/dev/null
mise exec -- blood pkg add "file://$tmp/lib-ws" --tag v1.0.0 --name lib_ws --path pkg/lib_ws >/dev/null
cat >library_integration_tests.blood <<'B'
namespace cli

test "tagged libraries" {
    assert lib.greeting("Ada") == .Some("Hello, Ada!")
    assert lib_ws.greeting("Ada") == .Some("Hello, Ada!")
}
B
mise run test -k 'tagged libraries' -x 2>&1 | grep -q 'passed=1 failed=0' || fail 'tagged libraries'
echo 'ok: tagged libraries install'

# A template update brings new shared files and keeps everything the project owns.
cd "$tmp/cli-ws"
printf '\n[tasks]\nmine = "echo my own task"\n' | sed '1,2d' >"$tmp/mine"
sed -i.bak "/^\[tasks\]/r $tmp/mine" mise.toml && rm mise.toml.bak
mkdir -p .mise/tasks && printf '#!/bin/sh\necho my script\n' >.mise/tasks/script && chmod +x .mise/tasks/script
echo 'Our own rule.' >>AGENTS.md
echo '/private/' >>.gitignore
commit . 'feat: own tasks'
cp mise.toml "$tmp/mise.before"
cd "$tmp/template"
echo '# changed' >>template/mise.toml.jinja
sed -i.bak 's/^## Start$/## Start here/' template/AGENTS.md && rm template/AGENTS.md.bak
echo '/new-ignore/' | cat - template/.gitignore >x && mv x template/.gitignore
commit . update && git tag v0.2.0
cd "$tmp/cli-ws"
uvx --from copier==9.19.2 copier update --defaults --quiet
cmp mise.toml "$tmp/mise.before" || fail 'update changed mise.toml'
test "$(mise run mine 2>/dev/null)" = 'my own task' || fail 'own task'
test "$(mise run script 2>/dev/null)" = 'my script' || fail 'own script'
grep -q '^## Start here$' AGENTS.md || fail 'AGENTS.md was not updated'
grep -q 'Our own rule.' AGENTS.md || fail 'project rule lost'
grep -q '^/new-ignore/$' .gitignore && grep -q '^/private/$' .gitignore || fail '.gitignore merge'
echo 'ok: update keeps own tasks, scripts and rules'
