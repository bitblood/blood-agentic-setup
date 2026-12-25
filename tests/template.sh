#!/usr/bin/env bash
# Test uncommitted changes with temporary tags, never in the supplied project.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$root"
tmp=$(mktemp -d)
tmp=$(cd "$tmp" && pwd -P)
cleanup() {
    # Release archives ship read-only compiler directories.
    find "$tmp" -type d -exec chmod u+w {} +
    rm -rf "$tmp"
}
trap cleanup EXIT
export MISE_TRUSTED_CONFIG_PATHS="$tmp"
# The installer test redirects the real Bitblood URL to disposable tags.
export COPIER_CACHE_DIR="$tmp/copier-cache"
export GIT_CONFIG_GLOBAL="$tmp/gitconfig" GIT_CONFIG_NOSYSTEM=1 CI=true BLOOD_DAEMON=0
source_repo=$tmp/setup
export BLOOD_SETUP_SOURCE="$source_repo"

if actionlint -version >/dev/null 2>&1; then
    lint=$(command -v actionlint)
else
    lint=$(mise where github:rhysd/actionlint@1.7.12)/actionlint
fi
"$lint" .github/workflows/*.yml
bash tests/skills.sh
bash tests/structure.sh

snapshot() {
    git -C "$1" add --all
    git -C "$1" diff --cached --check
    git -C "$1" -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm "$2"
}

expect_failure() {
    local expected=$1
    shift
    if "$@" >"$tmp/failure.log" 2>&1 || ! grep -Fq "$expected" "$tmp/failure.log"; then
        cat "$tmp/failure.log" >&2
        echo "Expected rejection containing '$expected'" >&2
        exit 1
    fi
}

# Redirect the exact upstream URL to a separate dev branch. Keep these tests
# independent of changes to the live skill or availability of GitHub.
upstream_repo=$tmp/blood-upstream
upstream_skill=$upstream_repo/skills/blood
mkdir -p "$upstream_skill/examples/cli" "$upstream_skill/references"
git -C "$upstream_repo" init -q -b dev
git -C "$upstream_repo" config uploadpack.allowFilter true
git config --file "$GIT_CONFIG_GLOBAL" "url.file://$upstream_repo.insteadOf" https://github.com/anomalyco/blood.git
printf '%s\n' '---' 'name: blood' 'description: Fixture skill' '---' 'Example' >"$upstream_skill/SKILL.md"
echo example >"$upstream_skill/examples/cli/main.blood"
echo first >"$upstream_skill/references/first.md"
echo unrelated >"$upstream_repo/other"
snapshot "$upstream_repo" 'test: upstream skill'

mkdir "$source_repo"
cp -R copier.yml .github setup.sh template "$source_repo/"
test "$(grep -Eo 'copier==[0-9.]+' setup.sh)" = "$(grep -Eo 'copier==[0-9.]+' template/.mise/copier)"
git -C "$source_repo" init -q -b fixture
snapshot "$source_repo" "feat: fixture baseline"
printf 'uncommitted source\n' >"$source_repo/template/preview-only.txt"
expect_failure 'Choose a stable Git tag' "$source_repo/setup.sh" "$tmp/untagged" --data setup_repository=team/setup
test ! -e "$tmp/untagged"
git -C "$source_repo" tag v1.0.0
sha=$(git -C "$source_repo" rev-parse HEAD)
expect_failure 'Choose a stable Git tag' "$source_repo/setup.sh" "$tmp/untagged" --vcs-ref HEAD
"$source_repo/setup.sh" "$tmp/tagged" --data setup_repository=team/setup
grep -qx '_commit: v1.0.0' "$tmp/tagged/.copier-answers.yml"
grep -Fq "uses: team/setup/.github/workflows/blood-ci.yml@$sha" "$tmp/tagged/.github/workflows/ci.yml"
test ! -e "$tmp/tagged/preview-only.txt"
mv "$source_repo/template/preview-only.txt" "$tmp/"
for device in aux con nul prn com0 com9 lpt0 lpt9; do
    expect_failure 'This name is reserved' "$source_repo/setup.sh" "$tmp/$device"
done
expect_failure 'Separate words' "$source_repo/setup.sh" "$tmp/mixed--separators"
expect_failure 'member path follows' "$source_repo/setup.sh" "$tmp/custom" --data member_path=custom
"$source_repo/setup.sh" "$tmp/test_service" --data workspace=true --data distribute=true
grep -Fq 'name: "test-service"' "$tmp/test_service/apps/test-service/package.blood"
grep -Fq 'binary: "test-service"' "$tmp/test_service/.github/workflows/ci.yml"
grep -Fq 'dist/test-service' "$tmp/test_service/.mise/tasks/build"

generate() {
    local project=$tmp/$1
    shift
    "$source_repo/setup.sh" "$project" --vcs-ref v1.0.0 "$@"
    (
        cd "$project"
        test ! -e .agents/skills/blood
        test ! -e .claude/skills/blood
        snapshot . "feat: initial project"
        git check-ignore -q plans/example.md
        "$lint" .github/workflows/*.yml
        grep -Fq "vars.ENABLE_RELEASES == 'true'" .github/workflows/ci.yml
        grep -Fq 'mise run gate' .github/PULL_REQUEST_TEMPLATE.md
        grep -Fq '.changesets/' .github/PULL_REQUEST_TEMPLATE.md
        ruby -ryaml -e '
          ARGV.each do |path|
            fields = YAML.safe_load(File.read(path).split(/^---$/, 3).fetch(1))
            abort path if fields.fetch("name").empty? || fields.fetch("about").empty?
          end
        ' .github/ISSUE_TEMPLATE/{bug_report,feature_request}.md
        jq -e '.automerge == false' renovate.json >/dev/null
        # Official license from https://www.apache.org/licenses/LICENSE-2.0.txt
        printf '%s  LICENSE\n' cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30 \
            | shasum -a 256 -c -
        if [[ -d pkg ]]; then cmp LICENSE pkg/*/LICENSE; fi
        if [[ -d apps ]]; then cmp LICENSE apps/*/LICENSE; fi
        test ! -d src
        test ! -d "apps/${PWD##*/}/src"
        test ! -d pkg/workspace_lib/src
        if [[ "$project" == "$tmp/sample-cli" ]]; then
            echo corrupt >"$tmp/corrupt"
            expect_failure 'Checksum mismatch' env BLOOD_ARCHIVE="$tmp/corrupt" mise run setup
        fi
        mise run setup
        diff -r "$upstream_skill" .agents/skills/blood
        snapshot . "chore: install the official skill"
        git ls-files --error-unmatch .agents/skills/blood/examples/cli/main.blood .claude/skills/blood/SKILL.md
        name=${PWD##*/}
        [[ $(mise run bandage -- --version) == 'bandage 0.1.0' ]]
        mise run bandage -- --format json >"$tmp/bandage.json"
        jq -e '.summary.files > 0 and .findings == []' "$tmp/bandage.json" >/dev/null
        mise run bandage -- trace "${name//-/_}.greeting" >"$tmp/trace"
        if [[ -x .mise/tasks/build ]]; then
            grep -Fxq 'public_packages = []' bandage.toml
            grep -Fq "${name//-/_}.main" "$tmp/trace"
        else
            grep -Fxq "public_packages = [\"${name//-/_}\"]" bandage.toml
        fi
        mise run release:preview -- --check
        mise run lint:structure | grep -F '0 errors, 0 warnings'
        mise run gate
        bash "$root/tests/skills.sh" "$PWD"
        if [[ -x .mise/tasks/build ]]; then
            mise run build
            [[ $(dist/"$name" Ada) == 'Hello, Ada!' ]]
        else
            test ! -d dist
        fi
        test -z "$(git status --porcelain)"
    )
}

