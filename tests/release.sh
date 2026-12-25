#!/usr/bin/env bash
# Release from a file with real Git and a fake GitHub, then install the result.
. "$(dirname "$0")/lib.sh"

mkdir "$tmp/bin" "$tmp/gh"
export GH="$tmp/gh" PATH="$tmp/bin:$PATH" GITHUB_REPOSITORY=team/app GITHUB_OUTPUT="$tmp/output" GITHUB_SHA=abc
cat >"$tmp/bin/gh" <<'G'
#!/usr/bin/env bash
case "$1 $2" in
'api repos/team/app') cat "$GH/private" ;;
'release create') cat >"$GH/published"; echo "$*" >"$GH/release" ;;
*) echo "unexpected: gh $*" >&2; exit 1 ;;
esac
G
chmod +x "$tmp/bin/gh"

check() { : >"$GITHUB_OUTPUT"; bash .github/release.sh check >"$tmp/log" 2>&1; }
releases() { check && grep -qx "tag=$1" "$GITHUB_OUTPUT" || { cat "$tmp/log"; fail "$1 is not released"; }; }
nothing() { check && test ! -s "$GITHUB_OUTPUT" || { cat "$tmp/log"; fail "$1"; }; }
refused() { # FILE REASON: refuse the file, then remove it
    if check; then fail "$1 accepted"; fi
    grep -q "^::error::.*$2" "$tmp/log" && test ! -s "$GITHUB_OUTPUT" || { cat "$tmp/log"; fail "$1 not explained"; }
    rm "releases/$1"
}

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
    cmp releases/v0.1.0.md "$GH/published" || fail 'install command for a private repository'
    echo false >"$GH/private"; bash .github/release.sh publish v0.1.0
    grep -qx 'curl -fsSL https://github.com/team/app/releases/latest/download/install.sh | sh' "$GH/published" ||
        fail 'install command missing in the notes'
    grep -qx -- '- First release.' "$GH/published" || fail 'release text missing'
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

for published in '[]' '[linux, macos]'; do
    name=app; [[ $published == '[]' ]] || name=app-downloads
    project "$name" --data github_owner=team --data release_cli="$published"
    cd "$tmp/$name"
    nothing 'a new project releases'
    mkdir releases; echo 'How we release.' >releases/README.md
    nothing 'a README releases'

    echo '- First release.' >releases/v0.1.0.md
    releases v0.1.0
    if [[ $published == '[]' ]]; then
        bash .github/release.sh publish v0.1.0
        cmp releases/v0.1.0.md "$GH/published" || fail 'notes differ from the file'
        if grep -q dist "$GH/release"; then fail 'downloads without release_cli'; fi
    else downloads; fi
    grep -q -- "release create v0.1.0 --repo team/app --target $GITHUB_SHA " "$GH/release" || fail 'release command'
    git tag v0.1.0
    nothing 'a published version releases again'

    # Versions are compared as numbers. Other tags do not count.
    git tag v0.9.0; git tag v0.10.0; git tag v9-draft; git tag v99.0.0-beta
    echo text >releases/v0.9.1.md; refused v0.9.1.md 'higher than the last version, v0.10.0'
    echo text >releases/v0.10.1.md; releases v0.10.1
    echo text >releases/v0.11.0.md; refused v0.11.0.md 'one version at a time'
    rm releases/v0.10.1.md
    printf ' \n\n' >releases/v1.0.0.md; refused v1.0.0.md 'is empty'
    for bad in 1.0.0 v1.0 v1.0.0-beta v01.0.0 next; do
        echo text >"releases/$bad.md"; refused "$bad.md" 'needs a name like'
    done
    nothing 'something is left to release'
    echo "ok: release files, downloads=$published"
done
