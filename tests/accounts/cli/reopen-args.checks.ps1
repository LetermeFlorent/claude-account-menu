. Import-ClmModule claude-cli-reopen
$reopenSaved = $null
if (Test-Path -LiteralPath $script:RegistryPath) { $reopenSaved = [IO.File]::ReadAllBytes($script:RegistryPath) }
$reopenId = "286f3cdc-9991-404f-a759-f55b73b0f639"

function Format-Reopen {
  param([object[]]$Argv)
  $r = Get-ReopenRequest $Argv
  if ($null -eq $r) { return "rien" }
  return "" + $r.Acc.Dir + "|" + $r.Id + "|" + ($r.Rest -join ",") + "|" + $r.Error
}

try {
  Save-Registry @([PSCustomObject]@{ Label = "compte1"; Dir = ".claude" }, [PSCustomObject]@{ Label = "Pro"; Dir = ".claude-compte2" })
  Assert-Equal "rien" (Format-Reopen @()) "reopen : sans option, menu"
  Assert-Equal "rien" (Format-Reopen @("--resume", $reopenId)) "reopen : option de Claude Code laissee"
  Assert-Equal "rien" (Format-Reopen @("-2", "--reopen", ".claude", $reopenId)) "reopen : apres -N tout va a Claude Code"
  Assert-Equal (".claude-compte2|" + $reopenId + "||") (Format-Reopen @("--reopen", ".claude-compte2", $reopenId)) "reopen : compte et conversation lus"
  Assert-Equal (".claude|" + $reopenId + "|--no-update,--model,opus|") (Format-Reopen @("--no-update", "--reopen", ".claude", $reopenId, "--model", "opus")) "reopen : autres options gardees"
  Assert-Equal ("|" + $reopenId + "||cli.reopen.noAccount") (Format-Reopen @("--reopen", ".claude-compte9", $reopenId)) "reopen : compte parti"
  Assert-Equal ("|" + $reopenId + "||cli.reopen.noAccount") (Format-Reopen @("--reopen", ".claude-COMPTE2", $reopenId)) "reopen : nom de dossier exact"
  Assert-Equal "|||cli.reopen.badValues" (Format-Reopen @("--reopen")) "reopen : sans valeur"
  Assert-Equal "||--updated|cli.reopen.badValues" (Format-Reopen @("--reopen", ".claude", "--updated")) "reopen : sans conversation, option suivante gardee"

  $reopenBad = @("", " ", $reopenId.ToUpperInvariant(), ($reopenId + "`n"), (" " + $reopenId), ($reopenId + " "), $reopenId.Substring(1), ($reopenId + "0"), $reopenId.Replace("-", ""), ($reopenId + "; rm x"), ('"' + $reopenId + '"'), "../../x", ("a" * 200000))
  foreach ($v in $reopenBad) { Assert-Equal "|||cli.reopen.badValues" (Format-Reopen @("--reopen", ".claude", $v)) ("reopen : identifiant refuse [" + $v.Substring(0, [Math]::Min(45, $v.Length)) + "]") }
  foreach ($v in @("", ".", "..", ".claude/", ".claude/../.ssh", ".claude compte2", ".claude'x", '.claude"x', ".claude`n", "claude", "/root/.claude", "C:\x", ('.claude-' + [char]233), '$HOME', (".claude-" + ("a" * 200000) + "/"))) {
    Assert-Equal "|||cli.reopen.badValues" (Format-Reopen @("--reopen", $v, $reopenId)) ("reopen : dossier refuse [" + $v.Substring(0, [Math]::Min(45, $v.Length)) + "]")
  }

  $reopenSeed = [Environment]::TickCount
  $reopenDice = New-Object Random $reopenSeed
  $reopenChars = "0123456789abcdefABCDEF-. /\'`"`$;`n`t" + [char]233 + "claude"
  $reopenMisses = New-Object 'System.Collections.Generic.List[string]'
  for ($i = 0; $i -lt 600; $i++) {
    $id = [guid]::NewGuid().ToString()
    $dir = @(".claude", ".claude-compte2")[$reopenDice.Next(2)]
    $want = $dir + "|" + $id + "||"
    $spoil = $reopenDice.Next(3)
    if ($spoil -gt 0) {
      $text = @($id, $dir)[$spoil - 1]
      $at = $reopenDice.Next($text.Length)
      $text = $text.Remove($at, $reopenDice.Next(2)).Insert($at, [string]$reopenChars[$reopenDice.Next($reopenChars.Length)])
      if ($spoil -eq 1) { $id = $text } else { $dir = $text }
      $good = [regex]::IsMatch($id, '\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z')
      $named = [regex]::IsMatch($dir, '\A\.claude(-[A-Za-z0-9_-]+)?\z')
      $want = "|||cli.reopen.badValues"
      if ($good -and $named) { $want = "|" + $id + "||cli.reopen.noAccount" }
      if ($good -and ($dir -ceq ".claude" -or $dir -ceq ".claude-compte2")) { $want = $dir + "|" + $id + "||" }
      if ($dir.StartsWith("--") -or $id.StartsWith("--")) { continue }
    }
    $got = Format-Reopen @("--reopen", $dir, $id)
    if ($got -cne $want) { $reopenMisses.Add("[" + $dir + "][" + $id + "] " + $got) }
  }
  Write-Host ("reopen : graine " + $reopenSeed)
  Assert-Equal "" ($reopenMisses -join " ; ") ("reopen : 600 valeurs au hasard, graine " + $reopenSeed)
} finally {
  if ($null -ne $reopenSaved) { [IO.File]::WriteAllBytes($script:RegistryPath, $reopenSaved) } else { Remove-Item -LiteralPath $script:RegistryPath -Force -ErrorAction SilentlyContinue }
}
