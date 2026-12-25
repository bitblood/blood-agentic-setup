#!/usr/bin/env bash
# Generate every layout, run its gate, then update it from a newer template.
. "$(dirname "$0")/lib.sh"

project cli &
project cli-ws --defaults --data workspace=true &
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
    test "$("dist/$name" Ada)" = 'Hello, Ada!' || fail "$name binary"
    test "$(mise run dev Ada 2>/dev/null)" = 'Hello, Ada!' || fail "$name dev"
done
echo 'ok: the gate builds working binaries'

# The Linux release build needs no system libraries. It needs musl-dev.
if [[ $(uname -s) == Linux ]]; then
    for name in cli cli-ws; do
        cd "$tmp/$name"
        mise run build --target "$(uname -m)-unknown-linux-musl" >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail "$name musl"; }
        test "$("dist/$name" Ada)" = 'Hello, Ada!' || fail "$name musl binary"
        if ldd "dist/$name" >/dev/null 2>&1; then fail "$name needs system libraries"; fi
    done
    echo 'ok: self-contained Linux builds'
fi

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
(
    # A new computer or a CI machine starts with an empty cache.
    export BLOOD_CACHE_DIR="$tmp/fresh"
    if mise run check >/dev/null 2>&1; then fail 'the check works without fetching: drop blood pkg fetch'; fi
    mise run setup >"$tmp/log" 2>&1 && mise run check >>"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'dependencies on a new computer'; }
)
for workflow in ci release; do
    grep -A1 'blood pkg fetch' ".github/workflows/$workflow.yml" | grep -q 'mise run gate' || fail "$workflow does not fetch"
done
echo 'ok: tagged libraries install, also with an empty cache'

