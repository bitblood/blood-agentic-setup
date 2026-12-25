#!/usr/bin/env bash
# Standalone installer. Also works as a downloaded script or via bash -s.
set -euo pipefail

usage() {
    cat <<'HELP'
Usage: bash setup.sh DESTINATION [--data KEY=VALUE]... [--vcs-ref TAG]
Example: bash setup.sh my-lib --data project_type=library --data workspace=true

DESTINATION must be new. It supplies the default package name.
Defaults to https://github.com/bitblood/blood-agentic-setup.git for setup
and updates. Set BLOOD_SETUP_SOURCE to use a fork or a local checkout.
HELP
}

case ${1:-} in
    -h|--help) usage; exit 0 ;;
    ""|-*) usage >&2; exit 2 ;;
esac
destination=$1
shift
source_repo=${BLOOD_SETUP_SOURCE:-https://github.com/bitblood/blood-agentic-setup.git}
# The source is committed in .copier-answers.yml and shared with every clone.
case "$source_repo" in
    -*|http://*@*|https://*@*|http://*\?*|https://*\?*)
        echo 'Use a Git source without inline credentials or query parameters.' >&2
        exit 2 ;;
esac
if [[ -e "$destination" || -L "$destination" ]]; then
    echo "Refusing to overwrite $destination. Use mise run setup:update inside an existing project." >&2
    exit 1
fi

options=()
revision=
while (($#)); do
    case "$1" in
        -d|--data|-r|--vcs-ref)
            if (($# < 2)) || [[ "$2" == -* ]]; then usage >&2; exit 2; fi
            case "$1" in
                -r|--vcs-ref) revision=$2 ;;
                *) options+=("$1" "$2") ;;
            esac
            shift 2 ;;
        --vcs-ref=*) revision=${1#*=}; shift ;;
        --data=*) options+=("$1"); shift ;;
        *) usage >&2; exit 2 ;;
    esac
done

command -v git >/dev/null || { echo "Install Git first." >&2; exit 1; }
command -v uvx >/dev/null || { echo "Install uv (including uvx) from https://docs.astral.sh/uv/ and retry." >&2; exit 1; }
# Without a tag, Copier can include uncommitted edits using a temporary SHA
# that later clones cannot resolve. Use immutable release tags for local Git.
if [[ -e $source_repo/.git ]]; then
    if [[ -z $revision ]]; then
        revision=$(git -C "$source_repo" tag --sort=-v:refname |
            awk '/^v?[0-9]+\.[0-9]+\.[0-9]+$/ && !found { print; found=1 }')
    fi
    if [[ ! $revision =~ ^v?[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
       ! git -C "$source_repo" rev-parse --quiet --verify "refs/tags/$revision^{commit}" >/dev/null; then
        echo 'Choose a stable Git tag such as v0.1.0. Fetch tags or tag a reviewed template commit first.' >&2
        exit 1
    fi
elif [[ -d $source_repo ]]; then
    echo 'Unversioned template preview. Use a tagged Git checkout for updates and shared workflows.' >&2
fi
if [[ -n $revision ]]; then options+=(--vcs-ref "$revision"); fi
# Keep the standalone installer in sync with template/.mise/copier.
uvx --from copier==9.19.2 copier copy --defaults --quiet ${options[@]+"${options[@]}"} "$source_repo" "$destination"
git init -q -b trunk "$destination"
printf 'Created %s. Review the files, then run:\n' "$destination"
printf '  cd %q\n  mise trust mise.toml\n  mise run setup\n  mise run gate\n' "$destination"
echo 'Commit the generated files before running setup:update.'
