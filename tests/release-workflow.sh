#!/usr/bin/env bash
# Exercise the exact shell snippets from a generated distribution workflow.
# The publication script uses a local gh fixture with no write API or token.
set -euo pipefail

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
workflow=.github/workflows/blood-release.yml
snippet() {
    ruby -ryaml -e '
      steps = YAML.safe_load(File.read(ARGV[0])).fetch("jobs").fetch(ARGV[1]).fetch("steps")
      puts steps.find { |s| s["name"] == ARGV[2] }.fetch("run")
    ' "$workflow" "$1" "$2"
}
# A release queued behind an ordinary merge still checks the original push.
ruby -ryaml - "$workflow" <<'VALIDATE'
  release = YAML.safe_load(File.read(ARGV[0]))
  key = release.fetch('concurrency').fetch('group')
  raise 'Release runs can displace one another' unless key.include?('github.sha')
  checkout = release.dig('jobs', 'candidate', 'steps', 0, 'with')
  raise 'Expected complete history at the event SHA' unless
    checkout['ref'] == '${{ github.sha }}' && checkout['fetch-depth'] == 0
  caller = YAML.safe_load(File.read('.github/workflows/ci.yml'))
  raise 'A shared caller queue can drop release merges' if caller.key?('concurrency')
  raise 'Release must wait for CI' unless caller.dig('jobs', 'release', 'needs') == 'checks'
VALIDATE
snippet verify 'Archive the native executable' >"$tmp/archive"
snippet publish 'Read the reviewed notes from the verified commit' >"$tmp/notes"
snippet publish 'Publish only the validated commit' >"$tmp/publish"

export BIN=workspace-cli TAG=v0.1.0 RUNNER_TEMP="$tmp"
printf '%s\n' '---' 'type: feature' 'breaking: false' '---' '' 'Introduce the greeting CLI.' > .changesets/cli.md
commit() {
    git add -A
    git -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm "$1"
}
commit 'feat: greeting'
ruby .github/release/release.rb prepare minor
commit 'chore: labeled release'
SHA=$(git rev-parse HEAD)
export SHA GITHUB_SHA="$SHA"
if GITHUB_SHA=other bash -eo pipefail "$tmp/notes"; then exit 1; fi
if TAG=v0.2.0 bash -eo pipefail "$tmp/notes"; then exit 1; fi
bash -eo pipefail "$tmp/notes"
grep -Fq 'Introduce the greeting CLI.' "$tmp/notes.md"
bash -eo pipefail "$tmp/archive"
mkdir "$tmp/check"
tar -xzf "$tmp/blood-archives/$BIN-$TAG-$(uname -s)-$(uname -m).tar.gz" -C "$tmp/check"
cmp "$tmp/check/LICENSE" LICENSE
cmp "$tmp/check/README.md" README.md
[[ $("$tmp/check/$BIN" Ada) == "Hello, Ada!" ]]

cd "$tmp"
cat >gh <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
case "$*" in
    "api repos/$GH_REPO/git/matching-refs/tags/$TAG")
        if [[ ${EXISTING:-0} == 1 ]]; then printf '[{"ref":"refs/tags/%s"}]\n' "$TAG"; else echo '[]'; fi ;;
    "release create $TAG --target $SHA --title $TAG --notes-file notes.md"*)
        if [[ -n "$BIN" ]]; then
            [[ ${#} == 12 && ${10} == "$BIN-$TAG-Linux-x86_64.tar.gz" &&
               ${11} == "$BIN-$TAG-Darwin-arm64.tar.gz" && ${12} == SHA256SUMS.txt ]]
            shasum -a 256 -c SHA256SUMS.txt
        else
            [[ ${#} == 9 ]]
        fi
        cp notes.md published ;;
    "api repos/$GH_REPO/commits/$TAG --jq .sha")
        test -f published
        echo "${REMOTE_SHA:-$SHA}" ;;
    "api --method POST repos/$GITHUB_REPOSITORY/dispatches -f event_type=release-published")
        test -f published
        [[ ${DISPATCH_FAILURE:-0} == 0 ]] || exit 1
        printf '%s\n' "$TAG" >>refreshes ;;
    *) echo "Unexpected gh request: $*" >&2; exit 1 ;;
esac
MOCK
chmod +x gh
unset GH_TOKEN GITHUB_TOKEN
export PATH="$tmp:$PATH" GH_REPO=example/data-tools GITHUB_REPOSITORY=example/data-tools
export LIBRARY=small_work MEMBER=pkg/small_work COMPILER=0.0.22
if GITHUB_SHA=other BIN='' bash -eo pipefail publish; then exit 1; fi
if EXISTING=1 BIN='' bash -eo pipefail publish; then exit 1; fi
test ! -e published
test ! -e refreshes
cp notes.md reviewed.md
# A failed tag verification cannot trigger a follow-up refresh.
if REMOTE_SHA=other BIN='' bash -eo pipefail publish; then exit 1; fi
test ! -e refreshes
cp reviewed.md notes.md
BIN='' bash -eo pipefail publish
grep -Fxq "blood pkg add github:$GH_REPO@$TAG --name $LIBRARY --path $MEMBER" published
grep -Fxq "Tested with Blood $COMPILER." published
grep -Fq "Introduce the greeting CLI." published
# Test only the matching filenames and checksum flow for the two hosted targets.
cp reviewed.md notes.md
for host in Linux-x86_64 Darwin-arm64; do printf '%s\n' "$host" >"$BIN-$TAG-$host.tar.gz"; done
LIBRARY='' bash -eo pipefail publish
test "$(wc -l <SHA256SUMS.txt)" -eq 2
if grep -Fq 'blood pkg add' published; then exit 1; fi
[[ $(cat refreshes) == "$TAG"$'\n'"$TAG" ]]
# A post-publication API error gives a manual recovery instruction without failing the release.
DISPATCH_FAILURE=1 BIN='' bash -eo pipefail publish >dispatch.log
grep -Fq "::warning::Published $TAG. Run Release selection" dispatch.log
[[ $(wc -l <refreshes) -eq 2 ]]
echo 'Verified native archive, simulated publication and automatic follow-up refresh.'
