#!/usr/bin/env bash
# Export actual tagged Git trees. File URLs exercise Blood's package fetcher
# without a hosted repository, a push, or a connection to a package registry.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$(pwd -P)
temp=$(mktemp -d "${TMPDIR:-/tmp}/blood-consumer.XXXXXXXX")
trap 'find "$temp" -type d -exec chmod u+w {} + && rm -rf "$temp"' EXIT
temp=$(cd "$temp" && pwd -P)
mkdir "$temp/source"
cp -R copier.yml setup.sh template .github "$temp/source/"
export CI=true MISE_TRUSTED_CONFIG_PATHS="$temp" BLOOD_DAEMON=0 BLOOD_SKILL_SYNC=0
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
export BLOOD_SETUP_SOURCE="$temp/source"

snapshot() {
    git -C "$1" add .
    git -C "$1" -c user.name='Local fixture' -c user.email='test@example.invalid' \
        commit -qm "$2"
    git -C "$1" tag v0.1.0
}
git -C "$temp/source" init -q -b fixture
snapshot "$temp/source" 'feat: provide a tagged template'
tag_library() {
    local repo="$1" name="$2" workspace="$3"
    "$temp/source/setup.sh" "$temp/$repo" --data project_type=library \
        --data "project_name=$name" --data "workspace=$workspace"
    snapshot "$temp/$repo" 'feat: expose greeting'
}
tag_library small-lib small-lib false
tag_library data-tools small-work true

# Compile the examples readers copy, so edits to the Markdown get tested.
extract_blood_example() {
    awk '/^ *```blood$/ { code = index($0, "`"); next }
         code && /^ *```$/ { exit }
         code { print substr($0, code) }' "$1" > "$2"
    test -s "$2"
}

check_consumer() (
    local workspace="$1" member=.
    if [[ $workspace == true ]]; then member=apps/sample-app; fi
    export BLOOD_PKG_CACHE="$temp/cache-$workspace"
    "$temp/source/setup.sh" "$temp/app-$workspace" --data project_name=sample-app --data workspace="$workspace"
    cd "$temp/app-$workspace"
    mise run setup
    (
        cd "$member"
        mise run blood -- pkg add "file://$temp/small-lib" --tag v0.1.0 --name small_lib
        mise run blood -- pkg add "file://$temp/data-tools" --tag v0.1.0 --name small_work --path pkg/small_work
    )
    cp package.lock "$temp/expected.lock"
    export BLOOD_OFFLINE=1
    if [[ $workspace == true ]]; then
        test ! -f package.blood
        test ! -f "$member/package.lock"
        mkdir "$member/network"
        (cd "$member/network" && mise run blood -- pkg remove small_work --dry-run)
        cmp package.lock "$temp/expected.lock"
        (cd "$member" && mise run blood -- pkg remove small_work)
        if grep -Fq 'name: "small_work"' package.lock; then exit 1; fi
        (cd "$member" && mise run blood -- pkg add "file://$temp/data-tools" --tag v0.1.0 \
            --name small_work --path pkg/small_work --offline)
    fi
    mise run blood -- pkg lock --offline
    mise run blood -- pkg fetch --offline
    cmp package.lock "$temp/expected.lock"
    for repo in small-lib data-tools; do
        commit=$(git -C "$temp/$repo" rev-parse v0.1.0)
        grep -Fq "commit: \"$commit\"" package.lock
    done
    [[ $(grep -Fc 'ref: "refs/tags/v0.1.0"' package.lock) == 2 ]]
    grep -Fq 'path: "pkg/small_work"' package.lock

    extract_blood_example .agents/skills/bb-readme/references/library-example.md "$member/customer_integration_tests.blood"
    mise run test -- -k 'greet a customer' -x
    extract_blood_example .agents/skills/bb-testing/references/cli.md "$temp/blank"
    # The example joins the existing main sidecar, which already declares a namespace.
    sed '/^namespace /d' "$temp/blank" >>"$member/main_tests.blood"
    mise run test -- -k 'blank argument reports a missing name' --list
    # Wrong diagnostic, same status. Confirm the documented test distinguishes them.
    cp "$member/main.blood" "$temp/main.original"
    sed 's/Expected a non-empty name\./Usage: sample-app [name]/' "$temp/main.original" >"$member/main.blood"
    if mise run test -- -k 'blank argument reports a missing name' -x >"$temp/wrong-error" 2>&1 ||
        ! grep -Fq 'failed=1' "$temp/wrong-error"; then
        cat "$temp/wrong-error" >&2
        exit 1
    fi
    mv "$temp/main.original" "$member/main.blood"
    mise run test -- -k 'blank argument reports a missing name' -x
    extract_blood_example "$temp/small-lib/README.md" "$member/small_lib_integration_tests.blood"
    extract_blood_example "$temp/data-tools/README.md" "$member/small_work_integration_tests.blood"
    extract_blood_example "$root/README.md" "$member/greeting_integration_tests.blood"
    mise run test -- -k 'tagged root and workspace libraries' -x
    mise run test -- -k 'greet a customer with small_lib' -x
    mise run test -- -k 'greet a customer with small_work' -x
    # Try the variation suggested in the README, including the Unicode greeting.
    sed 's/Ada/Jože/g' "$member/small_work_integration_tests.blood" >"$temp/variation"
    mv "$temp/variation" "$member/small_work_integration_tests.blood"
    mise run gate
    status=0
    dist/sample-app '   ' >"$temp/out" 2>"$temp/err" || status=$?
    [[ $status == 2 && ! -s $temp/out ]]
    printf 'Expected a non-empty name.\n' | cmp - "$temp/err"
    dist/sample-app >"$temp/out" 2>"$temp/err"
    [[ ! -s $temp/err ]]
    printf 'Hello, world!\n' | cmp - "$temp/out"
    cmp package.lock "$temp/expected.lock"
)
check_consumer false
check_consumer true
echo 'Verified tagged libraries, standalone and workspace consumers, public API and offline locks.'