generate sample-cli
generate sample-lib --data project_type=library
generate workspace-cli --data workspace=true --data distribute=true
generate workspace-lib --data project_type=library --data workspace=true --data setup_repository=example/setup
(
    cd "$tmp/workspace-cli"
    mkdir pkg
    cp -R "$tmp/workspace-lib/pkg/workspace_lib" pkg/
    mise run gate
    mv pkg/workspace_lib/greeting.blood pkg/workspace_lib/GreetingService.blood
    expect_failure 'GreetingService.blood: error: use snake_case' mise run gate
    mv pkg "$tmp/mixed-library"
    test -z "$(git status --porcelain)"
)
expect_failure 'Libraries have no binary' "$source_repo/setup.sh" "$tmp/bad-lib" \
    --data project_type=library --data distribute=true
expect_failure 'Refusing to overwrite' "$source_repo/setup.sh" "$tmp/sample-cli"

# The common lifecycle tests and Blood-specific metadata checks both run offline.
ruby tests/release.rb "$tmp/sample-cli"
ruby tests/package-release.rb "$tmp/sample-cli" "$tmp/workspace-lib" "$tmp/workspace-cli"
(cd "$tmp/workspace-cli" && bash "$root/tests/release-workflow.sh")

# Exercise the public installer URL and the source saved for updates offline.
upstream=https://github.com/bitblood/blood-agentic-setup.git
use_hosted_fixture() {
    unset BLOOD_SETUP_SOURCE
    export GIT_CONFIG_COUNT=1 GIT_ALLOW_PROTOCOL=file
    export GIT_CONFIG_KEY_0="url.file://$source_repo.insteadOf" GIT_CONFIG_VALUE_0="$upstream"
}
(
    use_hosted_fixture
    cd "$tmp"
    bash -s -- portable --data setup_repository=bitblood/blood-agentic-setup --data project_license= < "$source_repo/setup.sh"
    cd portable
    grep -Fxq "_src_path: $upstream" .copier-answers.yml
    test ! -e LICENSE
    printf 'Project terms\n' > LICENSE
    snapshot . "feat: portable project"
    jq -e '.packageRules[] | select(.matchManagers == ["copier"]) |
        .enabled == true and .matchFileNames == [".copier-answers.yml"] and
        .groupName == "Bitblood template" and .separateMajorMinor == false and
        .schedule == ["* * * * 1"] and .updateNotScheduled == false' renovate.json >/dev/null
    jq -e '.packageRules[] | select(.matchManagers == ["github-actions"]) |
        .enabled == false and (.matchFileNames | index(".github/workflows/ci.yml") != null)' renovate.json >/dev/null
    jq -e '.packageRules[] | select(.matchManagers == ["mise"]) |
        .enabled == false and .matchPackageNames == ["anveld-dev/bandage"]' renovate.json >/dev/null
    grep -Fq "uses: bitblood/blood-agentic-setup/.github/workflows/blood-release.yml@$sha" .github/workflows/ci.yml
    "$lint" .github/workflows/*.yml
)

test -f "$tmp/sample-cli/.github/workflows/blood-ci.yml"
test -f "$tmp/sample-cli/.github/workflows/blood-release.yml"
test ! -e "$tmp/workspace-lib/.github/workflows/blood-ci.yml"
grep -Fq "uses: example/setup/.github/workflows/blood-ci.yml@$sha" "$tmp/workspace-lib/.github/workflows/ci.yml"
test -f "$tmp/workspace-cli/apps/workspace-cli/main_tests.blood"
test -f "$tmp/workspace-lib/pkg/workspace_lib/greeting_tests.blood"
grep -Fq 'package-path: "apps/workspace-cli"' "$tmp/workspace-cli/.github/workflows/ci.yml"
grep -Fq 'binary: "workspace-cli"' "$tmp/workspace-cli/.github/workflows/ci.yml"
grep -Fq 'library: "workspace_lib"' "$tmp/workspace-lib/.github/workflows/ci.yml"
grep -Fq 'package-path: "pkg/workspace_lib"' "$tmp/workspace-lib/.github/workflows/ci.yml"
jq -e '.packageRules[] | select(.matchManagers == ["copier"]) | .enabled == false' \
    "$tmp/sample-cli/renovate.json" >/dev/null
cd "$tmp/sample-cli"
# Each top-level if contributes one point of cognitive complexity.
for points in 50 51; do
    awk -v n="$points" 'BEGIN {
        print "namespace sample_cli\n\npub fn route(x: u32) -> u32 {"
        for (i=1; i<=n; i++) print "    if x == " i " { return " i " }"
        print "    0\n}"
    }' >probe.blood
    mise run bandage -- complexity --format json >"$tmp/complexity.json"
    if ((points == 50)); then
        jq -e '.findings == []' "$tmp/complexity.json" >/dev/null
    else
        jq -e 'any(.findings[]; .name == "sample_cli.route" and .rule == "high-complexity" and .severity == "warn")' \
            "$tmp/complexity.json" >/dev/null
    fi
done
rm probe.blood

# The local gate reports what CI would, without failing on advisory complexity.
awk 'BEGIN {
    print "namespace sample_cli\n\npub fn route(x: u32) -> u32 {"
    for (i=1; i<=51; i++) print "    if x == " i " { return " i " }"
    print "    0\n}"
}' >route.blood
printf 'namespace sample_cli\n\ntest "unknown routes return zero" { assert route(99) == 0 }\n' >route_tests.blood
ruby -pi -e 'sub(/^    0$/, "    if route(99) == 1 { return 1 }\n    0")' main.blood
mise run gate >"$tmp/gate.log" 2>&1 || { cat "$tmp/gate.log" >&2; exit 1; }
grep -Fq 'cognitive complexity 51, over the limit of 50' "$tmp/gate.log"
rm route.blood route_tests.blood
git restore main.blood
echo 'No front matter' >.changesets/broken.md
expect_failure '.changesets/broken.md: expected type' mise run gate
rm .changesets/broken.md
test -z "$(git status --porcelain)"

# Exercise the exact PR command with a real merge base and a newly dead function.
audit=$(ruby -ryaml -e '
  steps = YAML.safe_load(File.read(ARGV[0])).fetch("jobs").fetch("verify").fetch("steps")
  puts steps.find { |s| s["name"] == "Check for new Bandage findings" }.fetch("run")
' .github/workflows/blood-ci.yml)
base=$(git rev-parse HEAD)
BASE=$base bash -ec "$audit"
printf '\npriv fn abandoned() -> u8 { 1 }\n' >>greeting.blood
expect_failure 'unused-function' env BASE="$base" bash -ec "$audit"
mise run bandage -- audit --base HEAD --format json --fail-on never >"$tmp/new.json"
jq -e 'any(.findings[]; .name == "sample_cli.abandoned" and .rule == "unused-function")' "$tmp/new.json" >/dev/null
git restore greeting.blood
BASE=$base bash -ec "$audit"
BLOOD_SKILL_EXAMPLES=1 bash "$root/tests/skills.sh" "$PWD"
mise run agent:sync-skill -- --check
printf '\nLocal changes\n' >> .agents/skills/blood/SKILL.md
expect_failure 'differs from anomalyco/blood' mise run agent:sync-skill -- --check
expect_failure 'Commit or stash' mise run setup
grep -qx 'Local changes' .agents/skills/blood/SKILL.md
git restore .agents/skills/blood/SKILL.md
# An outage keeps the existing copy. A first setup still needs the download.
mv "$upstream_repo" "$tmp/unreachable"
mise run setup >"$tmp/outage.log" 2>&1 || { cat "$tmp/outage.log" >&2; exit 1; }
grep -Fq 'Keeping the existing Blood skill' "$tmp/outage.log"
git diff --exit-code HEAD
expect_failure 'Could not download the Blood skill' mise run agent:sync-skill
rm -r .claude/skills/blood
expect_failure 'Could not download the Blood skill' mise run setup
git restore .claude/skills/blood
mv "$tmp/unreachable" "$upstream_repo"
echo second >"$upstream_skill/references/second.md"
git -C "$upstream_repo" rm -q skills/blood/references/first.md
sed 's/Fixture skill/New skill/' "$upstream_skill/SKILL.md" >"$tmp/new-skill"
mv "$tmp/new-skill" "$upstream_skill/SKILL.md"
snapshot "$upstream_repo" 'test: change upstream skill independently of compiler'
BLOOD_OFFLINE=1 mise run setup
BLOOD_SKILL_SYNC=0 mise run setup
expect_failure 'differs from anomalyco/blood' mise run agent:sync-skill -- --check
git diff --exit-code HEAD
mise run setup
diff -r "$upstream_skill" .agents/skills/blood
grep -qx 'description: New skill' .claude/skills/blood/SKILL.md
snapshot . 'chore: refresh upstream guidance'
ln -s ../SKILL.md "$upstream_skill/examples/link"
snapshot "$upstream_repo" 'test: unexpected upstream symlink'
expect_failure 'Invalid skills/blood tree' mise run agent:sync-skill
expect_failure 'Invalid skills/blood tree' mise run setup
git diff --exit-code HEAD
git -C "$upstream_repo" rm -q skills/blood/examples/link
echo third >"$upstream_skill/examples/cli/main.blood"
snapshot "$upstream_repo" 'test: update nested example'
# Refresh an uncommitted copy nobody edited. Protect it once someone does.
mise run setup
test -n "$(git status --porcelain)"
echo fourth >"$upstream_skill/examples/cli/main.blood"
snapshot "$upstream_repo" 'test: move upstream before the copy is committed'
mise run setup
diff -r "$upstream_skill" .agents/skills/blood
printf '\nLocal changes\n' >>.agents/skills/blood/SKILL.md
echo fifth >"$upstream_skill/examples/cli/main.blood"
snapshot "$upstream_repo" 'test: move upstream after a local edit'
expect_failure 'Commit or stash' mise run setup
grep -qx 'Local changes' .agents/skills/blood/SKILL.md
git restore .agents/skills/blood .claude/skills/blood
test -z "$(git status --porcelain)"

# First release with an explicit minor choice. Verify a later entry survives upgrades.
mkdir -p .changesets
printf '%s\n' '---' 'type: feature' 'breaking: false' '---' '' 'Introduce the greeting CLI.' > .changesets/initial.md
snapshot . "feat: greeting"
ruby .github/release/release.rb prepare minor
snapshot . "chore: release 0.1.0"
mise run release:preview -- --verify v0.1.0
expect_failure 'mismatch' mise run release:preview -- --verify v0.2.0
git tag v0.1.0
printf '%s\n' '---' 'type: fix' 'breaking: false' '---' '' 'Improve the project defaults.' > .changesets/defaults.md
printf '\n// Local change\n' >>main.blood
printf '\nProject-only instruction\n' >>AGENTS.md
printf '\n/local-cache/\n' >>.gitignore
ruby -pi -e 'sub(/^max = 50$/, "max = 18")' bandage.toml
grep -Fxq 'max = 18' bandage.toml
printf '\n# Local tooling policy\n' >>mise.toml
printf '\n# Reviewed by the project\n' >>.mise/blood.sha256
printf '\nProject attribution\n' >>LICENSE
echo 'Project PR guide' >.github/PULL_REQUEST_TEMPLATE.md
echo 'Project issue guide' >.github/ISSUE_TEMPLATE/bug_report.md
expect_failure 'clean working tree' mise run setup:update
snapshot . "feat: customize project"
mise run release:preview >"$tmp/preview"
grep -Fq 'Improve the project defaults.' "$tmp/preview"
if grep -Fq 'Introduce the greeting CLI.' "$tmp/preview"; then exit 1; fi
test -z "$(git status --porcelain)"

awk '{print} /<!-- BEGIN MANAGED blood-agentic-setup -->/ {print "Updated shared instruction"}' \
    "$source_repo/template/AGENTS.md" >"$tmp/guide"
mv "$tmp/guide" "$source_repo/template/AGENTS.md"
printf 'New release file\n' >"$source_repo/template/.agents/revision.txt"
# Changed template defaults apply only to new projects. Use nonexistent pins
# so any accidental tool upgrade fails before the gate can silently pass.
(
    cd "$source_repo/template"
    ruby -pi -e 'gsub(/toolchain: "0\.0\.22"/, %q(toolchain: "9.9.9"))' */package.blood.jinja *workspace.blood*
    ruby -pi -e 'gsub(/blood-0\.0\.22-/, "blood-9.9.9-")' .mise/blood.sha256
    ruby -pi -e 'gsub(/0\.1\.0/, "9.9.9")' mise.toml
    echo '# New default' >>bandage.toml.jinja
    echo 'New template README' >> README.md.jinja
    echo '{"lexicon":false}' >blood-lint.json
    echo '{}' >renovate.json.jinja
    echo 'New default PR' >>.github/PULL_REQUEST_TEMPLATE.md
    echo 'New default bug report' >>.github/ISSUE_TEMPLATE/bug_report.md
    echo '# Shared task revision' >>.mise/tasks/test
)
snapshot "$source_repo" "feat: improve guide"
git -C "$source_repo" tag v1.1.0

