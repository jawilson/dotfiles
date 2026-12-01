#!/usr/bin/env bash
# Imperative macOS setup, run as the `bootstrap` task from mise.macos.toml.
# Every step checks first, so `mise bootstrap` can run it again. Login items are
# LaunchAgents in mise.macos.toml, not steps here.
set -euo pipefail

arch=$(uname -m)
if [ "$arch" = x86_64 ]; then
    export PATH="/opt/local/bin:/opt/local/sbin:$HOME/.local/bin:$PATH"
    for tool in oh-my-pi defaultbrowser uv gh jq; do
        if ! port installed "$tool" | grep -F '(active)' > /dev/null; then
            sudo port install "$tool"
        fi
    done
    bash "$(dirname "${BASH_SOURCE[0]}")/macos-intel-apps.sh"

    # These applications have no MacPorts equivalents; use their publishers' installers.
    if [ ! -d /Applications/Packages.app ] || [ ! -d /Applications/Docker.app ]; then
        installer_dir=$(mktemp -d)
        mount_dir="$installer_dir/mount"
        mkdir "$mount_dir"
        cleanup_installer() {
            if mount | grep -F " on $mount_dir " > /dev/null; then
                hdiutil detach "$mount_dir" || return
            fi
            rm -rf "$installer_dir"
        }
        trap cleanup_installer EXIT
        if [ ! -d /Applications/Packages.app ]; then
            curl -fL -o "$installer_dir/Packages.dmg" https://github.com/packagesdev/packages/releases/download/v1.2.11-GM/Packages.dmg
            echo 'c7d599842562b18f8dfb6e9f76fc915dde7716a263c967aaf1fe11e17d283ded  '"$installer_dir/Packages.dmg" | shasum -a 256 -c -
            hdiutil attach -nobrowse -mountpoint "$mount_dir" "$installer_dir/Packages.dmg"
            sudo installer -pkg "$mount_dir/Install Packages.pkg" -target /
            hdiutil detach "$mount_dir"
        fi
        if [ ! -d /Applications/Docker.app ]; then
            curl -fL -o "$installer_dir/Docker.dmg" https://desktop.docker.com/mac/main/amd64/Docker.dmg
            hdiutil attach -nobrowse -mountpoint "$mount_dir" "$installer_dir/Docker.dmg"
            codesign --verify --deep --strict -R 'anchor apple generic and certificate leaf[subject.OU] = "9BNSXJN65R"' "$mount_dir/Docker.app"
            sudo "$mount_dir/Docker.app/Contents/MacOS/install"
            hdiutil detach "$mount_dir"
        fi
        cleanup_installer
        trap - EXIT
    fi
else
    # mise cannot install these casks or omp's source-built formula.
    if ! brew list --formula omp > /dev/null 2>&1; then
        brew install can1357/tap/omp
    fi
    if ! brew list --cask packages > /dev/null 2>&1; then
        brew install --cask packages
    fi
    if ! brew list --cask docker-desktop > /dev/null 2>&1; then
        brew install --cask --adopt docker-desktop
    fi
fi

# Finder sidebar favorites: the home directory at the top and ~/src (created by
# [bootstrap.directories] in mise.toml) at the bottom. Compiled into a temporary
# directory, since `swift` crashes interpreting the file.
favorites_dir=$(mktemp -d)
trap 'rm -rf "$favorites_dir"' EXIT
swiftc -suppress-warnings -o "$favorites_dir/finder-favorites" "$(dirname "${BASH_SOURCE[0]}")/finder-favorites.swift"
"$favorites_dir/finder-favorites" --first "$HOME" --last "$HOME/src"

# Chrome as the default browser. macOS shows a confirmation dialog the first time; click "Use Chrome".
if [ -d "/Applications/Google Chrome.app" ] && ! defaults export com.apple.LaunchServices/com.apple.launchservices.secure - |
    plutil -convert json -o - - |
    jq -e '.LSHandlers[] | select(.LSHandlerURLScheme == "https" and .LSHandlerRoleAll == "com.google.chrome")' > /dev/null; then
    defaultbrowser chrome
fi

# 1Password as an AutoFill provider (System Settings > General > AutoFill & Passwords). The work
# profile gets 1Password from MDM, so the extension may not exist yet; run `mise bootstrap` again then.
if [ -d /Applications/1Password.app ]; then
    pluginkit -e use -i com.1password.1password.autofill-extension
else
    echo "bootstrap: 1Password is not installed; run 'mise bootstrap' again to enable its AutoFill extension" >&2
fi

# Rust toolchain. zshrc and ~/.zshenv source ~/.cargo/env; --no-modify-path stops
# rustup from appending to ~/.bashrc, which is a link into this repository.
if [ ! -x "$HOME/.cargo/bin/rustup" ]; then
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
fi

# uv tools
if ! uv tool list 2> /dev/null | grep -F 'trafilatura ' > /dev/null; then
    uv tool install trafilatura
fi

# gh extensions need a logged-in gh.
if gh auth status > /dev/null 2>&1; then
    if ! gh extension list | grep -F 'github/gh-stack' > /dev/null; then
        gh extension install github/gh-stack
    fi
else
    echo "bootstrap: run 'gh auth login', then 'mise bootstrap' again to install gh extensions" >&2
fi

# Work only: mise cannot evaluate this cask (its `postflight_steps` stanza is unsupported),
# so it is installed with brew. mise passes the active profile in MISE_ENV.
case ",${MISE_ENV:-}," in
    *,work,*)
        if ! brew list --cask lstk > /dev/null 2>&1; then
            brew install --cask localstack/tap/lstk
        fi
        ;;
    *,personal,*) ;;
    *)
        echo "bootstrap: expected active mise profile work or personal, got ${MISE_ENV:-unset}" >&2
        exit 1
        ;;
esac
