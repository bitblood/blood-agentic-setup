#!/usr/bin/env bash
# Standalone installer. Also works as a downloaded script or via bash -s.
set -euo pipefail

usage() {
    cat <<'HELP'
Usage: bash setup.sh DESTINATION [--defaults] [--data KEY=VALUE]... [--vcs-ref REF]
Examples:
  bash setup.sh my-lib --data project_type=library
  bash setup.sh . --defaults
  bash setup.sh my-cli --data github_owner=my-org --data 'release_cli=[linux, macos]'

DESTINATION is a new or an existing folder; use . for the current one.
Existing files never change. If one differs from the template, the template's
version is added next to it as NAME.new for you to merge.
Asks for the name, GitHub owner, first package type and license. Use --data
to supply answers or enable CLI downloads. With --defaults, or without a
terminal, it asks nothing.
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
stop() { echo "$*" >&2; exit 1; }
if [[ -d "$destination" ]]; then
    destination=$(cd "$destination" && pwd -P)
    [[ ! -e "$destination/.copier-answers.yml" ]] ||
        stop "$destination already uses this template. Run uvx copier update there."
    if top=$(git -C "$destination" rev-parse --show-toplevel 2>/dev/null); then
        [[ $top == "$destination" || -z $(ls -A "$destination") ]] || stop "Use the main folder of the repository: $top"
        [[ $top != "$destination" || -z $(git -C "$destination" status --porcelain) ]] ||
            stop 'Commit or stash your changes first, so you can review what setup adds.'
    fi
elif [[ -e "$destination" || -L "$destination" ]]; then
    stop "$destination is not a folder."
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

given() { [[ " ${options[*]-} " == *" $1="* || " ${options[*]-} " == *"--data=$1="* ]]; }
default() { given "$1" || options+=(--data "$1=$2"); }
field() { # Read a top-level string before Blood is installed.
    awk -v key="$1" '
        {
            while (match($0, /\/\/.+|[{}]|[a-z_]+[[:space:]]*:[[:space:]]*"[^"]*"|"[^"]*"/)) {
                token = substr($0, RSTART, RLENGTH)
                $0 = substr($0, RSTART + RLENGTH)
                if (token == "{") depth++
                if (token == "}") depth--
                if (depth == 1 && token ~ "^" key "[[:space:]]*:") {
                    split(token, parts, "\"")
                    print parts[2]
                    exit
                }
            }
        }
    ' "$2"
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Choose the package used by the CLI tasks and release workflow.
code=no
entry=
selected=
for option in "${options[@]-}"; do
    case ${option#--data=} in project_name=*) selected=${option##*=} ;; esac
done
manifests=()
nested=()
if [[ -f "$destination/package.blood" && ! -f "$destination/workspace.blood" ]]; then
    code=yes
    manifests+=("$destination/package.blood")
elif [[ -f "$destination/workspace.blood" || -d "$destination/pkg" ]]; then
    search=pkg
    if [[ -f "$destination/workspace.blood" ]]; then
        code=yes
        [[ -d "$destination/pkg" ]] || search=.
    fi
    # Respect ignore rules even before setup initializes a new repository.
    repo=(git -C "$destination")
    if [[ ! -e "$destination/.git" ]]; then
        git init -q "$tmp/scan"
        repo+=(--git-dir="$tmp/scan/.git" --work-tree="$destination")
    fi
    "${repo[@]}" ls-files -z --cached --others --exclude-standard -- \
        "$search/package.blood" "$search/*/package.blood" >"$tmp/manifests"
    while IFS= read -r -d '' relative; do
        manifest=$destination/$relative
        [[ -f "$manifest" && ! -L "$manifest" ]] || continue
        code=yes
        case "$relative" in
            .blood/*|.blood-db/*|*/.blood/*|*/.blood-db/*) continue ;;
            examples/*|bench/*|pkg/bdev/consumer/*|pkg/bdev/emulators/*|pkg/bdev/live/*) continue ;;
        esac
        if [[ ! -f "$destination/workspace.blood" && $relative == pkg/*/*/package.blood ]]; then
            path=${relative%/package.blood}
            [[ $path =~ ^[a-zA-Z0-9_./-]+$ ]] || stop "Add $path to workspace.blood before setup."
            nested+=("$path")
        fi
        case "$relative" in
            pkg/bdev/*|pkg/bench/*|pkg/*-testkit/*)
                [[ -n $selected ]] || continue ;;
        esac
        manifests+=("$manifest")
    done <"$tmp/manifests"
fi
if [[ $code == yes && ${#manifests[@]} == 0 ]]; then
    stop "No primary package found. Check pkg/ or select a workspace tool with --data project_name=NAME."
fi
if ((${#manifests[@]})); then
    first= first_cli=
    for manifest in "${manifests[@]}"; do
        name=$(field name "$manifest")
        [[ -n $name ]] || stop "Cannot read the package name in $manifest."
        if [[ -n $selected && ${name//_/-} != ${selected//_/-} ]]; then continue; fi
        if [[ -z $first || $name < $first ]]; then first=$name; fi
        candidate=$(field entry "$manifest")
        if [[ -n $candidate && ( -z $first_cli || $name < $first_cli ) ]]; then
            first_cli=$name
            entry=$candidate
        fi
    done
    [[ -n $first ]] || stop "No package is called $selected. Choose a name from package.blood."
    name=${first_cli:-$first}
    default project_name "${name//_/-}"
    default project_type "$([[ -n $first_cli ]] && echo cli || echo library)"
fi
# Do not choose a license for existing code without asking.
[[ $code == no || $ask == yes ]] || default project_license ''
# Leave the platform question for the first release.
default release_cli '[]'

# Create the files in a temporary folder first, so a mistake changes nothing.
new=$tmp/render/$(basename "$destination")
# The latest commit on the default branch, unless --vcs-ref selects another.
options+=(--vcs-ref "${revision:-HEAD}")
[[ $ask == yes ]] || options+=(--defaults)
uvx --from copier==9.19.2 copier copy --quiet "${options[@]}" "$source_repo" "$new"

# Restore nested packages when adopting a pkg/ tree without a workspace.
if ((${#nested[@]})); then
    {
        printf 'Workspace {\n    members: ["pkg/*"'
        printf '%s\n' "${nested[@]}" | LC_ALL=C sort | while IFS= read -r path; do
            printf ', "%s"' "$path"
        done
        printf ']\n}\n'
    } >"$new/workspace.blood"
fi

# Preserve a custom namespace when adopting an existing CLI.
if [[ -n $entry && $entry != "${first_cli//-/_}.main" ]]; then
    [[ $entry =~ ^[a-zA-Z_][a-zA-Z0-9_.]*$ ]] || stop "Invalid Blood entry: $entry"
    sed -E "s/^(dev = \"blood run|build = \"blood build) [^ ]*/\1 $entry/" "$new/.mise/config.toml" >"$tmp/tasks"
    mv "$tmp/tasks" "$new/.mise/config.toml"
fi

linked() { # FILE: is it, or a folder above it, a symbolic link?
    local path=$1
    while [[ $path != . ]]; do
        [[ ! -L "$destination/$path" ]] || return 0
        path=$(dirname "$path")
    done
    return 1
}
merge=() links=()
while IFS= read -r file; do
    if [[ $code == yes ]]; then
        case $file in
            workspace.blood) [[ ! -f "$destination/package.blood" && ! -f "$destination/workspace.blood" ]] || continue ;;
            *.blood|package.lock|README.md|*/LICENSE) continue ;;
        esac
    fi
    case $file in
        LICENSE) [[ -z $(find "$destination" -maxdepth 1 \( -iname 'licen[sc]e*' -o -iname 'copying*' \)) ]] || continue ;;
        README.md) [[ -z $(find "$destination" -maxdepth 1 -iname 'readme*') ]] || continue ;;
        CODE_OF_CONDUCT.md) [[ -z $(find "$destination" -maxdepth 2 -iname 'code_of_conduct*') ]] || continue ;;
    esac
    if linked "$file"; then
        links+=("$file")
        continue
    fi
    target=$file
    if [[ -e "$destination/$file" ]]; then
        ! cmp -s "$new/$file" "$destination/$file" || continue
        target=$file.new
        merge+=("$target")
    fi
    mkdir -p "$destination/$(dirname "$file")"
    [[ -e "$destination/$target" ]] || cp -p "$new/$file" "$destination/$target"
done < <(cd "$new" && find . -type f | sed 's|^\./||' | sort)

[[ -e "$destination/.git" ]] || git init -q -b main "$destination"
printf 'Set up %s.\n' "$destination"
if ((${#merge[@]})); then
    printf '\nYour own files are unchanged. Merge each of these into yours, then delete it:\n'
    printf '  %s\n' "${merge[@]}"
fi
if ((${#links[@]})); then
    printf '\nNot added, because you have a link there. Blood refuses links inside a package:\n'
    printf '  %s\n' "${links[@]}"
fi
if [[ $code == yes && ! -f "$destination/workspace.blood" ]]; then
    name=$(basename "$new"/pkg/*)
    printf '\nYour package works where it is. New projects keep every package in pkg/. To do the same,\n'
    printf 'move its files to pkg/%s and add a workspace.blood with:\n' "$name"
    sed 's/^/  /' "$new/workspace.blood"
fi
printf '\nReview the files, then run:\n'
printf '  cd %q\n  mise trust\n  mise run setup\n  mise run gate\n' "$destination"
echo 'Commit the files before updating from the template.'