check_ownership() {
    git diff --exit-code HEAD -- mise.toml bandage.toml .mise/blood.sha256 package.blood workspace.blood \
        pkg apps blood-lint.json renovate.json README.md .github/PULL_REQUEST_TEMPLATE.md .github/ISSUE_TEMPLATE
    grep -qx '# Shared task revision' .mise/tasks/test
}

# Direct Copier updates (including Renovate) must preserve both edits and deletions.
(
    cd "$tmp/tagged"
    ruby -pi -e 'gsub("0.0.22", "0.0.20")' package.blood .mise/blood.sha256
    ruby -pi -e 'gsub("0.1.0", "0.0.9")' mise.toml
    rm README.md bandage.toml .github/ISSUE_TEMPLATE/feature_request.md
    mv greeting.blood message.blood
    mv greeting_tests.blood message_tests.blood
    snapshot . 'chore: choose tool versions and remove starter files'
    .mise/copier update --defaults --skip-answered --conflict inline
    check_ownership
    for path in README.md bandage.toml .github/ISSUE_TEMPLATE/feature_request.md greeting.blood greeting_tests.blood; do
        test ! -e "$path"
    done
    git diff --exit-code HEAD -- message.blood message_tests.blood
)

(
    use_hosted_fixture
    cd "$tmp/portable"
    mise run setup:check
    test -z "$(git status --porcelain)"
    mise run setup:update
    check_ownership
    diff -r "$upstream_skill" .agents/skills/blood
    grep -Fxq "_src_path: $upstream" .copier-answers.yml
    grep -qx '_commit: v1.1.0' .copier-answers.yml
    grep -qx 'New release file' .agents/revision.txt
    grep -Fq "uses: bitblood/blood-agentic-setup/.github/workflows/blood-ci.yml@$(git -C "$source_repo" rev-parse HEAD)" .github/workflows/ci.yml
)

