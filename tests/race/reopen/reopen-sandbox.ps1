. (Join-Path (Split-Path -Parent $PSScriptRoot) "race-helpers.ps1")
. (Join-Path $PSScriptRoot "trame-fake.ps1")
$script:ReopenId = "286f3cdc-9991-404f-a759-f55b73b0f639"
$script:ReopenChild = Join-Path $PSScriptRoot "reopen-child.ps1"

function New-ReopenCase {
  param([string]$Name, [string]$Folder = "", [switch]$Missing)
  $root = Join-Path $script:Sandbox ("reopen-" + $Name)
  $project = Join-Path $root "mon projet l'essai"
  $null = New-Item -ItemType Directory -Path $project -Force
  if (-not $Folder) { $Folder = $project }
  $talks = Join-Path $root ".claude-compte2/projects/-p"
  $null = New-Item -ItemType Directory -Path $talks, (Join-Path $root ".claude") -Force
  if (-not $Missing) { [IO.File]::WriteAllText((Join-Path $talks ($script:ReopenId + ".jsonl")), '{"type":"user","cwd":' + (ConvertTo-JsonString $Folder) + "}`n") }
  return [PSCustomObject]@{ Root = $root; Project = $project; Trame = (New-FakeTrame (Join-Path $root "faux trame") 1) }
}

function Start-ReopenCase {
  param($Case, [string[]]$Argv, [hashtable]$Env = @{})
  $vars = @{ USERPROFILE = $Case.Root; HOME = $Case.Root; LOCALAPPDATA = (Join-Path $Case.Root "AppData"); XDG_STATE_HOME = $null; XDG_CACHE_HOME = $null; XDG_CONFIG_HOME = $null; CLAUDE_CONFIG_DIR = $null; CLAUDECODE = $null; CLM_TAB_PID = $null
    TRAME_TAB = "essai-1"; TRAME_PROGRAM = $Case.Trame.Path; CLM_REOPEN_ROOT = $Case.Root; CLM_REOPEN_BIN = $bin; CLM_REOPEN_CODE = "0"; CLM_LANG = "en"; TERM = "xterm-256color"
  }
  foreach ($k in $Env.Keys) { $vars[$k] = $Env[$k] }
  return Start-RaceChild ($script:ReopenChild + (@($Argv | ForEach-Object { '" "' + $_ }) -join "")) @{} $vars
}

function Format-ReopenRun {
  param($Case, $Run)
  $lines = @(($Run.Out -replace "\x1b\[[0-9;?]*[A-Za-z]", "") -split "\r?\n" | Where-Object { $_ -match "^(CLAUDE|MENU|MAJ|RELANCE)" } | ForEach-Object { $_.Replace($Case.Project, "<projet>").Replace((Get-Location).ProviderPath, "<ici>") })
  return ($lines -join " / ") + " # " + $Run.Code + " # " + (Read-FakeTrame $Case.Trame) + $Run.Err
}
