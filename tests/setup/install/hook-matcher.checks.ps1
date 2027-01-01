$hmSeed = ConvertTo-JsonString (Get-SeedHookCommand $script:OsName)
$hmOther = '{"type": "command", "command": "echo autre"}'
$hmOurs = '{"type": "command", "command": ' + $hmSeed + ', "timeout": 15}'
$hmFix = { param($Text) Set-SeedCommand $Text (Get-SeedHookCommand $script:OsName) }
$hmOld = '{"hooks": {"SessionStart": [{"matcher": "startup", "hooks": [' + $hmOurs + ']}], "Stop": [{"matcher": "startup", "hooks": [' + $hmOther + ']}]}}'
$hmNew = '{"hooks": {"SessionStart": [{"matcher": "*", "hooks": [' + $hmOurs + ']}], "Stop": [{"matcher": "startup", "hooks": [' + $hmOther + ']}]}}'
Assert-Equal $hmNew (& $hmFix $hmOld) "hook : ancien declencheur elargi, le reste intact"
Assert-Equal $hmNew (& $hmFix $hmNew) "hook : declencheur deja large, rien ne change"
Assert-Equal ('{"hooks": [' + $hmOurs + '], "matcher": "*"}') (& $hmFix ('{"hooks": [' + $hmOurs + '], "matcher": "startup"}')) "hook : declencheur ecrit apres les commandes"
foreach ($t in @(('{"matcher": "startup", "hooks": [' + $hmOurs + ', ' + $hmOther + ']}'), ('{"matcher": "startup", "hooks": [' + $hmOther + ', ' + $hmOurs + ']}'), ('[{"matcher": "startup", "hooks": [' + $hmOther + ']}, {"hooks": [' + $hmOurs + ']}]'), ('{"matcher": "resume", "hooks": [' + $hmOurs + ']}'))) {
  Assert-Equal $t (& $hmFix $t) ("hook : groupe laisse tel quel [" + $t.Substring(0, 45) + "]")
}

$hmHome = Join-Path $script:Sandbox "matcher-home"
$hmOldPath = New-SandboxFile "matcher-home/.claude/settings.json" ((ConvertFrom-Json $hmOld | ConvertTo-Json -Depth 30))
$hmNonePath = New-SandboxFile "matcher-home/.claude-compte2/settings.json" "{}"
$hmProfile = $env:USERPROFILE
$env:USERPROFILE = $hmHome
$env:HOME = $hmHome
try {
  foreach ($i in 1, 2) { & (Join-Path (Split-Path -Parent $bin) "install-hook.ps1") 6>$null }
} finally { $env:USERPROFILE = $hmProfile; $env:HOME = $hmProfile }
$hmRead = [IO.File]::ReadAllText($hmOldPath) | ConvertFrom-Json
Assert-Equal "* 1 15 startup" ($hmRead.hooks.SessionStart[0].matcher + " " + @($hmRead.hooks.SessionStart).Count + " " + $hmRead.hooks.SessionStart[0].hooks[0].timeout + " " + $hmRead.hooks.Stop[0].matcher) "hook : installation deja faite elargie a la mise a jour"
$hmRead = [IO.File]::ReadAllText($hmNonePath) | ConvertFrom-Json
Assert-Equal "* 1" ($hmRead.hooks.SessionStart[0].matcher + " " + @($hmRead.hooks.SessionStart).Count) "hook : nouveau reglage pour chaque depart, une seule fois"
Remove-Item -LiteralPath $hmHome -Recurse -Force
