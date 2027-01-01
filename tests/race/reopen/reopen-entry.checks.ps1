. (Join-Path $PSScriptRoot "reopen-sandbox.ps1")
$reForgot = "[tab][--rerun][]"
$reArgs = @("--reopen", ".claude-compte2", $script:ReopenId)
$reOpened = "CLAUDE .claude-compte2 [--resume," + $script:ReopenId + "] <projet> "
$reCases = @(
  @{ Name = "trouvee"; Text = "compte, dossier et conversation retrouves"; Argv = $reArgs; Want = ("MAJ / " + $reOpened + "True # 0 # " + $reForgot) },
  @{ Name = "tuee"; Text = "Claude tue, commande gardee"; Argv = $reArgs; Env = @{ CLM_REOPEN_CODE = "137" }; Want = ("MAJ / " + $reOpened + "True # 137 # ") },
  @{ Name = "options"; Text = "options gardees, sans mise a jour"; Argv = ($reArgs + @("--no-update", "--model", "opus")); Want = ("CLAUDE .claude-compte2 [--resume," + $script:ReopenId + ",--model,opus] <projet> True # 0 # " + $reForgot) },
  @{ Name = "absente"; Text = "conversation absente, nouvelle sur le meme compte"; Argv = $reArgs; Missing = $true; Want = ("MAJ / CLAUDE .claude-compte2 [] <ici> True # 0 # " + $reForgot) },
  @{ Name = "sansdossier"; Text = "dossier disparu, conversation rouverte sur place"; Argv = $reArgs; Folder = "/parti/loin"; Want = ("MAJ / CLAUDE .claude-compte2 [--resume," + $script:ReopenId + "] <ici> True # 0 # " + $reForgot) },
  @{ Name = "parti"; Text = "compte parti, menu"; Argv = @("--reopen", ".claude-compte7", $script:ReopenId); Want = ("MAJ / MENU # 0 # " + $reForgot); Says = "cli.reopen.noAccount" },
  @{ Name = "faux"; Text = "valeur fausse jamais donnee a Claude"; Argv = @("--reopen", ".claude-compte2", "x;y"); Env = @{ CLM_REOPEN_PICK = "1" }; Want = ("MAJ / MENU / CLAUDE .claude [] <ici> True # 0 # " + $reForgot + "|" + $reForgot); Says = "cli.reopen.badValues" },
  @{ Name = "relance"; Text = "nouvelle version, commande passee au clm relance"; Argv = $reArgs; Env = @{ CLM_REOPEN_UPDATE = "1" }; Want = ("RELANCE --reopen,.claude-compte2," + $script:ReopenId + " # 0 # ") },
  @{ Name = "dansclaude"; Text = "depuis un Claude, rien dit a Trame"; Argv = $reArgs; Env = @{ CLAUDECODE = "1" }; Want = ("MAJ / " + $reOpened + "False # 0 # ") }
)
if ($script:OsName -eq "Linux") { $reCases += @{ Name = "ouverte"; Text = "deja ouverte, menu"; Argv = $reArgs; Live = $true; Want = ("MAJ / MENU # 0 # " + $reForgot); Says = "cli.reopen.alreadyOpen" } }
for ($reAt = 0; $reAt -lt $reCases.Count; $reAt += 4) {
  $reKids = @(foreach ($c in @($reCases | Select-Object -Skip $reAt -First 4)) {
      $box = New-ReopenCase $c.Name ([string]$c.Folder) -Missing:([bool]$c.Missing)
      if ($c.Live) {
        $null = New-Item -ItemType Directory -Path (Join-Path $box.Root ".claude-compte2/sessions")
        . Import-ClmModule claude-conversation-claim
        [IO.File]::WriteAllText((Join-Path $box.Root ".claude-compte2/sessions/1.json"), '{"pid":' + $PID + ',"sessionId":"' + $script:ReopenId + '","startedAt":1,"procStart":"' + (Get-ProcessTicks $PID) + '"}')
      }
      $vars = @{}
      if ($null -ne $c.Env) { $vars = $c.Env }
      @{ Case = $c; Box = $box; Kid = (Start-ReopenCase $box $c.Argv $vars) }
    })
  foreach ($k in $reKids) {
    $run = Wait-RaceChild $k.Kid
    Assert-Equal $k.Case.Want (Format-ReopenRun $k.Box $run) ("reopen : " + $k.Case.Text)
    if ($k.Case.Says) { Assert-True ($run.Out.Contains((Get-ClmText $k.Case.Says @() "en"))) ("reopen : " + $k.Case.Text + ", raison dite") }
    Assert-True (-not $run.Out.Contains("is not known")) ("reopen : " + $k.Case.Text + ", ancien Trame muet")
  }
}

foreach ($reTurn in 1..3) {
  $reBox = New-ReopenCase ("double" + $reTurn)
  $reGate = Join-Path $reBox.Root "gate"
  $null = New-Item -ItemType Directory -Path $reGate
  $reTwo = @(foreach ($n in 1, 2) { Start-ReopenCase $reBox $reArgs @{ CLM_REOPEN_GATE = $reGate; CLM_REOPEN_WAIT = "1" } })
  Open-RaceGate $reGate 2
  $reRuns = @(foreach ($k in $reTwo) { Wait-RaceChild $k })
  $reGot = @($reRuns | ForEach-Object { @($_.Out -split "\r?\n" | Where-Object { $_ -match "^(CLAUDE|MENU)" } | ForEach-Object { $_.Split(" ")[0] }) -join "+" } | Sort-Object) -join " "
  Assert-Equal "CLAUDE MENU" $reGot ("reopen : deux onglets au meme instant, une seule conversation ouverte, tour " + $reTurn)
  Assert-Equal "" (Format-RaceFailures $reRuns) ("reopen : deux onglets au meme instant, aucune erreur, tour " + $reTurn)
}
Get-ChildItem -LiteralPath $script:Sandbox -Directory -Filter "reopen-*" | Remove-Item -Recurse -Force
