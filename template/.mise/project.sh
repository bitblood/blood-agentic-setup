# Source from the repository root. Read the native pin before invoking Blood.
manifest=package.blood
if [[ -f workspace.blood ]]; then manifest=workspace.blood; fi
blood_version=$(sed -nE 's/^[[:space:]]*toolchain:[[:space:]]*"([0-9]+\.[0-9]+\.[0-9]+)".*/\1/p' "$manifest")
if [[ ! $blood_version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Expected a single toolchain pin on its own line in $manifest." >&2
    exit 1
fi

case "$(uname -sm)" in
    "Darwin arm64") platform=macos-arm64 ;;
    "Linux x86_64") platform=linux-x86_64 ;;
    "Linux aarch64"|"Linux arm64") platform=linux-arm64 ;;
    *) echo "No supported Blood archive for $(uname -sm)." >&2; exit 1 ;;
esac
archive="blood-$blood_version-$platform.tar.gz"
digest=$(awk -v name="$archive" '$2 == name {print $1}' .mise/blood.sha256)
if [[ ! $digest =~ ^[0-9a-f]{64}$ ]]; then
    echo "Missing or ambiguous checksum for $archive. Review .mise/blood.sha256." >&2
    exit 1
fi

# Prefer the local archive installation, then the official versioned install.
# Only setup may fetch a new toolchain. Never switch ~/.blood/default.
blood_root="$PWD/.blood/toolchains/v$blood_version"
official="$HOME/.blood/toolchains/v$blood_version"
archive_path=${BLOOD_ARCHIVE:-}
unset BLOOD_ARCHIVE BLOOD_SETUP_SOURCE
if [[ ! -d $blood_root && -z $archive_path && -f $official/.archive-sha256 ]] &&
    [[ $(cat "$official/.archive-sha256") == "$digest" ]]; then
    blood_root=$official
fi
if [[ -n ${BLOOD_TOOLCHAIN:-} && $BLOOD_TOOLCHAIN != "$blood_version" ]]; then
    echo "Unset BLOOD_TOOLCHAIN to use the $manifest pin." >&2
    exit 1
fi
if [[ ! -x $blood_root/blood && ${1:-} == --bootstrap-compiler ]]; then
    source .mise/install-blood.sh
fi
if [[ ! -x $blood_root/blood || ! -s $blood_root/std-store/sysroot.k2 ||
      ! -s $blood_root/share/skill/SKILL.md || ! -f $blood_root/.archive-sha256 ]] ||
   [[ $(cat "$blood_root/.archive-sha256") != "$digest" ]]; then
    echo "Expected a complete Blood $blood_version at $blood_root. Run mise run setup." >&2
    exit 1
fi
export PATH="$blood_root:$PATH"

# check and build start a resident daemon on demand. CI stays process-local.
if [[ -z ${CI:-} ]]; then export BLOOD_DAEMON=${BLOOD_DAEMON:-1}; fi
