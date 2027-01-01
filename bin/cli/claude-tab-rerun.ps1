. Import-ClmModule claude-platform, claude-process-args
$script:ReopenFlag = "--reopen"
$script:ConversationIdPattern = '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\z'
$script:TabPidName = "CLM_TAB_PID"
$script:TabWaitMs = 1500

function Test-ConversationId {
  param($Id)
  return ($Id -is [string]) -and $Id -cmatch $script:ConversationIdPattern
}

function Test-TabHost {
  return [bool]($env:TRAME_TAB -and $env:TRAME_PROGRAM -and -not $env:CLAUDECODE)
}

function Send-TabRerun {
  param([string]$Line)
  $null = Invoke-Captured $env:TRAME_PROGRAM (ConvertTo-ProcessCommandLine @("tab", "--rerun", $Line)) $script:TabWaitMs
}

function Clear-TabRerun {
  if (Test-TabHost) { Send-TabRerun "" }
}

function Invoke-InTab {
  param([scriptblock]$Action)
  if (-not (Test-TabHost)) { & $Action; return }
  $saved = [Environment]::GetEnvironmentVariable($script:TabPidName)
  [Environment]::SetEnvironmentVariable($script:TabPidName, [string]$PID)
  try { & $Action } finally { [Environment]::SetEnvironmentVariable($script:TabPidName, $saved) }
  if ($global:LASTEXITCODE -ge 0 -and $global:LASTEXITCODE -le 127) { Send-TabRerun "" }
}
