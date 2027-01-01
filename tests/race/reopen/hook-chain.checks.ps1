if ($script:OsName -eq "Linux") {
  . (Join-Path $PSScriptRoot "reopen-sandbox.ps1")
  $hcNext = "55555555-5555-4555-8555-555555555555"
  $hcSeed = "'" + (Get-Process -Id $PID).Path + "' -NoProfile -File '" + (Join-Path $bin "claude-statusline-seed.ps1") + "'"

  function Set-ChainClaude {
    param($Case, [string]$Dir, [string]$Body)
    $dest = Join-Path $Case.Root $Dir
    $null = New-Item -ItemType Directory -Path $dest -Force
    $path = Join-Path $dest "claude"
    [IO.File]::WriteAllText($path, "#!/bin/sh`n" + $Body + "`n")
    & chmod 700 $path
    return $path
  }

  function Get-ChainHook {
    param([string]$Id, [string]$Source, [int]$Late = 0)
    return "{ sleep " + $Late + "; printf '%s' '{`"session_id`":`"" + $Id + "`",`"source`":`"" + $Source + "`"}'; } | sh -c `"" + $hcSeed + "; true`""
  }

  $hcLine = "[tab][--rerun][clm --reopen .claude-compte2 "
  $hcA = New-ReopenCase "chaine"
  $null = Set-ChainClaude $hcA ".local/bin" ((Get-ChainHook $script:ReopenId "resume") + "`n" + (Get-ChainHook $hcNext "clear") + "`nexit 143")
  $hcB = New-ReopenCase "imbrique"
  $hcInner = Set-ChainClaude $hcB "autre" (Get-ChainHook $hcNext "startup")
  $null = Set-ChainClaude $hcB ".local/bin" ("'" + $hcInner + "'`nexit 0")
  $hcC = New-ReopenCase "muet"
  $null = Set-ChainClaude $hcC ".local/bin" ((Get-ChainHook $hcNext "startup" 20) + "`nexit 143")
  $hcKids = @(foreach ($c in $hcA, $hcB, $hcC) { Start-ReopenCase $c @("--reopen", ".claude-compte2", $script:ReopenId) @{ CLM_REOPEN_REAL = "1" } })
  $hcRuns = @(foreach ($k in $hcKids) { Wait-RaceChild $k })
  Assert-Equal ($hcLine + $script:ReopenId + "]|" + $hcLine + $hcNext + "]") (Read-FakeTrame $hcA.Trame) "hook reel : la conversation ouverte puis celle d'apres /clear sont dites"
  Assert-Equal "143" $hcRuns[0].Code "hook reel : code de Claude rendu"
  Assert-Equal "" $hcRuns[0].Out.Replace("MAJ", "").Trim() "hook reel : rien d'ecrit pour Claude"
  Assert-Equal "[tab][--rerun][]" (Read-FakeTrame $hcB.Trame) "hook reel : un Claude lance par Claude ne change pas l'onglet"
  Assert-Equal "" (Read-FakeTrame $hcC.Trame) "hook reel : entree trop lente, depart jamais retenu"
  Get-ChildItem -LiteralPath $script:Sandbox -Directory -Filter "reopen-*" | Remove-Item -Recurse -Force
}
