#!/usr/bin/env bash
# Installs what `mise bootstrap` cannot install for itself, records the
# profile, then runs `mise bootstrap`. Everything else lives in mise*.toml.
# Usage: ./install.sh [--profile work|personal] [--no-run-zsh]

#region Script setup

# Get script directory with fallback if dirname isn't available
if command -v dirname &> /dev/null; then
    script_dir=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
else
    script_dir=$( cd -- "${BASH_SOURCE[0]%/*}" &> /dev/null && pwd )
fi

# shellcheck disable=SC1091
source "${script_dir}/tools/common.sh"

profile=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --profile)
            if [[ $# -lt 2 || ( "$2" != work && "$2" != personal ) ]]; then
                echo "Error: --profile requires work or personal."
                exit 1
            fi
            profile="$2"
            shift 2
            ;;
        --no-run-zsh)
            # Do not start zsh after setup
            RUNZSH=no
            shift
            ;;
        *)
            echo "Unknown argument: $1"
            shift
            ;;
    esac
done

# Only default to "yes" for RUNZSH if in interactive mode
if [ -t 0 ]; then
    # Terminal is interactive
    RUNZSH=${RUNZSH:-yes}
else
    # Non-interactive mode
    RUNZSH=${RUNZSH:-no}
fi

#endregion

# The profile selects mise.<profile>.toml; .miserc.local.toml keeps it for later runs.
miserc_local="${script_dir}/.miserc.local.toml"
if [ -z "$profile" ] && [ -f "$miserc_local" ]; then
    profile=$(sed -n 's/^env = \["\(.*\)"\]$/\1/p' "$miserc_local")
fi
if [ -z "$profile" ] && [ -t 0 ]; then
    read -r -p "Profile (work or personal): " profile
fi
case "$profile" in
    work|personal) ;;
    *)
        echo "Error: choose a profile with --profile work or --profile personal."
        exit 1
        ;;
esac
printf 'env = ["%s"]\n' "$profile" > "$miserc_local" || exit 1

#region Prerequisites mise cannot install itself

if is_windows_native; then
    if [ -n "$LOCALAPPDATA" ]; then
        winget_links=$(cygpath -u "$LOCALAPPDATA/Microsoft/WinGet/Links" 2>/dev/null || echo "$LOCALAPPDATA/Microsoft/WinGet/Links")
        export PATH="$winget_links:$PATH"
    fi
    export PATH="$HOME/AppData/Local/Microsoft/WinGet/Links:$HOME/.local/bin:$HOME/scoop/shims:$PATH"

    if ! command -v mise &> /dev/null; then
        winget_cmd="winget"
        command -v winget &> /dev/null || winget_cmd="winget.exe"
        "$winget_cmd" install --id jdx.mise -e --accept-source-agreements --accept-package-agreements || "$winget_cmd" install jdx.mise || exit 1
        hash -r 2>/dev/null || true
    fi
else
    export PATH="$HOME/.local/bin:$PATH"
fi

