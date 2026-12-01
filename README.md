**FLEXGET UPDATE:** I have moved my flexget configuration to [jawilson/flexget-config](https://github.com/jawilson/flexget-config) since it's not necessary on all of my devices. Sorry for any inconvienience that may cause you.

# Jeff Wilson Dot Files

These are config files to set up a system the way I like it.

## Installation

Machine setup is declared in `mise*.toml` and applied by `mise bootstrap`. The install scripts (`install.sh` / `install.ps1`) install the prerequisites, record the profile, and run `mise bootstrap`. macOS uses Homebrew on Apple Silicon and MacPorts on Intel.

### New Mac

1. Wait for JumpCloud to install its apps (work).
2. Sign in to 1Password and turn on its SSH agent (git SSH access and commit signing use it). On personal Macs, install 1Password manually first; it is not installed by this setup.
3. Sign in to the App Store.
4. Run:

       xcode-select --install
       git clone https://github.com/jawilson/dotfiles.git ~/src/dotfiles
       ~/src/dotfiles/install.sh --profile work

   On macOS, bootstrap puts your home folder at the top of Finder Favorites and `~/src` at the bottom.

   On Intel Macs, the personal profile uses MacPorts in `/opt/local`; install it with `~/src/dotfiles/install.sh --profile personal`. It requires mise 2026.11.11 or newer and may require administrator access and source builds. Install Apple's Command Line Tools first. Run the installer in a native shell rather than under Rosetta. Intel work-profile setup is not configured.

   Some Intel apps use pinned vendor downloads rather than MacPorts; their versions and checksums are maintained in `tools/bootstrap/macos-intel-*.sh`. Docker and Karabiner still require their first-run setup and permissions.

### Debian/Ubuntu

Clone the repo, then run `./install.sh --profile <profile>`.

### Windows

Clone the repo, then run `.\install.ps1 -Profile <profile>` in PowerShell (or `./install.sh --profile <profile>` in MSYS2/Git Bash).

### Profiles

`work` or `personal`. The choice is remembered in `.miserc.local.toml`.

### Day to day

Run these from the repository (mise reads the platform and profile files only from the repository directory):

- `mise bootstrap` reapplies everything.
- `mise bootstrap status --missing` reports drift.
- `mise bootstrap packages upgrade` upgrades configured packages; on Intel, update MacPorts itself separately with `sudo port selfupdate`.
- `mise dot apply` after editing links.
- zsh-autosuggestions, zsh-better-npm-completion and powerlevel10k are cloned by `[bootstrap.repos]` in `mise.toml`, pinned to a tag or commit. To upgrade one, change its `ref` and run `mise bootstrap repos apply`.
- If one package fails on a new machine, `mise bootstrap --skip packages` attempts the rest; steps that need the missing package may still fail.
- Node and npm come from mise (`node` in `config/mise/config.toml`). A block in `~/.zshenv` puts mise's shims on PATH for every zsh, including non-interactive ones; interactive shells use full activation. On Windows (MSYS2 zsh) there is no `~/.zshenv` block and no activation, because native Windows `mise.exe` emits Windows paths that break MSYS2 zsh; `zshrc` adds the shims directory instead. PowerShell and cmd get the shims from the PowerShell profile and `cmdrc.bat`. Existing machines: run `mise bootstrap`, then `brew uninstall fnm` (macOS) and delete `~/.fnm` (Linux).
- Credentials (API keys, tokens) come from [fnox](https://fnox.jdx.dev). Installation and updates that change `fnox.toml` offer to sync them from 1Password (work) or Vaultwarden (personal). Run `mise run credentials:sync` manually after changing a vault credential, then open a new shell.

### Manual follow-ups on a new Mac

- Add the U.S. and Dvorak input sources (System Settings > Keyboard > Text Input > Input Sources). To use Wilson Dvorak, install it by hand from `~/src/wilson-dvorak`, enable it there, then run `mise bootstrap` again as usual and reload Hammerspoon (menu bar icon > Reload Config); until it is enabled, Hammerspoon uses standard Dvorak.
- Log out and back in. The modifier remap and Dark Mode need a new login.
- Grant Accessibility and Screen Recording to Karabiner, Hammerspoon, Rectangle, DockDoor, MonitorControl, and FineTune.
- Sign in to VS Code Settings Sync and Docker (and Tailscale on the work profile).
- Run `gh auth login`, then `mise bootstrap` again (installs `gh-stack`).
- Click "Use Chrome" when macOS asks to confirm the default browser (macOS requires a click). Set the other default handlers: VS Code for plain text, Ghostty for executables.
