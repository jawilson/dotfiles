#!/usr/bin/env bash
set -euo pipefail

if [ ! -t 0 ]; then
    echo 'Run this test in a terminal.' >&2
    exit 1
fi
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" SSH_KEYGEN="$tmp/ssh-keygen"
mkdir -p "$HOME/.ssh"
cat > "$SSH_KEYGEN" <<'EOF'
#!/usr/bin/env bash
[ "$1" = -K ] || exit 1
[ "${FAIL_DISCOVERY:-0}" = 0 ] || exit 1
[ "${EMPTY_DISCOVERY:-0}" = 0 ] || exit 0
printf 'handle one\n' > id_ed25519_sk_rk
printf 'public one\n' > id_ed25519_sk_rk.pub
printf 'handle two\n' > id_ed25519_sk_rk_example
printf 'public two\n' > id_ed25519_sk_rk_example.pub
EOF
chmod +x "$SSH_KEYGEN"
printf 'existing private\n' > "$HOME/.ssh/id_ed25519_sk_rk"
printf 'existing public\n' > "$HOME/.ssh/id_ed25519_sk_rk.pub"

bash "$repo/tools/bootstrap/ssh-resident-keys.sh"
[ "$(cat "$HOME/.ssh/id_ed25519_sk_rk")" = 'existing private' ]
[ "$(cat "$HOME/.ssh/id_ed25519_sk_rk.pub")" = 'existing public' ]
[ "$(cat "$HOME/.ssh/id_ed25519_sk_rk_1")" = 'handle one' ]
[ "$(cat "$HOME/.ssh/id_ed25519_sk_rk_example")" = 'handle two' ]
grep -Fxq '    IdentityFile ~/.ssh/id_ed25519_sk_rk_1' "$HOME/.ssh/config.resident-keys"
grep -Fxq '    IdentityFile ~/.ssh/id_ed25519_sk_rk_example' "$HOME/.ssh/config.resident-keys"
cp "$HOME/.ssh/config.resident-keys" "$tmp/config.before"
bash "$repo/tools/bootstrap/ssh-resident-keys.sh"
cmp "$tmp/config.before" "$HOME/.ssh/config.resident-keys"
[ ! -e "$HOME/.ssh/id_ed25519_sk_rk_2" ]
FAIL_DISCOVERY=1 bash "$repo/tools/bootstrap/ssh-resident-keys.sh"
cmp "$tmp/config.before" "$HOME/.ssh/config.resident-keys"
EMPTY_DISCOVERY=1 bash "$repo/tools/bootstrap/ssh-resident-keys.sh"
SSH_KEYGEN=/nonexistent bash "$repo/tools/bootstrap/ssh-resident-keys.sh" < /dev/null

if command -v cygpath >/dev/null && command -v icacls.exe >/dev/null && command -v powershell.exe >/dev/null; then
    runner="$tmp/runner with spaces"
    mkdir -p "$runner"
    cp "$repo/tools/bootstrap/"{ssh-resident-keys.sh,ssh-resident-keys-windows.ps1} "$runner/"
    cat > "$tmp/fake-sudo.ps1" <<'EOF'
if ($args[0] -ne '--chdir') { exit 1 }
$arguments = @($args | Select-Object -Skip 3 | ForEach-Object { '"' + ($_ -replace '"', '\"') + '"' })
Start-Process -FilePath $args[2] -ArgumentList ($arguments -join ' ') | Out-Null
$global:LASTEXITCODE = 0
EOF
    cat > "$tmp/fake-keygen.ps1" <<'EOF'
Start-Sleep -Milliseconds 800
if ($env:FAKE_KEYGEN_FAIL) { exit 3 }
Set-Content -NoNewline -Path id_ed25519_sk_rk -Value 'handle one'
Set-Content -NoNewline -Path id_ed25519_sk_rk.pub -Value 'public one'
Set-Content -NoNewline -Path id_ed25519_sk_rk_example -Value 'handle two'
Set-Content -NoNewline -Path id_ed25519_sk_rk_example.pub -Value 'public two'
if ($env:REMOVE_HELPER) { Remove-Item -LiteralPath $env:REMOVE_HELPER }
EOF
    export SSH_SUDO SSH_KEYGEN
    SSH_SUDO=$(cygpath -w "$tmp/fake-sudo.ps1")
    SSH_KEYGEN=$(cygpath -w "$tmp/fake-keygen.ps1")
    export SSH_USER_SID
    SSH_USER_SID=$(powershell.exe -NoProfile -Command '[Security.Principal.WindowsIdentity]::GetCurrent().User.Value' | tr -d '\r')
    HOME="$tmp/windows-home"
    export HOME
    bash "$runner/ssh-resident-keys.sh"
    export TEST_KEY
    TEST_KEY=$(cygpath -w "$HOME/.ssh/id_ed25519_sk_rk")
    # shellcheck disable=SC2016
    powershell.exe -NoProfile -Command '$acl = Get-Acl -LiteralPath $env:TEST_KEY; if ($acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $env:SSH_USER_SID -or -not $acl.AreAccessRulesProtected -or @($acl.Access).Count -ne 1 -or $acl.Access[0].IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value -ne $env:SSH_USER_SID) { exit 1 }'
    HOME="$tmp/failing-home"
    export HOME
    if REMOVE_HELPER="$(cygpath -w "$runner/ssh-resident-keys-windows.ps1")" bash "$runner/ssh-resident-keys.sh"; then
        echo 'Expected permission setup to fail.' >&2
        exit 1
    fi
    [ ! -e "$HOME/.ssh/id_ed25519_sk_rk" ]
    [ ! -e "$HOME/.ssh/id_ed25519_sk_rk.pub" ]
    cp "$repo/tools/bootstrap/ssh-resident-keys-windows.ps1" "$runner/"
    HOME="$tmp/interrupted-home"
    export HOME
    FAKE_KEYGEN_FAIL=1 bash "$runner/ssh-resident-keys.sh"
    [ ! -e "$HOME/.ssh/id_ed25519_sk_rk" ]
fi
printf 'Resident SSH key import tests passed.\n'
