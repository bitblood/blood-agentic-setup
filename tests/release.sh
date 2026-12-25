#!/usr/bin/env bash
# Drive the release PR with real Git and a fake GitHub.
. "$(dirname "$0")/lib.sh"

mkdir "$tmp/bin" "$tmp/gh"
export GH="$tmp/gh" PATH="$tmp/bin:$PATH" GITHUB_REPOSITORY=team/app BASE=main GITHUB_OUTPUT="$tmp/output"
cat >"$tmp/bin/gh" <<'G'
#!/usr/bin/env bash
set -euo pipefail
all="$*"; jq=.
arg() { local want=$1; shift; while (($#)); do [[ $1 == "$want" ]] && { echo "$2"; return; }; shift; done; }
case "$1 $2" in
'api repos/team/app/releases/generate-notes')
    [[ $(arg -f "${@:3}") == tag_name=* ]]
    echo "$all" >"$GH/notes-call"
    printf '%s\n' '* Add export by @ana in https://github.com/team/app/pull/1' \
        '* Release v0.1.0 by @github-actions[bot] in https://github.com/team/app/pull/2' '' '## New Contributors' \
        '* @github-actions[bot] made their first contribution' '' '**Full Changelog**: link' ;;
'api repos/team/app/pulls?'*) jq -r "$(arg --jq "$@")" "$GH/open" ;;
'api repos/team/app/commits/'*) jq -r "$(arg --jq "$@")" "$GH/merged" ;;
'api repos/team/app/statuses/'*) echo "${2##*/} $(printf '%s\n' "$@" | sed -n 's/^state=//p') $(printf '%s\n' "$@" | grep '^context=')" >>"$GH/statuses" ;;
'api repos/team/app') cat "$GH/private" ;;
'label create') echo "$3" >>"$GH/labels" ;;
'api -X') # PATCH the release PR
    [[ "$3 $4" == 'PATCH repos/team/app/pulls/2' ]]; echo edit >"$GH/action"
    for a; do case $a in title=*) echo "${a#title=}" >"$GH/title" ;; body=*) echo "${a#body=}" >"$GH/body" ;; esac; done ;;
'pr create')
    [[ ! -e $GH/refuse ]] || { cat "$GH/refuse" >&2; exit 1; }
    echo create >"$GH/action"; arg --title "$@" >"$GH/title"; arg --body "$@" >"$GH/body" ;;
'release create') cat >"$GH/published"; echo "$all" >"$GH/release" ;;
*) echo "unexpected: gh $all" >&2; exit 1 ;;
esac
G
chmod +x "$tmp/bin/gh"
printf '#!/bin/sh\n' >"$tmp/bin/sleep"; chmod +x "$tmp/bin/sleep"

pr() { # LABELS: refresh the release PR as the workflow does
    local json
    json=$(jq -nc '$ARGS.positional | map({name: .})' --args "$@")
    [[ $first == yes ]] && echo '[]' >"$GH/open" || echo "[{\"number\":2,\"head\":{\"sha\":\"old\"},\"labels\":$json}]" >"$GH/open"
    first=no
    git switch -q main
    git switch -q --detach
    : >"$GH/statuses"
    bash .github/release.sh pr >"$GH/log"
    sha=$(git rev-parse HEAD)
    git switch -q main
}
merge() { # LABELS: merge the release PR
    git fetch -q origin
    git merge -q --no-ff origin/release/next -m 'Merge pull request #2 from team/release/next'
    git push -q origin main
    export GITHUB_SHA; GITHUB_SHA=$(git rev-parse HEAD)
    jq -nc --arg sha "$GITHUB_SHA" '[{merge_commit_sha: $sha, head: {ref: "release/next", repo: {full_name: "team/app"}},
        labels: ($ARGS.positional | map({name: .}))}]' --args "$@" >"$GH/merged"
    : >"$GITHUB_OUTPUT"
}
gate() { test "$(tail -1 "$GH/statuses")" = "$sha $1 context=gate" || fail "gate is not $1"; }
title() { test "$(cat "$GH/title")" = "$1" || fail "title is '$(cat "$GH/title")', expected '$1'"; }

