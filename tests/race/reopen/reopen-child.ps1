$reopenArgs = @($args)
$reopenRoot = $env:CLM_REOPEN_ROOT

function Test-ReopenNetwork { return $true }
function Update-ReopenClm { return $env:CLM_REOPEN_UPDATE -eq "1" }
function Restart-ReopenClm { param([string]$Script, [string[]]$Argv) [Console]::Out.WriteLine("RELANCE " + ($Argv -join ",")); exit 0 }
function Update-ReopenClaude { [Console]::Out.WriteLine("MAJ") }
function Get-ReopenUsages { return @() }
function Read-ReopenNumber {
  [Console]::Out.WriteLine("MENU")
  [IO.File]::WriteAllText((Join-Path $reopenRoot ("menu-" + $PID)), "x")
  if ($env:CLM_REOPEN_PICK -eq "1") { return @(Get-Accounts)[0] }
  return $null
}
function Start-ReopenClaude {
  param($Acc, [object[]]$ArgList)
  [Console]::Out.WriteLine("CLAUDE " + $Acc.Dir + " [" + (@($ArgList) -join ",") + "] " + (Get-Location).ProviderPath + " " + ($env:CLM_TAB_PID -eq [string]$PID))
  $end = [DateTime]::UtcNow.AddSeconds(40)
  while ($env:CLM_REOPEN_WAIT -eq "1" -and @(Get-ChildItem -LiteralPath $reopenRoot -Filter "menu-*").Count -eq 0 -and [DateTime]::UtcNow -lt $end) { Start-Sleep -Milliseconds 50 }
  $global:LASTEXITCODE = [int]$env:CLM_REOPEN_CODE
}

$reopenFakes = @{ "Test-Network" = "Test-ReopenNetwork"; "Update-Clm" = "Update-ReopenClm"; "Restart-Clm" = "Restart-ReopenClm"; "Update-ClaudeForAccounts" = "Update-ReopenClaude"; "Get-AllUsages" = "Get-ReopenUsages"; "Read-AccountNumber" = "Read-ReopenNumber" }
if ($env:CLM_REOPEN_REAL -ne "1") { $reopenFakes["Invoke-AsAccount"] = "Start-ReopenClaude" }
foreach ($reopenName in $reopenFakes.Keys) { Set-Alias -Name $reopenName -Value $reopenFakes[$reopenName] -Scope Global -Force }
if ($env:CLM_REOPEN_GATE) {
  . (Join-Path (Split-Path -Parent $PSScriptRoot) "race-helpers.ps1")
  Wait-RaceGate $env:CLM_REOPEN_GATE ([string]$PID)
}
. (Join-Path $env:CLM_REOPEN_BIN "claude-menu.ps1") @reopenArgs
exit $LASTEXITCODE
