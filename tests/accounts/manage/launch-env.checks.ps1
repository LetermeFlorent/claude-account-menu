. Import-ClmModule claude-accounts, claude-launch-env

$envFile = Get-StatePath "env"
$envAcc = [PSCustomObject]@{ Label = "b"; Dir = ".claude-envtest" }
$envMain = [PSCustomObject]@{ Label = "a"; Dir = ".claude" }
$envExe = $script:ClaudeExe
$envMemory = (Get-Item "function:Clear-ClmMemory").ScriptBlock
$envNamesSeen = @("CLM_T_ONE", "CLM_T_TWO", "CLM_T_OLD", "CLM_T_EMPTY", "CLAUDE_CONFIG_DIR", "DISABLE_LOGIN_COMMAND")

function Set-EnvFile {
  param($Text)
  $null = New-Item -ItemType Directory -Path (Split-Path -Parent $envFile) -Force
  [IO.File]::WriteAllText($envFile, $Text, (New-Object Text.UTF8Encoding($false)))
}

function Get-EnvState {
  return (@($envNamesSeen | ForEach-Object { $_ + "=" + [Environment]::GetEnvironmentVariable($_) }) -join ";")
}

function Get-EnvPairs {
  param([string]$Text)
  return (@(ConvertFrom-LaunchEnv $Text | ForEach-Object { $_.Name + "=" + $_.Value }) -join ";")
}

try {
  Set-Item -Path "function:Clear-ClmMemory" -Value { return $true }
  $script:ClaudeExe = { $script:EnvSeen = Get-EnvState; $script:EnvArgs = $args -join " " }
  $env:CLM_T_OLD = "mine"
  $stateBefore = Get-EnvState

  Invoke-AsAccount $envAcc @("a b", "c")
  $plain = $script:EnvSeen
  Assert-Equal "a b c" $script:EnvArgs "sans fichier env, les arguments passent"
  Assert-Equal $stateBefore (Get-EnvState) "sans fichier env, rien ne change apres"

  Set-EnvFile "# note`r`nexport CLM_T_ONE=1`nCLM_T_TWO=`"x = y`"  `nCLM_T_OLD='new'`nCLM_T_OLD=last`nCLAUDE_CONFIG_DIR=/wrong`nexport DISABLE_LOGIN_COMMAND=1`nbad line`n=3`n9X=1`n"
  Invoke-AsAccount $envAcc @("a b", "c")
  Assert-Equal ("CLM_T_ONE=1;CLM_T_TWO=x = y;CLM_T_OLD=last;CLM_T_EMPTY=;CLAUDE_CONFIG_DIR=" + (Get-AccountPath $envAcc) + ";DISABLE_LOGIN_COMMAND=") $script:EnvSeen "les lignes du fichier env arrivent a Claude, le compte reste celui de clm"
  Assert-Equal "a b c" $script:EnvArgs "avec un fichier env, les arguments passent"
  Assert-Equal $stateBefore (Get-EnvState) "apres Claude, chaque variable reprend sa valeur"
  Invoke-AsAccount $envMain @()
  Assert-True ($script:EnvSeen.Contains("CLAUDE_CONFIG_DIR=;")) "le compte de base n a toujours pas de dossier"

  $script:ClaudeExe = { throw "claude stops" }
  Assert-Throws { Invoke-AsAccount $envAcc @() } "claude stops" "une erreur de Claude remonte"
  Assert-Equal $stateBefore (Get-EnvState) "apres une erreur, chaque variable reprend sa valeur"

  $script:ClaudeExe = { $script:EnvSeen = Get-EnvState }
  foreach ($odd in @("", "`n`n", ("z" * 300000), ([string][char]0 + "`n" + [char]0xFEFF))) {
    Set-EnvFile $odd
    Invoke-AsAccount $envAcc @()
    Assert-Equal $plain $script:EnvSeen "un fichier env vide ou abime ne change rien"
  }
  Remove-Item -LiteralPath $envFile -Force
  $null = New-Item -ItemType Directory -Path $envFile
  Invoke-AsAccount $envAcc @()
  Assert-Equal $plain $script:EnvSeen "un dossier a la place du fichier env ne change rien"
} finally {
  Set-Item -Path "function:Clear-ClmMemory" -Value $envMemory
  $script:ClaudeExe = $envExe
  Remove-Item -LiteralPath Env:CLM_T_OLD -ErrorAction SilentlyContinue
  Remove-Item -LiteralPath $envFile -Recurse -Force -ErrorAction SilentlyContinue
}

$seed = [Environment]::TickCount -band 0x7fffffff
$dice = New-Object Random $seed
$signs = "abcXYZ019 _-=./:;,#`$%&()[]{}<>|\`"'~*?!@+" + [char]0xE9
$faults = @(foreach ($i in 1..300) {
  $name = "CLM_R" + $dice.Next(1000)
  $value = (-join (@(1..($dice.Next(1, 30))) | ForEach-Object { $signs[$dice.Next($signs.Length)] })).Trim()
  $lead = @("", "export ", "  ", "`texport  ")[$dice.Next(4)]
  $quote = @('"', "'")[$dice.Next(2)]
  $got = Get-EnvPairs ("#x`n" + $lead + $name + "=" + $quote + $value + $quote + @("", " ", "`r")[$dice.Next(3)] + "`nend")
  if ($got -cne ($name + "=" + $value)) { "[" + $value + "] -> [" + $got + "]" }
})
Assert-Equal "" ($faults -join " | ") ("300 valeurs au hasard arrivent entieres (graine " + $seed + ")")
