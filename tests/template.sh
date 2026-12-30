#!/usr/bin/env bash
# Generate a CLI and a library, run its gate, then update it from a newer template.
. "$(dirname "$0")/lib.sh"

. "$root/tests/skills.sh"
. "$root/tests/workspace.sh"

project cli &
project lib --data project_type=library &
wait

for name in cli lib; do
    cd "$tmp/$name"
    test -s LICENSE && test -z "$(find pkg -name LICENSE)" || fail "$name should have a license only at the root"
    if grep -rnE '\{%|\{\{ [a-z_]+' --exclude-dir=.git . | grep -v '\${{'; then fail "$name has unrendered template code"; fi
    test -f .claude/skills/bb-git/SKILL.md || fail "missing Git skill"
    check_skills
    mise exec github:rhysd/actionlint@1.7.12 -- actionlint || fail "$name workflows"
    mise run gate >"$tmp/$name.log" 2>&1 || { cat "$tmp/$name.log"; fail "$name gate"; }
    test -z "$(git status --porcelain)" || fail "$name gate changed files"
    echo "ok: $name gate, $(git ls-files | wc -l | tr -d ' ') files"
done

# Exercise the PR annotations against the clean library commit.
cd "$tmp/lib"
sed 's/caps: \[\]/caps: [.Stdio]/' pkg/lib/package.blood >"$tmp/manifest"
cp "$tmp/manifest" pkg/lib/package.blood
printf '\npub fn extra() -> u64 { 42 }\n' >>pkg/lib/greeting.blood
BANDAGE_BASE=HEAD mise exec -- bandage audit --format github --fail-on never >"$tmp/audit"
for rule in new-access untested-change; do
    grep -q "^::warning .*$rule" "$tmp/audit" || { cat "$tmp/audit"; fail "missing $rule annotation"; }
done
git restore pkg/lib/package.blood pkg/lib/greeting.blood
echo 'ok: Bandage annotates new permissions and untested functions'

cd "$tmp/cli"
test "$(dist/cli Ada)" = 'Hello, Ada!' || fail binary
test "$(mise run dev Ada 2>/dev/null)" = 'Hello, Ada!' || fail dev
test "$(mise run dev 'Ada Smith' 2>/dev/null)" = 'Hello, Ada Smith!' || fail 'dev lost quoting'
test "$(mise run dev -- --help 2>/dev/null)" = 'Hello, --help!' || fail 'dev lost flags'
if (cd "$tmp/lib" && mise tasks | grep -Eq '^(dev|build)( |$)'); then fail 'library has CLI tasks'; fi
echo 'ok: the gate builds working binaries'

# The Linux release build needs no system libraries. It needs musl-dev.
if [[ $(uname -s) == Linux ]]; then
    mise run build --target "$(uname -m)-unknown-linux-musl" >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail musl; }
    test "$(dist/cli Ada)" = 'Hello, Ada!' || fail 'musl binary'
    if ldd dist/cli >/dev/null 2>&1; then fail 'the binary needs system libraries'; fi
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
printf '\nfn unused() -> u64 { 1 }\n' >>pkg/cli/greeting.blood
rejected 'unused code' bandage
printf '\npub enum CliError { Bad }\n' >>pkg/cli/greeting.blood
rejected 'a repeated name (cli.CliError)' lint
grep -q lex_stutter_error "$tmp/log" || { cat "$tmp/log"; fail 'naming rule not reported'; }
{
    printf '\nfn deep(x: u64) -> u64 {\n'
    for i in $(seq 30); do echo "    if x > $i { if x == $((i + 100)) { return $i } }"; done
    printf '    x\n}\n'
} >>pkg/cli/greeting.blood
sed -i.bak 's/^    let clean = name.trim()$/&\n    if deep(clean.len()) == 7 { return .None }/' pkg/cli/greeting.blood && rm pkg/cli/greeting.blood.bak
mise run check >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'complexity example does not compile'; }
rejected 'complex code' bandage
grep -q deep "$tmp/log" || { cat "$tmp/log"; fail 'complexity not reported'; }
sed -i.bak 's/^    let clean = name.trim()$/    if name.len() > 20 { return .Some(name[0..20].clone()) }\n&/' pkg/cli/greeting.blood && rm pkg/cli/greeting.blood.bak
mise run check >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'utf8-slice example does not compile'; }
rejected 'UTF-8 byte slice' bandage
grep -q utf8-slice "$tmp/log" || { cat "$tmp/log"; fail 'utf8-slice not reported'; }
echo '' >>README.md && git commit -qam 'docs: fine' || fail 'hook rejects good code'
echo 'ok: bad code is rejected by the checks and the hook'

