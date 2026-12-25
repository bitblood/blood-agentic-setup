# Shared by both tests. Generates projects from the current files, committed or not.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
tmp=$(cd "$(mktemp -d)" && pwd -P)
trap 'chmod -R u+w "$tmp"; rm -rf "$tmp"' EXIT
export GIT_CONFIG_GLOBAL="$tmp/gitconfig" GIT_CONFIG_NOSYSTEM=1 COPIER_CACHE_DIR="$tmp/copier"
export MISE_TRUSTED_CONFIG_PATHS="$tmp" BLOOD_DAEMON=0 BLOOD_SETUP_SOURCE="$tmp/template"
git config --global user.name Fixture
git config --global user.email fixture@example.invalid

commit() { git -C "$1" add -A; git -C "$1" commit -q --allow-empty -m "$2"; }
fail() { echo "FAIL: $*" >&2; exit 1; }
project() { # NAME [options]
    bash "$root/setup.sh" "$tmp/$1" "${@:2}" >/dev/null
    commit "$tmp/$1" 'feat: start'
}

mkdir "$tmp/template"
cp -R "$root/copier.yml" "$root/template" "$tmp/template/"
git -C "$tmp/template" init -q -b trunk
commit "$tmp/template" template
git -C "$tmp/template" tag v0.1.0
