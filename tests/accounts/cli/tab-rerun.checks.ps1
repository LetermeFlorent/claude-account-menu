. Import-ClmModule claude-tab-rerun, claude-tab-hook
. (Join-Path (Split-Path -Parent $bin) "tests/race/reopen/trame-fake.ps1")
$tabRoot = Join-Path $script:Sandbox "onglet l'essai"
$tabId = "286f3cdc-9991-404f-a759-f55b73b0f639"
$tabAcc = [PSCustomObject]@{ Label = "Pro"; Dir = ".claude-compte2" }
$tabNames = @("TRAME_TAB", "TRAME_PROGRAM", "CLAUDECODE", "CLM_TAB_PID")

function Invoke-TabCase {
  param([string]$Name, [int]$Code, [hashtable]$Env = @{}, [int]$Seconds = 0, [int]$Answer = 0)
  $fake = New-FakeTrame (Join-Path $tabRoot $Name) $Answer $Seconds
  $vars = @{ TRAME_TAB = "essai-1"; TRAME_PROGRAM = $fake.Path }
  foreach ($k in $Env.Keys) { $vars[$k] = $Env[$k] }
  foreach ($k in $vars.Keys) { [Environment]::SetEnvironmentVariable($k, $vars[$k]) }
  $script:TabSeen = ""
  $out = ""
  try { $out = @(Invoke-InTab { $script:TabSeen = [string]$env:CLM_TAB_PID; $global:LASTEXITCODE = $Code }) -join "" }
  finally { $after = [string]$env:CLM_TAB_PID; foreach ($k in $tabNames) { [Environment]::SetEnvironmentVariable($k, $null) } }
  return ($script:TabSeen -eq [string]$PID).ToString() + " " + $after + " " + $global:LASTEXITCODE + " " + (Read-FakeTrame $fake) + $out
}

Assert-Equal "True  0 [tab][--rerun][]" (Invoke-TabCase "zero" 0) "onglet : fin normale, commande oubliee"
Assert-Equal "True  127 [tab][--rerun][]" (Invoke-TabCase "127" 127) "onglet : code 127, commande oubliee"
Assert-Equal "True  128 " (Invoke-TabCase "128" 128) "onglet : code 128, commande gardee"
Assert-Equal "True  137 " (Invoke-TabCase "tue" 137) "onglet : Claude tue, commande gardee"
Assert-Equal "True  -1073741510 " (Invoke-TabCase "windows" -1073741510) "onglet : code negatif, commande gardee"
Assert-Equal "True 42 0 [tab][--rerun][]" (Invoke-TabCase "avant" 0 @{ CLM_TAB_PID = "42" }) "onglet : variable remise apres"
Assert-Equal "False  0 " (Invoke-TabCase "claude" 0 @{ CLAUDECODE = "1" }) "onglet : clm lance depuis Claude, rien dit"
Assert-Equal "False  0 " (Invoke-TabCase "sans" 0 @{ TRAME_TAB = $null }) "onglet : hors de Trame, rien dit"
Assert-Equal "True  0 [tab][--rerun][]" (Invoke-TabCase "ancien" 0 @{} 0 1) "onglet : ancien Trame ignore sans un mot"
Assert-Equal "True  0 " (Invoke-TabCase "absent" 0 @{ TRAME_PROGRAM = (Join-Path $tabRoot "absent/rien") }) "onglet : programme absent ignore"
$tabClock = [Diagnostics.Stopwatch]::StartNew()
$null = Invoke-TabCase "lent" 0 @{} 20
Assert-True ($tabClock.ElapsedMilliseconds -lt 8000) ("onglet : Trame bloque n'arrete pas clm (" + $tabClock.ElapsedMilliseconds + " ms)")

Assert-Equal ("clm --reopen .claude-compte2 " + $tabId) (Get-HookReopenLine ('{"session_id":"' + $tabId + '","source":"resume"}') $tabAcc) "hook : ligne gardee"
foreach ($t in @("", "null", "[]", "3", "{", '{"source":"startup"}', '{"session_id":null}', '{"session_id":5}', '{"session_id":["286f3cdc-9991-404f-a759-f55b73b0f639"]}', '{"session_id":"x; rm -rf y"}', ('{"session_id":"' + $tabId + '\n"}'), ('{"session_id":"' + ("a" * 300000) + '"}'))) {
  Assert-Equal "" (Get-HookReopenLine $t $tabAcc) ("hook : entree fausse, rien dit [" + $t.Substring(0, [Math]::Min(50, $t.Length)) + "]")
}

$tabParent = ${function:Get-ParentProcess}
function Get-ParentProcess {
  param([int]$ProcessId)
  return $script:TabTree[$ProcessId]
}
function Test-TabTree {
  param([string[]]$Names)
  $script:TabTree = @{}
  for ($i = 0; $i -lt $Names.Count; $i++) { $script:TabTree[$i + 1] = [PSCustomObject]@{ Id = $i + 2; ProcessName = $Names[$i] } }
  return Test-TabClaude ([string]($Names.Count + 1)) 1
}
try {
  Assert-Equal "True True True" ((@("claude", "pwsh"), @("sh", "claude", "pwsh"), @("bash", "bash", "claude", "powershell") | ForEach-Object { Test-TabTree $_ }) -join " ") "hook : Claude lance par clm"
  Assert-Equal "False False False False" ((@("claude", "claude", "pwsh"), @("sh", "claude", "claude", "pwsh"), @("sh", "claude", "bash", "claude", "pwsh"), @("claude", "pwsh", "sh", "claude", "pwsh") | ForEach-Object { Test-TabTree $_ }) -join " ") "hook : Claude lance par un Claude, rien dit"
  Assert-Equal "False False" ((@("sh", "pwsh"), @("sh", "sh", "sh", "sh", "claude", "pwsh") | ForEach-Object { Test-TabTree $_ }) -join " ") "hook : sans Claude ou trop loin, rien dit"
  Assert-True (-not (Test-TabClaude "77" 1)) "hook : clm absent des parents, rien dit"
  Assert-True (-not (Test-TabClaude "" 1)) "hook : proprietaire vide, rien dit"
} finally { ${function:Get-ParentProcess} = $tabParent }
Remove-Item -LiteralPath $tabRoot -Recurse -Force -ErrorAction SilentlyContinue