mise run setup:check
test -z "$(git status --porcelain)"
mise run setup:update
check_ownership
diff -r "$upstream_skill" .agents/skills/blood
grep -qx '_commit: v1.1.0' .copier-answers.yml
grep -qx 'Project-only instruction' AGENTS.md
grep -qx 'Updated shared instruction' AGENTS.md
grep -qx '/local-cache/' .gitignore
grep -qx '// Local change' main.blood
git diff --exit-code HEAD -- LICENSE version.txt package.blood package.lock bandage.toml .changesets/defaults.md CHANGELOG.md
grep -qx 'New release file' .agents/revision.txt
snapshot . "chore: update project template"
echo fourth >"$upstream_skill/examples/cli/main.blood"
snapshot "$upstream_repo" 'test: update skill with no new template tag'
mise run setup:update
diff -r "$upstream_skill" .agents/skills/blood
snapshot . "chore: refresh skill only"
test -z "$(git status --porcelain)"

cd "$tmp/workspace-lib"
mise run setup:update -- v1.1.0
check_ownership
new_sha=$(git -C "$source_repo" rev-parse HEAD)
grep -Fq "uses: example/setup/.github/workflows/blood-ci.yml@$new_sha" .github/workflows/ci.yml
"$lint" .github/workflows/*.yml

# If both sides changed the same line, the updater must stop for manual review.
cd "$tmp/sample-cli"
echo 'Local revision' >.agents/revision.txt
snapshot . "chore: edit shared file locally"
echo 'Upstream revision' >"$source_repo/template/.agents/revision.txt"
snapshot "$source_repo" "chore: edit shared file upstream"
git -C "$source_repo" tag v1.2.0
expect_failure 'Resolve template conflicts' mise run setup:update
grep -qx 'Local revision' .agents/revision.txt
grep -qx 'Upstream revision' .agents/revision.txt
echo 'Verified Blood presets, workflow modes, license, preview, upgrades and conflict handling.'
