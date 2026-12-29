#!/usr/bin/env bash
# Import resident key handles without replacing existing SSH identities.
set -euo pipefail

if [ ! -t 0 ]; then
    echo "bootstrap: skipping resident SSH keys without an interactive terminal"
    exit 0
fi

umask 077
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if [ -n "${SSH_SUDO:-}" ]; then
    windows_helper=$(cygpath -w "$(dirname "${BASH_SOURCE[0]}")/ssh-resident-keys-windows.ps1")
    # Allow an elevated administrator to write here while keeping the invoking user access.
    MSYS2_ARG_CONV_EXCL='*' icacls.exe "$(cygpath -w "$tmp")" /inheritance:r \
        /grant:r "*${SSH_USER_SID}:(OI)(CI)F" '*S-1-5-32-544:(OI)(CI)F' > /dev/null
    keygen=(powershell.exe -NoProfile -ExecutionPolicy Bypass -File
        "$windows_helper"
        -Sudo "$SSH_SUDO" -Directory "$(cygpath -w "$tmp")" -Keygen "$SSH_KEYGEN")
else
    keygen=("${SSH_KEYGEN:-ssh-keygen}" -K)
fi

# ssh-keygen writes fixed filenames, so never run it in ~/.ssh.
if ! (cd "$tmp" && "${keygen[@]}"); then
    echo "bootstrap: resident SSH key discovery failed; connect the YubiKey and rerun mise bootstrap if needed" >&2
    exit 0
fi

mkdir -p "$HOME/.ssh"
config="$HOME/.ssh/config.resident-keys"
found=0
for public in "$tmp"/*.pub; do
    [ -f "$public" ] || continue
    key=${public%.pub}
    [ -f "$key" ] || continue
    found=1
    name=${key##*/}
    case "$name" in
        *[!a-zA-Z0-9_.-]*|'') echo "bootstrap: unsupported resident key filename: $name" >&2; exit 1 ;;
    esac
    dest="$HOME/.ssh/$name"
    suffix=0
    while [ -e "$dest" ] || [ -L "$dest" ] || [ -e "$dest.pub" ] || [ -L "$dest.pub" ]; do
        if [ -f "$dest" ] && [ -f "$dest.pub" ] && [[ $(<"$public") == "$(<"$dest.pub")" ]]; then
            break
        fi
        suffix=$((suffix + 1))
        dest="$HOME/.ssh/${name}_$suffix"
    done
    if [ ! -e "$dest" ] && [ ! -L "$dest" ]; then
        cp -n "$key" "$dest"
        cp -n "$public" "$dest.pub"
        if [ -n "${SSH_SUDO:-}" ]; then
            for installed in "$dest" "$dest.pub"; do
                if ! powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$windows_helper" \
                    -Path "$(cygpath -w "$installed")" -Sid "$SSH_USER_SID"; then
                    rm -f "$dest" "$dest.pub"
                    echo "bootstrap: could not secure resident key $dest" >&2
                    exit 1
                fi
            done
        fi
        if [[ $(<"$key") != "$(<"$dest")" || $(<"$public") != "$(<"$dest.pub")" ]]; then
            echo "bootstrap: could not safely install resident key $dest" >&2
            exit 1
        fi
    fi
    identity="    IdentityFile ~/.ssh/${dest##*/}"
    if [ ! -f "$config" ] || ! grep -Fxq -- "$identity" "$config"; then
        printf '%s\n' "$identity" >> "$config"
    fi
    echo "bootstrap: resident SSH key available at $dest"
done
if [ "$found" -eq 0 ]; then
    echo "bootstrap: no resident SSH keys found"
fi
