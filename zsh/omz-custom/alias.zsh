# dotfiles
alias dotfiles='git --git-dir=$DOTFILES_DIR/.git --work-tree=$DOTFILES_DIR'
dotfiles-update() {
    local local_changes_mode dot_apply_mode bootstrap_mode
    zstyle -s ':dotfiles:update' local-changes local_changes_mode
    zstyle -s ':dotfiles:update' dot-apply dot_apply_mode
    zstyle -s ':dotfiles:update' bootstrap bootstrap_mode
    DOTFILES_UPDATE_LOCAL_CHANGES="${DOTFILES_UPDATE_LOCAL_CHANGES:-${local_changes_mode:-prompt}}" \
    DOTFILES_UPDATE_DOT_APPLY="${DOTFILES_UPDATE_DOT_APPLY:-${dot_apply_mode:-auto}}" \
    DOTFILES_UPDATE_BOOTSTRAP="${DOTFILES_UPDATE_BOOTSTRAP:-${bootstrap_mode:-auto}}" \
        zsh "$DOTFILES_DIR/tools/dotfiles-update.zsh" "$@"
}

if (( ! $+commands[ssh-copy-id] )); then
    # shortcut: supports one public key and destination only; use OpenSSH's tool for other options.
    ssh-copy-id() {
        local key="$HOME/.ssh/id_ed25519.pub"
        if [[ $1 == -i && $# -ge 2 ]]; then
            key=$2
            shift 2
        fi
        if (( $# != 1 )) || [[ $1 == -* || ! -s $key ]]; then
            print -u2 "Usage: ssh-copy-id [-i public_key_file] user@host (key must exist and be nonempty)"
            return 1
        fi
        ssh "$1" 'umask 077; mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys' < "$key"
    }
fi

# ls
alias ls='eza --group-directories-first --icons=auto --color=auto'
# Long views
alias l='eza -blF --git --header --group-directories-first --icons=auto --color=auto'
alias ll='eza -la --git --header --octal-permissions --group-directories-first --icons=auto --color=auto'
alias la='eza -la --git --header --group-directories-first --icons=auto --color=auto'
alias lm='eza -l --git --header --sort=modified --reverse --group-directories-first --icons=auto --color=auto'
# Compact and specialist views
alias l1='eza --oneline --group-directories-first --icons=auto --color=auto'
alias lt='eza --tree --level=2 --group-directories-first --icons=auto --color=auto'
alias l.='eza -a --oneline --color=never | grep -E "^\."'

# grep
alias grep='grep --color=auto'
alias fgrep='fgrep --color=auto'
alias egrep='egrep --color=auto'

# ack-grep
alias "ack"="ack-grep"

# awk
alias dedup="awk '!seen[$0]++'"

# plex
alias plexup="sudo sh -c \"rm -rf /tmp/pms && install -d /tmp/pms && wget --content-disposition https://plex.tv/downloads/latest/1\?channel\=8\&build\=linux-ubuntu-x86_64\&distro\=ubuntu\&X-Plex-Token\=ZYD6a4uHqssyqpUnKy8d --directory-prefix=/tmp/pms/ && find '/tmp/pms/' -type f | head -1 | xargs -I{} dpkg -i '{}' && rm -rf /tmp/pms\""
alias plexpyup="docker pull linuxserver/plexpy && if docker stop plexpy >/dev/null 2>&1; then  docker rm plexpy >/dev/null; fi && \
docker run \
  --name=plexpy -v /media/raid/plexmediaserver/plexpy:/config --restart always \
  -v \"/media/raid/plexmediaserver/Library/Application Support/Plex Media Server/Logs\":/logs:ro \
  -e PGID=115 -e PUID=110 \
  -e TZ=America/New_York \
  -p 8181:8181 \
  -d linuxserver/plexpy"

# docker
alias docker-compose="docker compose"
alias dlggh="get-cred-password GHCR_TOKEN | docker login ghcr.io -u PAT --password-stdin"
alias dlgaws="aws ecr get-login-password | docker login --username AWS --password-stdin \$(aws sts get-caller-identity --query Account --output text).dkr.ecr.\$(aws configure get region).amazonaws.com"
alias dlga="dlgaws; dlggh"

# github
alias ghc="gh copilot"
alias ghcs="gh copilot suggest"

# project cleaning
alias vsclean='git clean -xdf \
  -e "*.env" \
  -e "*.user" \
  -e ".vs" \
  -e "*.*proj" \
  -e "*.cs" \
  -e "*.c" \
  -e "*.cpp" \
  -e "*.h"'
alias tsclean='git clean -xdf \
  -e ".env*" \
  -e "*.ts" \
  -e "!*.d.ts" \
  -e "node_modules/" \
  -e "cdk.out/"'
