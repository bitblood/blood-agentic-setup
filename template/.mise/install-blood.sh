# Called by setup through project.sh. Verify and extract one private snapshot.
install_compiler() (
    set -euo pipefail
    if [[ -e $blood_root || -L $blood_root ]]; then
        echo "Refusing to overwrite an incomplete installation at $blood_root." >&2
        exit 1
    fi
    mkdir -p .blood/toolchains
    stage=$(mktemp -d .blood/toolchains/.setup.XXXXXX)
    cleanup() {
        # The compiler ships read-only std-store subdirectories.
        if [[ -d $stage/root/std-store ]]; then
            find "$stage/root/std-store" -type d -exec chmod u+w {} +
        fi
        rm -rf "$stage"
    }
    trap cleanup EXIT
    if [[ -n $archive_path ]]; then
        cp "$archive_path" "$stage/archive"
    elif [[ ${BLOOD_OFFLINE:-0} == 1 ]]; then
        echo "Offline setup requires BLOOD_ARCHIVE or an installed Blood $blood_version." >&2
        exit 1
    else
        curl --proto '=https' --proto-redir '=https' --fail --location --silent --show-error --retry 2 \
            "https://github.com/anomalyco/blood/releases/download/v$blood_version/$archive" \
            -o "$stage/archive"
    fi
    if command -v sha256sum >/dev/null; then
        actual=$(sha256sum <"$stage/archive")
    else
        actual=$(shasum -a 256 <"$stage/archive")
    fi
    if [[ ${actual%% *} != "$digest" ]]; then
        echo "Checksum mismatch for $archive." >&2
        exit 1
    fi
    mkdir "$stage/root"
    tar -xzf "$stage/archive" -C "$stage/root"
    if [[ ! -x $stage/root/blood || ! -s $stage/root/std-store/sysroot.k2 ||
          ! -s $stage/root/share/skill/SKILL.md ]] ||
       [[ $(cat "$stage/root/share/skill/.version") != "$blood_version" ]]; then
        echo "Incomplete Blood archive for $blood_version." >&2
        exit 1
    fi
    printf '%s\n' "$digest" >"$stage/root/.archive-sha256"
    mv "$stage/root" "$blood_root"
)
install_compiler