# Another project can install a library from a tag.
git -C "$tmp/lib" tag v1.0.0
cd "$tmp/cli/pkg/cli"
mise exec -- blood pkg add "file://$tmp/lib" --tag v1.0.0 --name lib --path pkg/lib >/dev/null
cat >library_integration_tests.blood <<'B'
namespace cli

test "tagged library" {
    assert lib.greeting("Ada") == .Some("Hello, Ada!")
}
B
cd "$tmp/cli"
mise run test -k 'tagged library' -x 2>&1 | grep -q 'passed=1 failed=0' || fail 'tagged library'
commit . 'feat: library test'
(
    # A new computer or a CI machine starts with an empty cache.
    export BLOOD_CACHE_DIR="$tmp/fresh"
    git clone -q . "$tmp/fresh-cli"
    cd "$tmp/fresh-cli"
    mise run setup >"$tmp/log" 2>&1 && mise run check >>"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'dependencies on a new computer'; }
)
for workflow in ci release; do
    grep -A1 'blood pkg fetch' ".github/workflows/$workflow.yml" | grep -q 'mise run gate' || fail "$workflow does not fetch"
done
echo 'ok: a tagged library installs, also with an empty cache'

# A library can grow into a mixed workspace without changing any tasks.
cp -R "$tmp/lib" "$tmp/two" && cd "$tmp/two/pkg"
mise exec -- blood new --lib extra >/dev/null && mise exec -- blood new my-tool >/dev/null
cd ..
mise run gate >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'gate with more packages'; }
test ! -e dist || fail 'library gate built a CLI'
test "$(mise exec -- blood run my_tool.main 2>/dev/null)" = 'hello from my_tool' || fail 'explicit CLI entry'
mise exec -- blood build my_tool.main -o dist/my-tool || fail 'explicit build'
test "$(dist/my-tool)" = 'hello from my_tool' || fail 'explicit binary'
mise exec -- blood new --lib apps/misplaced >/dev/null
if mise run gate >"$tmp/log" 2>&1; then fail 'gate missed a misplaced package'; fi
grep -q 'apps/misplaced/package.blood.*outside pkg/' "$tmp/log" || { cat "$tmp/log"; fail 'wrong directory not explained'; }
rm -r apps
printf '\ntest "extra fails" { assert 1 == 2 }\n' >>pkg/extra/extra_tests.blood
sed -i.bak '1s/^/namespace extra\n/' pkg/extra/extra_tests.blood && rm pkg/extra/extra_tests.blood.bak
if mise run test >"$tmp/log" 2>&1; then fail 'a new package is not tested'; fi
grep -q 'extra fails' "$tmp/log" || { cat "$tmp/log"; fail 'a new package is not tested'; }
echo 'ok: new packages in pkg/ are part of the gate'

project hello-tools
cd "$tmp/hello-tools"
grep -q 'name: "hello_tools"' pkg/hello-tools/package.blood || fail 'CLI manifest name'
grep -q 'entry: "hello_tools.main"' pkg/hello-tools/package.blood || fail 'CLI entry'
mise run build >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'hyphenated build'; }
test "$(dist/hello-tools Ada)" = 'Hello, Ada!' || fail 'hyphenated binary'
project text-tools --data project_type=library
cd "$tmp/text-tools"
grep -q 'name: "text_tools"' pkg/text-tools/package.blood || fail 'library manifest name'
grep -q -- '--name text_tools --path pkg/text-tools' README.md || fail 'library install path'
grep -Fq 'public_packages = ["text_tools"]' bandage.toml || fail 'public package name'
echo 'ok: hyphenated folders and binaries, underscored packages'

