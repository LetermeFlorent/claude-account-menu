. Import-ClmModule claude-accounts, claude-json, claude-state, claude-file-io
$script:ClaudeProcessPattern = '^(claude|node)$'
$script:ClaudeStartSlackMs = 5000
$script:ClaimWaitMs = 5000
$script:ClaimExt = ".claim"

function Get-ProcessTicks {
  param([int]$ProcessId)
  try { $stat = [IO.File]::ReadAllText("/proc/" + $ProcessId + "/stat") } catch { return "" }
  return $stat.Substring($stat.LastIndexOf(")") + 2).Split(" ")[19]
}

function Test-ClaudeLive {
  param($Session)
  try {
    $p = Get-Process -Id ([int]$Session["pid"]) -ErrorAction Stop
    $last = [long]$Session["startedAt"] + $script:ClaudeStartSlackMs
  } catch { return $false }
  $ticks = [string]$Session["procStart"]
  if ($script:OsName -eq "Linux" -and $ticks) { return (Get-ProcessTicks $p.Id) -eq $ticks }
  if ($p.ProcessName -notmatch $script:ClaudeProcessPattern) { return $false }
  try { return ([DateTimeOffset]$p.StartTime).ToUnixTimeMilliseconds() -le $last } catch { return $true }
}

function Test-ConversationLive {
  param($Acc, [string]$Id)
  $dir = Join-Path (Get-AccountPath $Acc) "sessions"
  foreach ($f in Get-ChildItem -LiteralPath $dir -Filter "*.json" -File -ErrorAction SilentlyContinue) {
    try { $s = Read-JsonFile $f.FullName } catch { continue }
    if ($s -is [Collections.IDictionary] -and $s["sessionId"] -ceq $Id -and (Test-ClaudeLive $s)) { return $true }
  }
  return $false
}

function Enter-ConversationLock {
  param([string]$Id)
  $dir = Get-StatePath "reopen"
  $null = [IO.Directory]::CreateDirectory($dir)
  $gate = Enter-FileLock (Join-Path $dir "claims.lock") $script:ClaimWaitMs
  if ($null -eq $gate) { return $null }
  try {
    foreach ($f in [IO.Directory]::GetFiles($dir, "*" + $script:ClaimExt)) {
      $old = Enter-FileLock $f 0
      if ($null -ne $old) { $old.Dispose(); [IO.File]::Delete($f) }
    }
    return Enter-FileLock (Join-Path $dir ($Id + $script:ClaimExt)) 0
  } finally { $gate.Dispose() }
}

function Open-ConversationClaim {
  param($Acc, [string]$Id)
  $claim = Enter-ConversationLock $Id
  if ($null -eq $claim -or -not (Test-ConversationLive $Acc $Id)) { return $claim }
  $claim.Dispose()
  return $null
}
