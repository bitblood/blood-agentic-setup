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
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 CI=true BLOOD_DAEMON=0
unset BLOOD_SETUP_SOURCE
source_repo=$tmp/setup

if actionlint -version >/dev/null 2>&1; then
    lint=$(command -v actionlint)
else
    lint=$(mise where github:rhysd/actionlint@1.7.12)/actionlint
fi
"$lint" .github/workflows/*.yml
bash tests/skills.sh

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

mkdir "$source_repo"
cp -R copier.yml .github setup.sh template "$source_repo/"
git -C "$source_repo" init -q -b fixture
snapshot "$source_repo" "feat: fixture baseline"
printf 'uncommitted source\n' >"$source_repo/template/preview-only.txt"
expect_failure 'Choose a stable Git tag' "$source_repo/setup.sh" "$tmp/untagged" --data setup_repository=team/setup
test ! -e "$tmp/untagged"
git -C "$source_repo" tag v1.0.0
sha=$(git -C "$source_repo" rev-parse HEAD)
# Use the updater shipped in each legacy tag, including its Copier configuration.
for prior in v0.1.0 v0.2.0; do
    if git rev-parse --verify --quiet "refs/tags/$prior^{commit}" >/dev/null; then
        git -C "$source_repo" fetch -q --no-tags "$root" "refs/tags/$prior:refs/tags/$prior"
    else
        echo "Skipping the $prior migration fixture because its Git tag is unavailable." >&2
    fi
done
for kind in untouched generated handwritten; do
    legacy=v0.2.0
    if [[ $kind == untouched ]]; then legacy=v0.1.0; fi
    git -C "$source_repo" rev-parse --verify --quiet "refs/tags/$legacy" >/dev/null || continue
    "$source_repo/setup.sh" "$tmp/$kind" --vcs-ref "$legacy"
    (
        cd "$tmp/$kind"
        printf '# Changelog\n\n## 0.0.1\n\n- Preserve the original wording.\n' >CHANGELOG.md
        printf '\nProject-only instructions.\n' >>README.md
        snapshot . $'feat: original project\n\nCo-authored-by: Fixture_Name <tester@example.invalid>'
        if [[ $kind != untouched ]]; then
            .mise/tasks/contributors/update
            grep -qx -- '- Fixture' CONTRIBUTORS.md
            grep -Fxq -- '- Fixture&#95;Name' CONTRIBUTORS.md
            if [[ $kind == handwritten ]]; then
                printf '\nThank you to the design team.\n' >>CONTRIBUTORS.md
            fi
            snapshot . "chore: project credits"
            if [[ $kind == generated ]]; then
                git clone -q --no-hardlinks . "$tmp/edited-row"
            fi
        fi
        mise run setup:update
        grep -qx '_commit: v1.0.0' .copier-answers.yml
        git diff --exit-code HEAD -- CHANGELOG.md README.md src package.blood package.lock version.txt LICENSE
        cmp "$root/template/.changesets/README.md" .changesets/README.md
        test ! -e .github/workflows/contributors.yml
        test ! -e .mise/tasks/contributors/update
        if [[ $kind == handwritten ]]; then
            git diff --exit-code HEAD -- CONTRIBUTORS.md
        else
            test ! -e CONTRIBUTORS.md
        fi
        if [[ $kind == generated ]]; then
            # A manually rewritten name inside the old block must also be retained.
            cd "$tmp/edited-row"
            git show HEAD:CONTRIBUTORS.md | sed 's/Fixture&#95;Name/Fixture_Name/' >CONTRIBUTORS.md
            snapshot . 'docs: customize the managed row'
            cp "$tmp/generated/.copier-answers.yml" .
            ruby "$tmp/generated/.mise/retire-credits.rb"
            git diff --exit-code HEAD -- CONTRIBUTORS.md
        fi
    )
done
expect_failure 'Choose a stable Git tag' "$source_repo/setup.sh" "$tmp/untagged" --vcs-ref HEAD
"$source_repo/setup.sh" "$tmp/tagged" --data setup_repository=team/setup
grep -qx '_commit: v1.0.0' "$tmp/tagged/.copier-answers.yml"
grep -Fq "uses: team/setup/.github/workflows/blood-ci.yml@$sha" "$tmp/tagged/.github/workflows/ci.yml"
test ! -e "$tmp/tagged/preview-only.txt"
mv "$source_repo/template/preview-only.txt" "$tmp/"
for device in aux con nul prn com0 com9 lpt0 lpt9; do
    expect_failure 'This name is reserved' "$source_repo/setup.sh" "$tmp/$device"
done

generate() {
    local project=$tmp/$1
    shift
    "$source_repo/setup.sh" "$project" --vcs-ref v1.0.0 "$@"
    (
        cd "$project"
        snapshot . "feat: initial project"
        "$lint" .github/workflows/*.yml
        grep -Fq "vars.ENABLE_RELEASES == 'true'" .github/workflows/ci.yml
        test ! -e CONTRIBUTORS.md
        test ! -e .github/workflows/contributors.yml
        test ! -e .mise/tasks/contributors/update
        if git grep -qE 'contributors:update|ENABLE_CONTRIBUTORS|workflows/contributors\.yml'; then
            echo 'Generated files still reference the retired credits task or workflow.' >&2
            exit 1
        fi
        jq -e '.automerge == false' renovate.json >/dev/null
        # Official license from https://www.apache.org/licenses/LICENSE-2.0.txt
        printf '%s  LICENSE\n' cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30 \
            | shasum -a 256 -c -
        if [[ -d pkg ]]; then cmp LICENSE pkg/*/LICENSE; fi
        cmp "$source_repo/template/.agents/SOURCES.md" .agents/SOURCES.md
        if [[ "$project" == "$tmp/sample-cli" ]]; then
            echo corrupt >"$tmp/corrupt"
            expect_failure 'Checksum mismatch' env BLOOD_ARCHIVE="$tmp/corrupt" mise run setup
        fi
        mise run setup
        mise run release:preview -- --check
        mise run gate
        bash "$root/tests/skills.sh" "$PWD"
        if [[ -x .mise/tasks/build ]]; then
            mise run build
            name=${PWD##*/}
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
(cd "$tmp/workspace-cli" && bash "$root/tests/release-workflow.sh")
expect_failure 'Libraries have no binary' "$source_repo/setup.sh" "$tmp/bad-lib" \
    --data project_type=library --data distribute=true
expect_failure 'Refusing to overwrite' "$source_repo/setup.sh" "$tmp/sample-cli"

# The common lifecycle tests and Blood-specific metadata checks both run offline.
ruby tests/release.rb "$tmp/sample-cli"
ruby tests/package-release.rb "$tmp/sample-cli" "$tmp/workspace-lib"

# Simulate a remote source entirely offline by restricting Git to a file
# transport and redirecting that one fixture URL to a local repository.
(
    export BLOOD_SETUP_SOURCE=https://example.invalid/team/setup.git
    export GIT_CONFIG_COUNT=1 GIT_ALLOW_PROTOCOL=file
    export GIT_CONFIG_KEY_0="url.file://$source_repo.insteadOf" GIT_CONFIG_VALUE_0="$BLOOD_SETUP_SOURCE"
    "$source_repo/setup.sh" "$tmp/portable" --data setup_repository=team/setup --data project_license=
    cd "$tmp/portable"
    test ! -e LICENSE
    printf 'Project terms\n' > LICENSE
    snapshot . "feat: portable project"
    jq -e '.packageRules[] | select(.matchManagers == ["copier"]) | .enabled == true' \
        renovate.json >/dev/null
    grep -Fq "uses: team/setup/.github/workflows/blood-release.yml@$sha" .github/workflows/ci.yml
    "$lint" .github/workflows/*.yml
)

test -f "$tmp/sample-cli/.github/workflows/blood-ci.yml"
test -f "$tmp/sample-cli/.github/workflows/blood-release.yml"
test ! -e "$tmp/workspace-lib/.github/workflows/blood-ci.yml"
grep -Fq "uses: example/setup/.github/workflows/blood-ci.yml@$sha" "$tmp/workspace-lib/.github/workflows/ci.yml"
grep -Fq 'binary: "workspace-cli"' "$tmp/workspace-cli/.github/workflows/ci.yml"
grep -Fq 'library: "workspace_lib"' "$tmp/workspace-lib/.github/workflows/ci.yml"
grep -Fq 'package-path: "pkg/workspace-lib"' "$tmp/workspace-lib/.github/workflows/ci.yml"
jq -e '.packageRules[] | select(.matchManagers == ["copier"]) | .enabled == false' \
    "$tmp/sample-cli/renovate.json" >/dev/null
cd "$tmp/sample-cli"
BLOOD_SKILL_EXAMPLES=1 bash "$root/tests/skills.sh" "$PWD"

# First release with an explicit minor choice. Verify a later entry survives upgrades.
test ! -e .release-please-manifest.json
test ! -e release-please-config.json
mkdir -p .changesets
printf '%s\n' '---' 'type: feature' 'breaking: false' '---' '' 'Introduce the greeting CLI.' > .changesets/initial.md
snapshot . "feat: greeting"
ruby .github/release/release.rb prepare minor
snapshot . "chore: release 0.1.0"
mise run release:preview -- --verify v0.1.0
expect_failure 'mismatch' mise run release:preview -- --verify v0.2.0
git tag v0.1.0
printf '%s\n' '---' 'type: fix' 'breaking: false' '---' '' 'Improve the project defaults.' > .changesets/defaults.md
printf '\n// Local change\n' >>src/main.blood
printf '\nProject-only instruction\n' >>AGENTS.md
printf '\n/local-cache/\n' >>.gitignore
printf '\nProject attribution\n' >>LICENSE
printf '# Local acknowledgements\n' >CONTRIBUTORS.md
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
snapshot "$source_repo" "feat: improve guide"
git -C "$source_repo" tag v1.1.0

mise run setup:check
test -z "$(git status --porcelain)"
mise run setup:update
grep -qx '_commit: v1.1.0' .copier-answers.yml
grep -qx 'Project-only instruction' AGENTS.md
grep -qx 'Updated shared instruction' AGENTS.md
grep -qx '/local-cache/' .gitignore
grep -qx '// Local change' src/main.blood
git diff --exit-code HEAD -- LICENSE version.txt package.blood package.lock .changesets/defaults.md CHANGELOG.md CONTRIBUTORS.md
grep -qx 'New release file' .agents/revision.txt
snapshot . "chore: update project template"
mise run setup:update
test -z "$(git status --porcelain)"

cd "$tmp/workspace-lib"
mise run setup:update -- v1.1.0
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