if is_macos; then
    if [ "$(uname -m)" = "x86_64" ] && [ "$(sysctl -in hw.optional.arm64 2>/dev/null)" = "1" ]; then
        echo "Error: run this installer in a native Apple Silicon shell, not under Rosetta." >&2
        exit 1
    fi
    if [ "$(uname -m)" = "x86_64" ]; then
        export PATH="/opt/local/bin:/opt/local/sbin:$PATH"
        if ! command -v port &> /dev/null; then
            macos_version=$(sw_vers -productVersion) || exit 1
            case "$macos_version" in
                10.6|10.6.*) macports_os=10.6-SnowLeopard; macports_sha=cc00d3504ecb036b9b6da7e44c99c2e0ec62ddaad3252e9e5ea43a52b5fc298b ;;
                10.7|10.7.*) macports_os=10.7-Lion; macports_sha=1dd2c1403d8b7bc2db2dbd089dc8ab4e4bed26a017a103306cc6c8d23943dfaf ;;
                10.8|10.8.*) macports_os=10.8-MountainLion; macports_sha=021a90d6de4546badb235dc8b589a875544847866ba0d4c33d389e0d8d0939e2 ;;
                10.9|10.9.*) macports_os=10.9-Mavericks; macports_sha=91edc6dc94289c3f4f137e5f4fecb4f1316767c6954ef621745aa801f0eae356 ;;
                10.10|10.10.*) macports_os=10.10-Yosemite; macports_sha=b3cfb70a0e92dd830bd95f46c9d18d145502fb686885d11ca3573154a1a7fc7c ;;
                10.11|10.11.*) macports_os=10.11-ElCapitan; macports_sha=7fd28ea9d8047b74a6dfe02ba92e150d5ece9d89465b4ac2d0fc8b79596bef24 ;;
                10.12|10.12.*) macports_os=10.12-Sierra; macports_sha=d0706f41e6086771666be4e7d23477019fdac16ecd824e7c758b936d4bc1ef31 ;;
                10.13|10.13.*) macports_os=10.13-HighSierra; macports_sha=42f9e7fb4e4d1585b7e1718a63213c9c453e71fb9e05881fb7e8bf62a6663112 ;;
                10.14|10.14.*) macports_os=10.14-Mojave; macports_sha=69615c7bf42f41a6a21b0c72a359a96dbad0c9868b3e195cad8f3c24b3ee324b ;;
                10.15|10.15.*) macports_os=10.15-Catalina; macports_sha=f3c881950d46e59db235117942cf74df6949e0b0b0a6cc938dcf2fba2a55cf72 ;;
                11|11.*) macports_os=11-BigSur; macports_sha=eb9de14da8fccf92730b8fe3bb6a71e34ad19b72778c70b109532ed5bfd665b7 ;;
                12|12.*) macports_os=12-Monterey; macports_sha=6d2b48713c671728ac68ea9edd5d2f1581aaaa292a5bad124c6ac191b1f0cec3 ;;
                13|13.*) macports_os=13-Ventura; macports_sha=89c71950329c073e8be9e0ace89081b73d021a00deaa2b885ce0974ed06990fe ;;
                14|14.*) macports_os=14-Sonoma; macports_sha=6e6e8a96f051035b34bf5e4c48f889370056f6139f05029dbc20bedfd1b65c4a ;;
                15|15.*) macports_os=15-Sequoia; macports_sha=87b2e87ed7adc4aca947b42eb7ff991614cc0edfccb486237f2bbc75f28aae63 ;;
                26|26.*) macports_os=26-Tahoe; macports_sha=588f14ccd3c6199559a070a80e6cddd6871721a08cc434775bf54378fd667910 ;;
                27|27.*) macports_os=27-GoldenGate; macports_sha=e81cc182808a7c94f72a2121c7c7cabc9f135b88b9a88d477635f0912826da7e ;;
                *) echo "Error: no MacPorts installer configured for macOS $macos_version. Install MacPorts manually: https://www.macports.org/install.php" >&2; exit 1 ;;
            esac
            macports_pkg=$(mktemp -t macports.XXXXXX) || exit 1
            if ! curl -fsSL "https://github.com/macports/macports-base/releases/download/v2.12.7/MacPorts-2.12.7-${macports_os}.pkg" -o "$macports_pkg" ||
               [ "$(shasum -a 256 "$macports_pkg" | awk '{print $1}')" != "$macports_sha" ]; then
                rm -f "$macports_pkg"
                echo "Error: MacPorts installer download or checksum verification failed." >&2
                exit 1
            fi
            if ! sudo installer -pkg "$macports_pkg" -target /; then
                rm -f "$macports_pkg"
                echo "Error: MacPorts installation failed." >&2
                exit 1
            fi
            rm -f "$macports_pkg"
            hash -r
            if ! command -v port &> /dev/null; then
                echo "Error: MacPorts installation did not provide port." >&2
                exit 1
            fi
        fi
        # MacPorts' mas requires a full Xcode build on Intel Sequoia. Use the
        # publisher's prebuilt package so mise can install App Store apps.
        if ! command -v mas &> /dev/null && [ ! -x /usr/local/bin/mas ]; then
            mas_pkg=$(mktemp -t mas.XXXXXX) || exit 1
            if ! curl -fsSL https://github.com/mas-cli/mas/releases/download/v7.0.0/mas-7.0.0-x86_64.pkg -o "$mas_pkg" ||
               [ "$(shasum -a 256 "$mas_pkg" | awk '{print $1}')" != "9bca1de1fb6ea19c9e0b9d7b7c85249020c9ed65a9d434c2ef40896a2f3395f9" ]; then
                rm -f "$mas_pkg"
                echo "Error: mas installer download or checksum verification failed." >&2
                exit 1
            fi
            if ! sudo installer -pkg "$mas_pkg" -target /; then
                rm -f "$mas_pkg"
                echo "Error: mas installation failed." >&2
                exit 1
            fi
            rm -f "$mas_pkg"
            hash -r
        fi
    else
        if ! command -v brew &> /dev/null && [ ! -x /opt/homebrew/bin/brew ] && [ ! -x /usr/local/bin/brew ]; then
            brew_installer=$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh) || exit 1
            /bin/bash -c "$brew_installer" || exit 1
        fi

        # The installer cannot change this shell's PATH, so look for brew by path.
        if [ -x /opt/homebrew/bin/brew ]; then
            brew_env=$(/opt/homebrew/bin/brew shellenv) || exit 1
        elif [ -x /usr/local/bin/brew ]; then
            brew_env=$(/usr/local/bin/brew shellenv) || exit 1
        else
            echo "Error: Homebrew is not installed."
            exit 1
        fi
        eval "$brew_env" || exit 1
    fi
