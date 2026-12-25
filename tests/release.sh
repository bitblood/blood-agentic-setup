#!/usr/bin/env bash
# Drive the release PR with real Git and a fake GitHub.
. "$(dirname "$0")/lib.sh"

mkdir "$tmp/bin" "$tmp/gh"
export GH="$tmp/gh" PATH="$tmp/bin:$PATH" GITHUB_REPOSITORY=team/app BASE=trunk GITHUB_OUTPUT="$tmp/output"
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
'label create') echo "$3" >>"$GH/labels" ;;
'api -X') # PATCH the release PR
    [[ "$3 $4" == 'PATCH repos/team/app/pulls/2' ]]; echo edit >"$GH/action"
    for a; do case $a in title=*) echo "${a#title=}" >"$GH/title" ;; body=*) echo "${a#body=}" >"$GH/body" ;; esac; done ;;
'pr create') echo create >"$GH/action"; arg --title "$@" >"$GH/title"; arg --body "$@" >"$GH/body" ;;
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
    git switch -q trunk
    git switch -q --detach
    : >"$GH/statuses"
    bash .github/release.sh pr >/dev/null
    sha=$(git rev-parse HEAD)
    git switch -q trunk
}
merge() { # LABELS: merge the release PR
    git fetch -q origin
    git merge -q --no-ff origin/release/next -m 'Merge pull request #2 from team/release/next'
    git push -q origin trunk
    export GITHUB_SHA; GITHUB_SHA=$(git rev-parse HEAD)
    jq -nc --arg sha "$GITHUB_SHA" '[{merge_commit_sha: $sha, head: {ref: "release/next", repo: {full_name: "team/app"}},
        labels: ($ARGS.positional | map({name: .}))}]' --args "$@" >"$GH/merged"
    : >"$GITHUB_OUTPUT"
}
gate() { test "$(tail -1 "$GH/statuses")" = "$sha $1 context=gate" || fail "gate is not $1"; }
title() { test "$(cat "$GH/title")" = "$1" || fail "title is '$(cat "$GH/title")', expected '$1'"; }

for layout in false true; do
    name=app-$layout
    project "$name" --data workspace=$layout
    git init -q --bare "$tmp/$name.git"
    cd "$tmp/$name"
    manifest=package.blood; [[ $layout == true ]] && manifest=apps/$name/package.blood
    git remote add origin "$tmp/$name.git" && git push -q origin trunk
    first=yes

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
    mkdir -p dist; : >dist/app.tar.gz
    bash .github/release.sh publish v0.1.0
    grep -q -- "v0.1.0 --repo team/app --target $GITHUB_SHA .*dist/app.tar.gz" "$GH/release" || fail 'release command'
    git tag v0.1.0; rm "$GH/title"
    pr release:patch; test ! -e "$GH/title" || fail 'PR without changes'

    # An ordinary commit is not a release. The label counts from the last tag.
    commit . 'fix: something'; git push -q origin trunk
    echo '[]' >"$GH/merged"; : >"$GITHUB_OUTPUT"
    GITHUB_SHA=$(git rev-parse HEAD) bash .github/release.sh version >/dev/null; test ! -s "$GITHUB_OUTPUT"
    git tag v0.9.0 HEAD~; git tag v0.10.0 HEAD~; git tag v9-draft
    pr release:patch; title 'Release v0.10.1'; grep -q 'previous_tag_name=v0.10.0' "$GH/notes-call"
    pr release:minor; title 'Release v0.11.0'
    pr release:major; title 'Release v1.0.0'
    pr; title 'Release: choose a version'
    git fetch -q
    test "$(git diff --name-only trunk origin/release/next)" = '' || fail 'unlabeled PR changes files'
    pr release:major; git fetch -q
    test "$(git diff --name-only trunk origin/release/next)" = "$manifest" || fail 'PR changes other files'
    git switch -q --detach origin/release/next
    mise run check >/dev/null 2>&1 || fail 'released manifest does not check'
    git switch -q trunk
    echo "ok: release PR, workspace=$layout"
done
