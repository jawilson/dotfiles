#!/usr/bin/env bash
# Install Intel-compatible publisher releases missing from MacPorts.
set -euo pipefail

if [ "$(uname -s)" != Darwin ] || [ "$(uname -m)" != x86_64 ]; then
    echo "macos-intel-apps.sh requires an Intel Mac" >&2
    exit 1
fi

tmp=$(mktemp -d)
mount="$tmp/mount"
mkdir "$mount"
cleanup() {
    if [ "$mounted" = yes ]; then
        hdiutil detach "$mount" >/dev/null || { echo "Could not detach $mount" >&2; return 1; }
    fi
    rm -rf "$tmp"
}
mounted=no
trap cleanup EXIT

download() {
    curl --fail --location --silent --show-error --proto '=https' --proto-redir '=https' --tlsv1.2 "$1" -o "$2"
}
verify_sha256() {
    echo "$1  $2" | shasum -a 256 -c -
}
attach() {
    hdiutil attach "$1" -nobrowse -readonly -mountpoint "$mount" >/dev/null
    mounted=yes
}
detach() {
    hdiutil detach "$mount" >/dev/null
    mounted=no
}
install_app() {
    local app="$1"
    if [ -w /Applications ]; then
        ditto "$app" "/Applications/$(basename "$app")"
    else
        sudo ditto "$app" "/Applications/$(basename "$app")"
    fi
}

install_dmg() {
    local name="$1" url="$2" checksum="$3"
    if [ ! -d "/Applications/$name.app" ]; then
        download "$url" "$tmp/app.dmg"
        verify_sha256 "$checksum" "$tmp/app.dmg"
        attach "$tmp/app.dmg"
        install_app "$mount/$name.app"
        detach
    fi
}

install_dmg DockDoor 'https://github.com/ejbills/DockDoor/releases/download/1.42.5/DockDoor.dmg' dced8f338319ab22e49101b00d44cbac79c33ab96c16abc2414abcf1c0825021
install_dmg FineTune 'https://github.com/ronitsingh10/FineTune/releases/download/v1.9.0/FineTune.dmg' 2b8af93c0f1be1870d490ffe3e8a5ef2e17bc83bf48cfc5b4b83791861cdf22e
install_dmg MonitorControl 'https://github.com/MonitorControl/MonitorControl/releases/download/v4.4.0/MonitorControl.4.4.0.dmg' e058da598b92f6ca674f4398c0b6fa49b3b5567ccfddccf6c6a5b23c5c625612
install_dmg Rectangle 'https://github.com/rxhanson/Rectangle/releases/download/v2.0.5/Rectangle2.0.5.dmg' 4dec773a2f550d64147d88e07d987ce8119bdff045f1c6993a9a5eeb9f68496c
install_dmg Ukelele 'https://software.sil.org/downloads/r/ukelele/Ukelele_3.7.1.dmg' 65231a447025a8c6ea4bd50f0c5bf0c3aa4cbe9ea484fb7808ea3ecb9080fe6b

if [ ! -d '/Applications/Google Chrome.app' ]; then
    echo 'Installing Google Chrome'
    download 'https://dl.google.com/chrome/mac/universal/stable/GGRO/googlechrome.dmg' "$tmp/chrome.dmg"
    attach "$tmp/chrome.dmg"
    codesign --verify --deep --strict --verbose=2 -R 'anchor apple generic and identifier "com.google.Chrome" and certificate leaf[subject.OU] = "EQHXZ8M8AV"' "$mount/Google Chrome.app"
    install_app "$mount/Google Chrome.app"
    detach
fi

if [ ! -d '/Applications/Visual Studio Code.app' ]; then
    echo 'Installing Visual Studio Code'
    download 'https://update.code.visualstudio.com/1.148.0/darwin/stable' "$tmp/vscode.zip"
    verify_sha256 6fbb0b8ef92530b28c8eb944fc47f129e40305b1913987af2b0e1553ca14ad6b "$tmp/vscode.zip"
    ditto -x -k "$tmp/vscode.zip" "$tmp/vscode"
    install_app "$tmp/vscode/Visual Studio Code.app"
fi

if [ ! -d /Applications/Ghostty.app ]; then
    echo 'Installing Ghostty'
    download 'https://release.files.ghostty.org/1.4.0/Ghostty.dmg' "$tmp/ghostty.dmg"
    verify_sha256 3a02075dbd24318d778426af41dee5507d53ecc4578ede96912ec9ce6d18d3e8 "$tmp/ghostty.dmg"
    attach "$tmp/ghostty.dmg"
    install_app "$mount/Ghostty.app"
    detach
fi

if [ ! -d /Applications/Hammerspoon.app ]; then
    echo 'Installing Hammerspoon'
    download 'https://github.com/Hammerspoon/hammerspoon/releases/download/1.1.1/Hammerspoon-1.1.1.zip' "$tmp/hammerspoon.zip"
    verify_sha256 11bb1c90faf5427f37c7bd4fe7eab9774ae43e1d5cb020c5b3088dac32849efa "$tmp/hammerspoon.zip"
    ditto -x -k "$tmp/hammerspoon.zip" "$tmp/hammerspoon"
    install_app "$tmp/hammerspoon/Hammerspoon.app"
fi

if [ ! -d /Applications/Karabiner-Elements.app ]; then
    echo 'Installing Karabiner-Elements (administrator password required)'
    download 'https://github.com/pqrs-org/Karabiner-Elements/releases/download/v17.0.0/Karabiner-Elements-17.0.0.dmg' "$tmp/karabiner.dmg"
    verify_sha256 97730c7d4dc831cf2fb5b5ee534ed19f885b205bf8470bf6b201f932046a53aa "$tmp/karabiner.dmg"
    attach "$tmp/karabiner.dmg"
    sudo installer -pkg "$mount/Karabiner-Elements.pkg" -target /
    detach
    echo 'Karabiner-Elements requires permissions in System Settings; open its settings to finish setup.'
fi

fonts="$HOME/Library/Fonts"
manifest="$fonts/.meslo-nerd-font-3.5.1"
missing=no
if [ ! -s "$manifest" ]; then
    missing=yes
else
    while IFS= read -r font; do
        if [ ! -f "$fonts/$font" ]; then
            missing=yes
            break
        fi
    done < "$manifest"
fi
if [ "$missing" = yes ]; then
    echo 'Installing Meslo Nerd Font'
    download 'https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/Meslo.zip' "$tmp/meslo.zip"
    verify_sha256 fb104893ecd8f57e8afacbc0a7086b42657120448d056d6093c728a9afb8e237 "$tmp/meslo.zip"
    mkdir -p "$fonts" "$tmp/meslo"
    ditto -x -k "$tmp/meslo.zip" "$tmp/meslo"
    for font in "$tmp"/meslo/*.ttf; do
        [ -f "$font" ] || { echo 'Meslo archive contains no fonts' >&2; exit 1; }
        name=$(basename "$font")
        [ -e "$fonts/$name" ] || cp "$font" "$fonts/$name"
        printf '%s\n' "$name" >> "$tmp/fonts-manifest"
    done
    cp "$tmp/fonts-manifest" "$manifest"
fi
