. Import-ClmModule claude-conversation-claim
$liveAcc = [PSCustomObject]@{ Label = "essai"; Dir = ".claude-live" }
$liveId = "33333333-3333-4333-8333-333333333333"
$liveSelf = Get-Process -Id $PID
$liveStart = ([DateTimeOffset]$liveSelf.StartTime).ToUnixTimeMilliseconds()
$liveTicks = Get-ProcessTicks $PID
$liveOs = $script:OsName
$livePattern = $script:ClaudeProcessPattern

function Test-LiveText {
  param([string]$Text, [string]$Id = $liveId)
  $null = New-SandboxFile ".claude-live/sessions/1.json" $Text
  return Test-ConversationLive $liveAcc $Id
}

function Format-LiveSession {
  param($ProcessId = $PID, [string]$Ticks = "", [long]$At = $liveStart)
  return '{"pid":' + $ProcessId + ',"sessionId":"' + $liveId + '","startedAt":' + $At + ',"procStart":"' + $Ticks + '"}'
}

try {
  Assert-True (-not (Test-ConversationLive $liveAcc $liveId)) "deja ouverte : compte sans dossier sessions"
  foreach ($t in @("", "null", "[]", "3", '{"sessionId":', ('{"sessionId":"' + $liveId + '"}'), (Format-LiveSession '"abc"'), (Format-LiveSession 99999999999), (Format-LiveSession -5))) { Assert-True (-not (Test-LiveText $t)) ("deja ouverte : fichier faux ignore [" + $t + "]") }
  if ($liveOs -eq "Linux") {
    Assert-True (Test-LiveText (Format-LiveSession $PID $liveTicks)) "deja ouverte : processus vivant reconnu"
    Assert-True (-not (Test-LiveText (Format-LiveSession $PID $liveTicks) "44444444-4444-4444-8444-444444444444")) "deja ouverte : autre conversation"
    Assert-True (-not (Test-LiveText (Format-LiveSession $PID ("1" + $liveTicks)))) "deja ouverte : numero de processus repris par un autre"
  }
  $script:OsName = "MacOS"
  Assert-True (-not (Test-LiveText (Format-LiveSession))) "deja ouverte : processus qui n'est pas Claude"
  $script:ClaudeProcessPattern = "^" + [regex]::Escape($liveSelf.ProcessName) + "$"
  Assert-True (Test-LiveText (Format-LiveSession)) "deja ouverte : reconnue par le nom et l'heure"
  Assert-True (-not (Test-LiveText (Format-LiveSession $PID "" ($liveStart - 60000)))) "deja ouverte : processus parti apres la conversation"
  Assert-True ((Test-LiveText (Format-LiveSession $PID "" ($liveStart + 9000)))) "deja ouverte : Claude lent a demarrer"
} finally {
  $script:OsName = $liveOs
  $script:ClaudeProcessPattern = $livePattern
  Remove-Item -LiteralPath (Join-Path $script:Sandbox ".claude-live") -Recurse -Force -ErrorAction SilentlyContinue
}
