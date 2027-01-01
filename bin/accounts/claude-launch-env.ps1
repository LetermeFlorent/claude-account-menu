. Import-ClmModule claude-state, claude-file-io
$script:LaunchEnvName = "env"
$script:LaunchEnvKept = @("CLAUDE_CONFIG_DIR", "DISABLE_LOGIN_COMMAND")

function ConvertFrom-LaunchEnv {
  param([string]$Text)
  foreach ($line in $Text -split "\r?\n") {
    if ($line -notmatch '^\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)=(.*?)\s*$') { continue }
    $name = $Matches[1]
    $value = $Matches[2]
    if ($script:LaunchEnvKept -contains $name) { continue }
    if ($value -match '^"(.*)"$' -or $value -match "^'(.*)'$") { $value = $Matches[1] }
    [PSCustomObject]@{ Name = $name; Value = $value }
  }
}

function Read-LaunchEnv {
  $path = Get-StatePath $script:LaunchEnvName
  if (-not [IO.File]::Exists($path)) { return }
  try { ConvertFrom-LaunchEnv (Read-SharedText $path) } catch { Write-Verbose $_.Exception.Message }
}

function Set-LaunchVar {
  param([string]$Name, $Value)
  if ($null -eq $Value) { Remove-Item -LiteralPath ("Env:" + $Name) -ErrorAction SilentlyContinue }
  else { Set-Item -LiteralPath ("Env:" + $Name) -Value $Value }
}

function Invoke-WithLaunchEnv {
  param([scriptblock]$Action)
  $before = New-Object System.Collections.Stack
  try {
    foreach ($var in @(Read-LaunchEnv)) {
      $before.Push(@($var.Name, [Environment]::GetEnvironmentVariable($var.Name)))
      Set-LaunchVar $var.Name $var.Value
    }
    & $Action
  } finally {
    foreach ($old in $before) { Set-LaunchVar $old[0] $old[1] }
  }
}
