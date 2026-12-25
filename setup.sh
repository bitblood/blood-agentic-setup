#!/usr/bin/env bash
# Standalone installer. Also works as a downloaded script or via bash -s.
set -euo pipefail

usage() {
    cat <<'HELP'
Usage: bash setup.sh DESTINATION [--defaults] [--data KEY=VALUE]... [--vcs-ref REF]
Examples:
  bash setup.sh my-lib --data project_type=library --data workspace=true
  bash setup.sh my-cli --data github_owner=my-org --data 'release_cli=[linux, macos]'

DESTINATION must be new. It supplies the default package name.
Asks for each option without --data. With --defaults, or without a terminal,
it asks nothing.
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
    echo "Refusing to overwrite $destination. Use uvx copier update inside an existing project." >&2
    exit 1
fi

options=()
ask=yes
[[ -t 0 && -t 1 ]] || ask=no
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
        -l|--defaults) ask=no; shift ;;
        --vcs-ref=*) revision=${1#*=}; shift ;;
        --data=*) options+=("$1"); shift ;;
        *) usage >&2; exit 2 ;;
    esac
done

command -v git >/dev/null || { echo "Install Git first." >&2; exit 1; }
command -v uvx >/dev/null || { echo "Install uv (including uvx) from https://docs.astral.sh/uv/ and retry." >&2; exit 1; }
# The latest commit on the default branch, unless --vcs-ref selects another.
options+=(--vcs-ref "${revision:-HEAD}")
[[ $ask == yes ]] || options+=(--defaults)
uvx --from copier==9.19.2 copier copy --quiet "${options[@]}" "$source_repo" "$destination"
git init -q -b main "$destination"
printf 'Created %s. Review the files, then run:\n' "$destination"
printf '  cd %q\n  mise trust\n  mise run setup\n  mise run gate\n' "$destination"
echo 'Commit the generated files before updating from the template.'