# Cleaning removes only this project's cache, or those of deleted projects.
cd "$tmp/lib"
store() { grep -lsF "\"physical_path\":\"$1\"" "$tmp"/cache/v1/ws/*/origin; }
store "$tmp/lib" >/dev/null && store "$tmp/lib-ws" >/dev/null || fail 'no cache to clean'
mkdir -p .blood
mise run clean >/dev/null 2>&1 || fail clean
if store "$tmp/lib" >/dev/null; then fail 'clean kept the cache'; fi
test ! -e .blood || fail 'clean kept .blood'
store "$tmp/lib-ws" >/dev/null || fail 'clean removed the cache of another project'
test -z "$(git status --porcelain)" || fail 'clean changed project files'
mise run gate >/dev/null 2>&1 || fail 'gate after clean'
mv "$tmp/lib-ws" "$tmp/moved"
mise run clean-cache >/dev/null 2>&1 || fail clean-cache
if store "$tmp/lib-ws" >/dev/null; then fail 'clean-cache kept a deleted project'; fi
store "$tmp/lib" >/dev/null && store "$tmp/cli-ws" >/dev/null || fail 'clean-cache removed a live project'
echo 'ok: clean and clean-cache'

# Existing projects keep their files and get what is missing.
blood() { (cd "$tmp/cli" && mise which blood); }
blood=$(blood)
mkdir "$tmp/old" && cd "$tmp/old"
"$blood" new my-app >/dev/null && "$blood" new --lib my_lib >/dev/null
"$blood" new --workspace ws >/dev/null && mkdir ws/apps && (cd ws/apps && "$blood" new tool >/dev/null)
sed -i.bak 's/members: \[\]/members: ["apps\/*"]/' ws/workspace.blood && rm ws/workspace.blood.bak
adopt() { bash "$root/setup.sh" . --defaults "$@" >"$tmp/log" 2>&1; }
for name in my-app my_lib ws; do
    cd "$tmp/old/$name"
    git init -q -b main; commit . 'feat: old'
    echo change >>AGENTS.md
    if adopt; then fail 'uncommitted changes accepted'; fi
    git checkout -q .
    if [[ $name == ws ]]; then adopt --data project_name=tool; else adopt; fi || { cat "$tmp/log"; fail "adopt $name"; }
    test -z "$(git diff --name-only)" || fail "setup changed files of $name"
    grep -q '  AGENTS.md.new' "$tmp/log" && test -f AGENTS.md.new || fail 'merge not explained'
    test -z "$(find . -name 'greeting*' -o -name 'LICENSE*')" || fail 'example or license added to existing code'
    mise run gate >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail "adopted $name gate"; }
    mv AGENTS.md.new AGENTS.md; mv .gitignore.new .gitignore; commit . 'chore: use the template'
    if adopt; then fail 'second setup accepted'; fi
done
test -x "$tmp/old/my-app/dist/my-app" && test -x "$tmp/old/ws/dist/tool" || fail 'adopted CLIs not built'

mkdir -p "$tmp/old/links/.agents/skills" "$tmp/old/links/.claude" && cd "$tmp/old/links"
echo '# Mine' >README.md; echo MIT >LICENSE.txt; mkdir .github; echo 'Be nice' >.github/CODE_OF_CONDUCT.md
ln -s ../.agents/skills .claude/skills; ln -s README.md CLAUDE.md
adopt || { cat "$tmp/log"; fail 'adopt a folder without code'; }
test "$(cat README.md)" = '# Mine' && test ! -e LICENSE && test ! -e README.md.new || fail 'README or license replaced'
test ! -e CODE_OF_CONDUCT.md && test "$(cat .github/CODE_OF_CONDUCT.md)" = 'Be nice' || fail 'code of conduct replaced'
test -L CLAUDE.md && test -L .claude/skills && test -f package.blood || fail 'links replaced or project missing'
grep -q 'Read `.agents' .agents/skills/bb-plan/SKILL.md && fail 'pointer written through a link'
echo 'ok: existing projects are set up without changing their files'

# Publishing the CLI can be added later and removed again.
cd "$tmp/cli"
update() { uvx --from copier==9.19.2 copier update --defaults --quiet "$@"; }
test ! -e install.sh || fail 'install.sh without release_cli'
commit . 'feat: library test'
update --data 'release_cli=[linux, macos]'
test -f install.sh && grep -q 'ubuntu-24.04-arm, macos-15' .github/workflows/release.yml || fail 'release_cli not added'
mise exec github:rhysd/actionlint@1.7.12 -- actionlint || fail 'release_cli workflows'
commit . 'feat: publish the CLI'
update
test -z "$(git status --porcelain)" || fail 'update forgot release_cli'
update --data 'release_cli=[]'
test ! -e install.sh || fail 'release_cli not removed'
if grep -qE 'macos|artifact' .github/workflows/release.yml; then fail 'CLI builds not removed'; fi
if bash "$root/setup.sh" "$tmp/bad" --data project_type=library --data 'release_cli=[linux]' >/dev/null 2>&1; then
    fail 'library with downloads accepted'
fi
echo 'ok: CLI publishing is added and removed by an update'

# A template update brings new shared files and keeps everything the project owns.
cd "$tmp/cli-ws"
printf '\n[tasks]\nmine = "echo my own task"\n' | sed '1,2d' >"$tmp/mine"
sed -i.bak "/^\[tasks\]/r $tmp/mine" mise.toml && rm mise.toml.bak
mkdir -p .mise/tasks && printf '#!/bin/sh\necho my script\n' >.mise/tasks/script && chmod +x .mise/tasks/script
echo 'Our own rule.' >>AGENTS.md
echo '/private/' >>.gitignore
echo 'Our own conduct.' >CODE_OF_CONDUCT.md
commit . 'feat: own tasks'
cp mise.toml "$tmp/mise.before"
cd "$tmp/template"
echo '# changed' >>template/mise.toml.jinja
sed -i.bak 's/^## Start$/## Start here/' template/AGENTS.md && rm template/AGENTS.md.bak
echo '/new-ignore/' | cat - template/.gitignore >x && mv x template/.gitignore
commit . update
cd "$tmp/cli-ws"
update
cmp mise.toml "$tmp/mise.before" || fail 'update changed mise.toml'
test "$(mise run mine 2>/dev/null)" = 'my own task' || fail 'own task'
test "$(mise run script 2>/dev/null)" = 'my script' || fail 'own script'
grep -q '^## Start here$' AGENTS.md || fail 'AGENTS.md was not updated'
grep -q 'Our own rule.' AGENTS.md || fail 'project rule lost'
test "$(cat CODE_OF_CONDUCT.md)" = 'Our own conduct.' || fail 'own code of conduct lost'
grep -q '^/new-ignore/$' .gitignore && grep -q '^/private/$' .gitignore || fail '.gitignore merge'
echo 'ok: update keeps own tasks, scripts and rules'
cd "$tmp/old/my-app"
update
grep -q '^## Start here$' AGENTS.md || fail 'adopted project was not updated'
test "$(git diff --name-only | sort | tr '\n' ' ')" = '.copier-answers.yml .gitignore AGENTS.md ' || fail 'update changed other files'
test -z "$(git status --porcelain | grep '^??')" || fail 'update added files'
echo 'ok: update of an adopted project'