# Cleaning removes only this project's cache, or those of deleted projects.
cd "$tmp/lib"
store() { grep -lsF "\"physical_path\":\"$1\"" "$tmp"/cache/v1/ws/*/origin; }
store "$tmp/lib" >/dev/null && store "$tmp/two" >/dev/null || fail 'no cache to clean'
mkdir -p .blood
mise run clean >/dev/null 2>&1 || fail clean
if store "$tmp/lib" >/dev/null; then fail 'clean kept the cache'; fi
test ! -e .blood || fail 'clean kept .blood'
store "$tmp/two" >/dev/null || fail 'clean removed the cache of another project'
test -z "$(git status --porcelain)" || fail 'clean changed project files'
mise run gate >/dev/null 2>&1 || fail 'gate after clean'
mv "$tmp/two" "$tmp/moved"
mise run clean-cache >/dev/null 2>&1 || fail clean-cache
if store "$tmp/two" >/dev/null; then fail 'clean-cache kept a deleted project'; fi
store "$tmp/lib" >/dev/null && store "$tmp/cli" >/dev/null || fail 'clean-cache removed a live project'
echo 'ok: clean and clean-cache'

# Existing projects keep their files and get what is missing.
blood() { (cd "$tmp/cli" && mise which blood); }
blood=$(blood)
mkdir "$tmp/old" && cd "$tmp/old"
"$blood" new my-app >/dev/null && "$blood" new --lib my_lib >/dev/null
"$blood" new --workspace ws >/dev/null && mkdir ws/pkg && (cd ws/pkg && "$blood" new tool >/dev/null)
sed -i.bak 's/members: \[\]/members: ["pkg\/**"]/' ws/workspace.blood && rm ws/workspace.blood.bak
mkdir ws/pkg/tool/nested
sed 's/^namespace tool$/namespace tool.nested/' ws/pkg/tool/main.blood >ws/pkg/tool/nested/main.blood
rm ws/pkg/tool/main.blood
sed -i.bak 's/tool.main/tool.nested.main/' ws/pkg/tool/package.blood && rm ws/pkg/tool/package.blood.bak
adopt() { bash "$root/setup.sh" . --defaults "$@" >"$tmp/log" 2>&1; }
check_workspace
check_adoption_edges
for name in my-app my_lib ws; do
    cd "$tmp/old/$name"
    git init -q -b main; commit . 'feat: old'
    echo change >>AGENTS.md
    if adopt; then fail 'uncommitted changes accepted'; fi
    git checkout -q .
    adopt || { cat "$tmp/log"; fail "adopt $name"; }
    test -z "$(git diff --name-only)" || fail "setup changed files of $name"
    if grep -q 'No package is called' "$tmp/log"; then fail "$name not recognized"; fi
    if [[ $name == ws ]]; then ! grep -q 'move its files' "$tmp/log"; else grep -q "move its files to pkg/${name//_/-} " "$tmp/log"; fi ||
        { cat "$tmp/log"; fail 'pkg/ not explained'; }
    grep -q '  AGENTS.md.new' "$tmp/log" && test -f AGENTS.md.new || fail 'merge not explained'
    test -z "$(find . -name 'greeting*' -o -name 'LICENSE*')" || fail 'example or license added to existing code'
    mise run gate >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail "adopted $name gate"; }
    mv AGENTS.md.new AGENTS.md; mv .gitignore.new .gitignore; commit . 'chore: use the template'
    if adopt; then fail 'second setup accepted'; fi
done
test -x "$tmp/old/my-app/dist/my-app" && test -x "$tmp/old/ws/dist/tool" || fail 'adopted CLIs not built'

mkdir "$tmp/old/unrelated" && cd "$tmp/old/unrelated"
cp -R "$tmp/text-tools/pkg" "$tmp/text-tools/workspace.blood" .
adopt || { cat "$tmp/log"; fail 'adopt library workspace'; }
grep -q 'project_type: library' .copier-answers.yml && grep -q 'project_name: text-tools' .copier-answers.yml || fail 'library guessed to be a CLI'
mise run gate >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'single library workspace'; }
test ! -e dist || fail 'built a library'

mkdir "$tmp/old/partial" && cd "$tmp/old/partial"
cp -R "$tmp/text-tools/pkg" .
adopt || { cat "$tmp/log"; fail 'adopt pkg/ without workspace.blood'; }
cmp workspace.blood "$tmp/text-tools/workspace.blood" || fail 'missing workspace'
test ! -e pkg/partial && test ! -e README.md && test ! -e LICENSE || fail 'added a starter project over existing packages'
grep -q 'project_type: library' .copier-answers.yml || fail 'did not recognize existing pkg/'
mise run gate >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'gate with a restored workspace'; }

mkdir "$tmp/old/mixed" && cd "$tmp/old/mixed"
cp -R "$tmp/text-tools/pkg" "$tmp/text-tools/workspace.blood" .
cp -R "$tmp/hello-tools/pkg/hello-tools" pkg/
adopt --data=project_name=text-tools || { cat "$tmp/log"; fail 'choose a package by name'; }
grep -q 'project_type: library' .copier-answers.yml || fail 'wrong package selected'
mise run gate >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'gate with an adopted mixed workspace'; }
test ! -e dist || fail 'library selection built a CLI'
test "$(mise exec -- blood run hello_tools.main -- Ada 2>/dev/null)" = 'Hello, Ada!' || fail 'explicit mixed workspace CLI'

mkdir -p "$tmp/old/links/.agents/skills" "$tmp/old/links/.claude" && cd "$tmp/old/links"
echo '# Mine' >README.md; echo MIT >LICENSE.txt; mkdir .github; echo 'Be nice' >.github/CODE_OF_CONDUCT.md
ln -s ../.agents/skills .claude/skills; ln -s README.md CLAUDE.md
adopt || { cat "$tmp/log"; fail 'adopt a folder without code'; }
test "$(cat README.md)" = '# Mine' && test ! -e LICENSE && test ! -e README.md.new || fail 'README or license replaced'
test ! -e CODE_OF_CONDUCT.md && test "$(cat .github/CODE_OF_CONDUCT.md)" = 'Be nice' || fail 'code of conduct replaced'
test -L CLAUDE.md && test -L .claude/skills && test -f pkg/links/package.blood || fail 'links replaced or project missing'
grep -q 'Read `.agents' .agents/skills/bb-plan/SKILL.md && fail 'pointer written through a link'
echo 'ok: existing projects are set up without changing their files'

# Publishing the CLI can be added later and removed again.
cd "$tmp/cli"
update() { uvx --from copier==9.19.2 copier update --defaults --quiet "$@"; }
test ! -e install.sh || fail 'install.sh without release_cli'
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
cd "$tmp/cli"
printf 'mine = "echo my own task"\ndev = "echo local override"\n' >"$tmp/mine"
sed -i.bak "/^\[tasks\]/r $tmp/mine" mise.toml && rm mise.toml.bak
mkdir -p .mise/tasks && printf '#!/bin/sh\necho my script\n' >.mise/tasks/script && chmod +x .mise/tasks/script
echo 'Our own rule.' >>AGENTS.md
echo '/private/' >>.gitignore
echo 'Our own conduct.' >CODE_OF_CONDUCT.md
commit . 'feat: own tasks'
cp mise.toml "$tmp/mise.before"
cp .github/workflows/ci.yml "$tmp/ci.before"
cd "$tmp/template"
echo '# changed' >>template/mise.toml
echo '# changed' >>template/.github/workflows/ci.yml
echo '# shared change' >>template/.mise/config.toml.jinja
sed -i.bak 's/^## Start$/## Start here/' template/AGENTS.md && rm template/AGENTS.md.bak
echo '/new-ignore/' | cat - template/.gitignore >x && mv x template/.gitignore
commit . update
cd "$tmp/cli"
update
cmp mise.toml "$tmp/mise.before" || fail 'update changed mise.toml'
cmp .github/workflows/ci.yml "$tmp/ci.before" || fail 'update changed ci.yml'
grep -q '^# shared change$' .mise/config.toml || fail 'shared tasks were not updated'
test "$(mise run dev 2>/dev/null)" = 'local override' || fail 'project task did not override the shared task'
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
test "$(git diff --name-only | LC_ALL=C sort | tr '\n' ' ')" = '.copier-answers.yml .gitignore .mise/config.toml AGENTS.md ' || fail 'update changed other files'
test -z "$(git status --porcelain | grep '^??')" || fail 'update added files'
echo 'ok: update of an adopted project'