# Publish a CLI, then install it as a user would, on a machine the fake uname selects.
downloads() {
    cat >"$tmp/bin/curl" <<'C'
#!/bin/sh
while [ $# -gt 1 ]; do [ "$1" = -o ] && out=$2; shift; done
cp "$GH/site/${1#https://github.com/}" "$out" 2>/dev/null || exit 22
C
    printf '#!/bin/sh\n[ "$1" = -s ] && echo "$OS" || echo "$ARCH"\n' >"$tmp/bin/uname"
    printf '#!/bin/sh\necho "${MACOS:-15.0}"\n' >"$tmp/bin/sw_vers"
    chmod +x "$tmp/bin/curl" "$tmp/bin/uname" "$tmp/bin/sw_vers"
    mkdir -p dist "$tmp/build"
    grep -qx "repo=team/$name" install.sh || fail 'owner missing in install.sh'
    for machine in Linux-x86_64 Darwin-arm64; do
        printf '#!/bin/sh\necho %s\n' "$machine" >"$tmp/build/$name"; chmod +x "$tmp/build/$name"
        tar -czf "dist/$name-$machine.tar.gz" -C "$tmp/build" "$name"
    done
    echo true >"$GH/private"; bash .github/release.sh publish v0.1.0
    if grep -q install.sh "$GH/published"; then fail 'install command for a private repository'; fi
    echo false >"$GH/private"; bash .github/release.sh publish v0.1.0
    grep -qx 'curl -fsSL https://github.com/team/app/releases/latest/download/install.sh | sh' "$GH/published" ||
        fail 'install command missing in the notes'
    grep -q '@ana' "$GH/published" || fail 'release notes missing'
    for file in "$name-Linux-x86_64.tar.gz" "$name-Darwin-arm64.tar.gz" SHA256SUMS.txt install.sh; do
        grep -q "dist/$file" "$GH/release" || fail "$file not published"
    done
    site="$GH/site/team/app/releases"
    mkdir -p "$site/latest" "$site/download"
    cp -R dist "$site/latest/download"; cp -R dist "$site/download/v0.1.0"

    install() { # OS ARCH [VERSION]
        (export OS=$1 ARCH=$2 HOME="$tmp/home"; shift 2; sh -s -- "$@" <dist/install.sh >"$tmp/log" 2>&1)
    }
    program="$tmp/home/.local/bin/$name"
    install Linux x86_64 || { cat "$tmp/log"; fail 'install the latest version'; }
    test "$("$program")" = Linux-x86_64 || fail 'wrong Linux file'
    grep -q 'PATH' "$tmp/log" || fail 'PATH not explained'
    for version in 0.1.0 v0.1.0; do
        install Darwin arm64 $version || { cat "$tmp/log"; fail "install $version"; }
        test "$("$program")" = Darwin-arm64 || fail 'wrong Mac file'
    done
    if install Linux x86_64 9.9.9; then fail 'unknown version accepted'; fi
    grep -q 'cannot download version 9.9.9' "$tmp/log" || fail 'unknown version not explained'
    if MACOS=14.7.1 install Darwin arm64; then fail 'old macOS accepted'; fi
    grep -q 'needs macOS 15' "$tmp/log" || fail 'old macOS not explained'
    if install Darwin x86_64; then fail 'unsupported computer accepted'; fi
    grep -q 'no download for Darwin x86_64' "$tmp/log" || fail 'unsupported computer not explained'
    echo tampered >>"$site/latest/download/$name-Linux-x86_64.tar.gz"
    if install Linux x86_64; then fail 'changed download accepted'; fi
    grep -q 'does not match its checksum' "$tmp/log" || fail 'checksum not explained'
    test "$("$program")" = Darwin-arm64 || fail 'failed install replaced the program'
    rm -r dist "$tmp/bin/curl" "$tmp/bin/uname" "$tmp/bin/sw_vers"
    echo 'ok: install.sh'
}

for layout in false true; do
    name=app-$layout
    # The workspace also publishes its CLI. The other one only gets a tag and notes.
    published='[]'; [[ $layout == true ]] && published='[linux, macos]'
    project "$name" --data github_owner=team --data workspace=$layout --data release_cli="$published"
    git init -q --bare "$tmp/$name.git"
    cd "$tmp/$name"
    manifest=package.blood; [[ $layout == true ]] && manifest=apps/$name/package.blood
    git remote add origin "$tmp/$name.git" && git push -q origin main
    first=yes

    # Without the GitHub setting, explain what to do. Other errors still fail.
    echo 'GraphQL: GitHub Actions is not permitted to create or approve pull requests' >"$GH/refuse"
    pr; grep -q 'title=Releases are not set up' "$GH/log" || fail 'missing setting not explained'
    echo 'HTTP 500' >"$GH/refuse"
    git switch -q --detach
    if bash .github/release.sh pr >/dev/null 2>&1; then fail 'PR error ignored'; fi
    git switch -q main; rm "$GH/refuse"; first=yes

    pr; title 'Release: choose a version'; grep -qx create "$GH/action"
    grep -q '@ana' "$GH/body" || fail 'author missing'
    if grep -qE '@github-actions|New Contributors' "$GH/body"; then fail 'bot listed in notes'; fi
    grep -q 'Full Changelog' "$GH/body" || fail 'changelog link missing'
    gate pending
    pr release:patch release:major; title 'Release: choose a version'; gate pending
    pr release:minor bug; title 'Release v0.1.0'; gate success
    grep -qx 'old pending context=gate' "$GH/statuses" || fail 'old commit still mergeable'
    grep -qx edit "$GH/action"

    # A merge before the refresh, or without a label, must not publish.
    merge release:major
    if bash .github/release.sh version >/dev/null; then fail 'stale version accepted'; fi
    merge; bash .github/release.sh version >/dev/null; test ! -s "$GITHUB_OUTPUT" || fail 'unlabeled merge published'
    merge release:minor; bash .github/release.sh version; grep -qx tag=v0.1.0 "$GITHUB_OUTPUT" || fail 'no tag'
    if [[ $layout == true ]]; then downloads; else
        bash .github/release.sh publish v0.1.0
        if grep -q dist "$GH/release"; then fail 'downloads without release_cli'; fi
    fi
    grep -q -- "v0.1.0 --repo team/app --target $GITHUB_SHA " "$GH/release" || fail 'release command'
    git tag v0.1.0; rm "$GH/title"
    pr release:patch; test ! -e "$GH/title" || fail 'PR without changes'

    # An ordinary commit is not a release. The label counts from the last tag.
    commit . 'fix: something'; git push -q origin main
    echo '[]' >"$GH/merged"; : >"$GITHUB_OUTPUT"
    GITHUB_SHA=$(git rev-parse HEAD) bash .github/release.sh version >/dev/null; test ! -s "$GITHUB_OUTPUT"
    git tag v0.9.0 HEAD~; git tag v0.10.0 HEAD~; git tag v9-draft
    pr release:patch; title 'Release v0.10.1'; grep -q 'previous_tag_name=v0.10.0' "$GH/notes-call"
    pr release:minor; title 'Release v0.11.0'
    pr release:major; title 'Release v1.0.0'
    pr; title 'Release: choose a version'
    git fetch -q
    test "$(git diff --name-only main origin/release/next)" = '' || fail 'unlabeled PR changes files'
    pr release:major; git fetch -q
    test "$(git diff --name-only main origin/release/next)" = "$manifest" || fail 'PR changes other files'
    git switch -q --detach origin/release/next
    mise run check >/dev/null 2>&1 || fail 'released manifest does not check'
    git switch -q main
    echo "ok: release PR, workspace=$layout"
done
