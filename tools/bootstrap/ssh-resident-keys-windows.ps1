[CmdletBinding(DefaultParameterSetName = 'Discovery')]
param(
  [Parameter(ParameterSetName = 'Discovery')][string]$Sudo,
  [Parameter(Mandatory = $true, ParameterSetName = 'Discovery')][string]$Directory,
  [Parameter(Mandatory = $true, ParameterSetName = 'Discovery')][string]$Keygen,
  [Parameter(ParameterSetName = 'Discovery')][switch]$Worker,
  [Parameter(ParameterSetName = 'Discovery')][string]$Pipe,
  [Parameter(Mandatory = $true, ParameterSetName = 'Permissions')][string]$Path,
  [Parameter(Mandatory = $true, ParameterSetName = 'Permissions')][string]$Sid
)

$ErrorActionPreference = 'Stop'
if ($PSCmdlet.ParameterSetName -eq 'Permissions') {
  $user = New-Object System.Security.Principal.SecurityIdentifier($Sid)
  $acl = New-Object System.Security.AccessControl.FileSecurity
  $acl.SetOwner($user)
  $acl.SetAccessRuleProtection($true, $false)
  $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($user, 'FullControl', 'Allow')))
  Set-Acl -LiteralPath $Path -AclObject $acl
  return
}
if ($Worker) {
  $client = New-Object System.IO.Pipes.NamedPipeClientStream('.', $Pipe, 'Out')
  try {
    $client.Connect(30000)
    $code = 1
    try {
      Set-Location -LiteralPath $Directory
      $global:LASTEXITCODE = 0
      & $Keygen -K
      $code = $LASTEXITCODE
    } catch {
      Write-Error $_ -ErrorAction Continue
    }
    $writer = New-Object System.IO.StreamWriter($client)
    $writer.WriteLine($code)
    $writer.Flush()
  } finally {
    Set-Location -LiteralPath $env:SystemRoot
    [Environment]::CurrentDirectory = $env:SystemRoot
    $client.Dispose()
  }
  exit $code
}

$name = 'dotfiles-ssh-' + [guid]::NewGuid().ToString('N')
$security = New-Object System.IO.Pipes.PipeSecurity
foreach ($principal in @([Security.Principal.WindowsIdentity]::GetCurrent().User, (New-Object Security.Principal.SecurityIdentifier('S-1-5-32-544')))) {
  $rule = New-Object System.IO.Pipes.PipeAccessRule($principal, 'ReadWrite', 'Allow')
  $security.AddAccessRule($rule)
}
$server = [System.IO.Pipes.NamedPipeServerStream]::new($name, 'In', 1, 'Byte', 'Asynchronous', 0, 0, $security)
try {
  $pending = $server.WaitForConnectionAsync()
  & $Sudo --chdir $Directory (Join-Path $PSHOME 'powershell.exe') -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath -Worker -Directory $Directory -Keygen $Keygen -Pipe $name
  if ($LASTEXITCODE -ne 0) { throw "sudo failed (exit $LASTEXITCODE)." }
  if (-not $pending.Wait(30000)) { throw 'Elevated SSH key discovery did not start.' }
  $reader = New-Object System.IO.StreamReader($server)
  $result = $reader.ReadToEnd().Trim()
  if ($result -ne '0') { throw "Elevated SSH key discovery failed or was interrupted (exit: $result)." }
} finally {
  $server.Dispose()
}