fi

if command -v apt-get &> /dev/null; then
    sudo apt-get update -q || exit 1
    sudo apt-get install -qy curl ca-certificates || exit 1
fi

if ! is_windows_native && ! command -v mise &> /dev/null; then
    curl -fsSL https://mise.run | sh || exit 1
fi

if ! command -v mise &> /dev/null; then
    echo "Error: mise is not installed and could not be installed automatically."
    echo "Please install mise manually (https://mise.jdx.dev/installing-mise.html) and re-run this script."
    exit 1
fi

#endregion

# Run from the repository: .miserc.toml and .miserc.local.toml (platform and profile
# files) are read only from the working directory, not through `mise -C`.
(
    cd "$script_dir" || exit 1
    mise trust ./mise.toml || exit 1
    mise -E "$profile" bootstrap --yes --force-dotfiles --skip-dirty || exit 1
    if [ -t 0 ]; then
        read -r -p "Sync credentials now? [y/N] " answer
        if [[ "$answer" == [yY]* ]]; then
            mise -E "$profile" run credentials:sync || exit 1
        fi
    else
        echo "Run 'mise run credentials:sync' to sync credentials."
    fi
) || exit 1

ZSH=${ZSH:-$HOME/.oh-my-zsh}

# Run zsh if available and configured
if [[ "$RUNZSH" = "yes" ]] && command -v zsh &> /dev/null && [ -f "$ZSH/oh-my-zsh.sh" ]; then
    echo "ZSH and Oh My Zsh are configured."

    current_shell="${SHELL:-}"
    current_shell_name="${current_shell##*/}"
    current_proc="$(ps -o comm= -p $$ 2>/dev/null | tr -d '[:space:]')"
    parent_proc="$(ps -o comm= -p "$PPID" 2>/dev/null | tr -d '[:space:]')"

    if [[ -n "${ZSH_VERSION:-}" ]] || [[ "$current_shell_name" == "zsh" ]] || [[ "$current_proc" == "zsh" ]] || [[ "$parent_proc" == "zsh" ]]; then
        echo "Open a new ZSH session to load the updated configuration."
        # shellcheck disable=SC2317
        return 0 2>/dev/null || exit 0
    fi

    echo "Starting a new login ZSH session..."
    exec zsh -l
fi
