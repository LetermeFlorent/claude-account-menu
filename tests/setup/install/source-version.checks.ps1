. Import-ClmModule claude-self-copy, claude-self-version
if (Get-Command git -ErrorAction SilentlyContinue) {
  $sourceRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
  $sourceRepo = Join-Path $script:Sandbox "source repo"
  $sourceShell = Get-Command sh -ErrorAction SilentlyContinue
  $sourceLines = [IO.File]::ReadAllText((Join-Path $sourceRoot "install.sh")).Replace("`r`n", "`n").Split("`n")
  $sourceBody = foreach ($name in "released_number", "write_version") {
    $at = [Array]::IndexOf($sourceLines, $name + "() {")
    while ($sourceLines[$at] -ne "}") { $sourceLines[$at++] }
    "}"
  }
  $null = New-SandboxFile "source repo/clm.version" "0000000 1 999`n"

  function Invoke-SourceGit {
    & git -C $sourceRepo -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false -c tag.gpgsign=false @args
    if ($LASTEXITCODE -ne 0) { throw ("git " + ($args -join " ")) }
  }

  function Get-ShellVersion {
    $dst = Join-Path $script:Sandbox "source-dst"
    $null = [IO.Directory]::CreateDirectory($dst)
    $head = "set -e`nsrc='" + $sourceRepo.Replace("\", "/") + "'`ndst='" + $dst.Replace("\", "/") + "'`nstamp=`"`$dst/clm.version`"`npending=`n"
    $null = New-SandboxFile "source-version.sh" ($head + ($sourceBody -join "`n") + "`nwrite_version`n")
    & $sourceShell.Source ((Join-Path $script:Sandbox "source-version.sh").Replace("\", "/"))
    if ($LASTEXITCODE -ne 0) { throw "write_version" }
    return [IO.File]::ReadAllText((Join-Path $dst "clm.version")).Trim()
  }

  function Assert-SourceVersion {
    param([string]$Number, [string]$Name)
    $sha = "" + (& git -C $sourceRepo log -1 --format="%H %ct")
    $expected = ($sha + " " + $Number).Trim()
    Assert-Equal $expected (Get-SourceVersion $sourceRepo) ("install.ps1 : " + $Name)
    if ($sourceShell) { Assert-Equal $expected (Get-ShellVersion) ("install.sh : " + $Name) }
  }

  Assert-Equal "0000000 1 999" (Get-SourceVersion $sourceRepo).Trim() "version : paquet publie, numero du paquet"
  Assert-Equal "" (Get-SourceVersion (Join-Path $script:Sandbox "nowhere")) "version : ni git ni numero, rien"
  if ($sourceShell) { Assert-Equal "0000000 1 999" (Get-ShellVersion) "install.sh : paquet publie, numero du paquet" }
  Invoke-SourceGit init -q
  Invoke-SourceGit commit -q --allow-empty -m one
  Assert-SourceVersion "" "aucune version publiee, pas de numero"
  Assert-True (-not (Test-ClmVersionKnown (ConvertFrom-ClmVersion (Get-SourceVersion $sourceRepo)))) "version : sans numero, clm le dit au lieu de se croire a jour"
  Invoke-SourceGit tag v9
  Invoke-SourceGit commit -q --allow-empty -m two
  Invoke-SourceGit tag v10
  Invoke-SourceGit tag v11-test
  Invoke-SourceGit tag v12.5
  Invoke-SourceGit commit -q --allow-empty -m three
  Invoke-SourceGit commit -q --allow-empty -m four
  Assert-SourceVersion "10" "derniere version publiee, pas le nombre de modifications"
  $sourceInstalled = ConvertFrom-ClmVersion (Get-SourceVersion $sourceRepo)
  Assert-Equal "True|False" ((Test-ClmOutdated $sourceInstalled ([PSCustomObject]@{ Number = 11 })), (Test-ClmOutdated $sourceInstalled ([PSCustomObject]@{ Number = 10 })) -join "|") "version : installe depuis le code, la suivante s'installe encore"
  Invoke-SourceGit checkout -q -b later
  Invoke-SourceGit commit -q --allow-empty -m five
  Invoke-SourceGit tag v20
  Invoke-SourceGit checkout -q v10
  Assert-SourceVersion "10" "version d'une autre branche ignoree"
  Invoke-SourceGit commit -q --allow-empty -m six
  Invoke-SourceGit tag v100
  Assert-SourceVersion "100" "numeros compares comme des nombres"
}
