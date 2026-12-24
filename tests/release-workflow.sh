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
snippet verify 'Archive the native executable' >"$tmp/archive"
snippet publish 'Publish only the validated draft' >"$tmp/publish"

export BIN=workspace-cli TAG=v0.1.0 RUNNER_TEMP="$tmp"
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
    "api repos/$GH_REPO/releases/$ID")
        printf '{"draft":true,"tag_name":"%s","target_commitish":"%s","body":"Release notes"}\n' \
            "$TAG" "${DRAFT_SHA:-$SHA}" ;;
    "api repos/$GH_REPO/git/matching-refs/tags/$TAG")
        if [[ ${EXISTING:-0} == 1 ]]; then printf '[{"ref":"refs/tags/%s"}]\n' "$TAG"; else echo '[]'; fi ;;
    "release upload $TAG "*) shasum -a 256 -c SHA256SUMS.txt ;;
    "api -X PATCH repos/$GH_REPO/releases/$ID -F body=@notes.md -F draft=false -f target_commitish=$SHA --jq .html_url")
        cp notes.md published ;;
    "api repos/$GH_REPO/commits/$TAG --jq .sha") echo "$SHA" ;;
    *) echo "Unexpected gh request: $*" >&2; exit 1 ;;
esac
MOCK
chmod +x gh
unset GH_TOKEN GITHUB_TOKEN
export PATH="$tmp:$PATH" GH_REPO=example/data-tools ID=42 SHA=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
export LIBRARY=small_work MEMBER=pkg/small-work COMPILER=0.0.22
if DRAFT_SHA=other BIN='' bash -eo pipefail publish; then exit 1; fi
if EXISTING=1 BIN='' bash -eo pipefail publish; then exit 1; fi
test ! -e published
BIN='' bash -eo pipefail publish
grep -Fxq "blood pkg add github:$GH_REPO@$TAG --name $LIBRARY --path $MEMBER" published
grep -Fxq "Tested with Blood $COMPILER." published
# Test only the matching filenames and checksum flow for the two hosted targets.
for host in Linux-x86_64 Darwin-arm64; do printf '%s\n' "$host" >"$BIN-$TAG-$host.tar.gz"; done
LIBRARY='' bash -eo pipefail publish
test "$(wc -l <SHA256SUMS.txt)" -eq 2
echo 'Verified native archive and simulated release publication.'
