param([string]$Bin, [string]$Gate, [string]$Name, [string]$Ids)
. (Join-Path (Split-Path -Parent $PSScriptRoot) "race-helpers.ps1")
. (Join-Path $Bin "claude-import.ps1")
. Import-ClmModule claude-conversation-claim
$claimHeld = @()
Wait-RaceGate $Gate $Name
foreach ($id in $Ids.Split(",")) {
  $c = Enter-ConversationLock $id
  if ($null -ne $c) { $claimHeld += $c; [Console]::Out.WriteLine("pris " + $id) }
}
if ($Name -eq "mort") {
  $claimLine = "[IO.File]::WriteAllText('" + (Join-Path $Gate "fini-mort").Replace("'", "''") + "', [string]`$PID); Start-Sleep -Seconds 60"
  & (Get-Process -Id $PID).Path -NoProfile -Command $claimLine
}
[IO.File]::WriteAllText((Join-Path $Gate ("fini-" + $Name)), "x")
$claimEnd = [DateTime]::UtcNow.AddSeconds(60)
while (-not [IO.File]::Exists((Join-Path $Gate "lacher")) -and [DateTime]::UtcNow -lt $claimEnd) { Start-Sleep -Milliseconds 50 }
foreach ($c in $claimHeld) { $c.Dispose() }
exit 0
