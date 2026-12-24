#!/usr/bin/env bash
# Export actual tagged Git trees. File URLs exercise Blood's package fetcher
# without a hosted repository, a push, or a connection to a package registry.
set -euo pipefail
cd "$(dirname "$0")/.."
temp=$(mktemp -d "${TMPDIR:-/tmp}/blood-consumer.XXXXXXXX")
trap 'find "$temp" -type d -exec chmod u+w {} + && rm -rf "$temp"' EXIT
temp=$(cd "$temp" && pwd -P)
mkdir "$temp/source"
cp -R copier.yml setup.sh template .github "$temp/source/"
export CI=true MISE_TRUSTED_CONFIG_PATHS="$temp" BLOOD_DAEMON=0
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
unset BLOOD_SETUP_SOURCE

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

check_consumer() (
    local workspace="$1" member=.
    if [[ $workspace == true ]]; then member=pkg/sample-app; fi
    export BLOOD_PKG_CACHE="$temp/cache-$workspace"
    "$temp/source/setup.sh" "$temp/app-$workspace" --data project_name=sample-app --data workspace="$workspace"
    cd "$temp/app-$workspace"
    mise run setup
    (
        cd "$member"
        mise run blood -- pkg add "file://$temp/small-lib" --tag v0.1.0 --name small_lib
        mise run blood -- pkg add "file://$temp/data-tools" --tag v0.1.0 --name small_work --path pkg/small-work
    )
    cp package.lock "$temp/expected.lock"
    export BLOOD_OFFLINE=1
    if [[ $workspace == true ]]; then
        test ! -f package.blood
        test ! -f "$member/package.lock"
        (cd "$member/src" && mise run blood -- pkg remove small_work --dry-run)
        cmp package.lock "$temp/expected.lock"
        (cd "$member" && mise run blood -- pkg remove small_work)
        if grep -Fq 'name: "small_work"' package.lock; then exit 1; fi
        (cd "$member" && mise run blood -- pkg add "file://$temp/data-tools" --tag v0.1.0 \
            --name small_work --path pkg/small-work --offline)
    fi
    mise run blood -- pkg lock --offline
    mise run blood -- pkg fetch --offline
    cmp package.lock "$temp/expected.lock"
    for repo in small-lib data-tools; do
        commit=$(git -C "$temp/$repo" rev-parse v0.1.0)
        grep -Fq "commit: \"$commit\"" package.lock
    done
    [[ $(grep -Fc 'ref: "refs/tags/v0.1.0"' package.lock) == 2 ]]
    grep -Fq 'path: "pkg/small-work"' package.lock

    printf '%s\n' 'namespace sample_app' '' \
        'test "tagged root and workspace libraries" {' \
        '    assert small_lib.greeting("Ada") == .Some("Hello, Ada!")' \
        '    assert small_work.greeting("Jože") == .Some("Hello, Jože!")' \
        '    assert small_work.greeting(" ") == .None' \
        '}' >"$member/src/dependency_tests.blood"
    mise run test -- -k 'tagged root and workspace libraries'
    mise run gate
    cmp package.lock "$temp/expected.lock"
)
check_consumer false
check_consumer true
echo 'Verified tagged libraries, standalone and workspace consumers, public API and offline locks.'
