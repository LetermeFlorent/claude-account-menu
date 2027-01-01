. Import-ClmModule claude-tab-rerun, claude-json
$script:TabShellPattern = '^(sh|ash|bash|dash|zsh|fish|busybox|cmd|pwsh|powershell)$'
$script:TabHookSteps = 5
$script:HookInputWaitMs = 1000

function Get-ParentProcess {
  param([int]$ProcessId)
  if ($PSVersionTable.PSVersion.Major -ge 6) { return (Get-Process -Id $ProcessId -ErrorAction Stop).Parent }
  $row = Get-CimInstance Win32_Process -Filter ("ProcessId=" + $ProcessId) -ErrorAction Stop
  return Get-Process -Id $row.ParentProcessId -ErrorAction Stop
}

function Test-TabClaude {
  param([string]$Owner, [int]$ProcessId = $PID)
  $programs = 0
  for ($i = 0; $i -lt $script:TabHookSteps; $i++) {
    $up = Get-ParentProcess $ProcessId
    if ($null -eq $up) { return $false }
    if ([string]$up.Id -eq $Owner) { return $programs -eq 1 }
    if ($up.ProcessName -notmatch $script:TabShellPattern) { $programs++ }
    $ProcessId = $up.Id
  }
  return $false
}

function Read-HookInput {
  if (-not [Console]::IsInputRedirected) { return "" }
  $read = (New-Object IO.StreamReader([Console]::OpenStandardInput(), [Text.Encoding]::UTF8)).ReadToEndAsync()
  if (-not $read.Wait($script:HookInputWaitMs)) { return "" }
  return $read.Result
}

function Get-HookReopenLine {
  param([string]$Raw, $Acc)
  try { $id = (ConvertFrom-JsonText $Raw)["session_id"] } catch { return "" }
  if (-not (Test-ConversationId $id)) { return "" }
  return "clm " + $script:ReopenFlag + " " + $Acc.Dir + " " + $id
}

function Send-HookRerun {
  param($Acc)
  if (-not $env:TRAME_TAB -or -not $env:TRAME_PROGRAM) { return }
  if (-not (Test-TabClaude ([Environment]::GetEnvironmentVariable($script:TabPidName)))) { return }
  $line = Get-HookReopenLine (Read-HookInput) $Acc
  if ($line) { Send-TabRerun $line }
}
