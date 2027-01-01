$ErrorActionPreference = "Stop"
$src = Join-Path $PSScriptRoot "bin"
$dst = Join-Path $env:USERPROFILE ".local\bin"
. (Join-Path $src "claude-import.ps1")
. Import-ClmModule claude-self-copy, claude-text
Install-ClmFiles $src $dst (Get-SourceVersion $PSScriptRoot) @("clm")
Write-Host (Get-ClmText "install.copied" @($dst))

$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if (($userPath -split ";") -notcontains $dst) {
  [Environment]::SetEnvironmentVariable("Path", ($userPath.TrimEnd(";") + ";" + $dst), "User")
  Write-Host (Get-ClmText "install.pathAdded")
}

if (-not (Test-Path -LiteralPath (Join-Path $env:SystemRoot "System32\tar.exe"))) {
  Write-Host (Get-ClmText "install.noTar") -ForegroundColor Yellow
}
$claude = Join-Path $dst "claude.exe"
if (-not (Test-Path -LiteralPath $claude) -and -not (Get-Command claude -ErrorAction SilentlyContinue)) {
  Write-Host (Get-ClmText "install.noClaude") -ForegroundColor Yellow
}
& (Join-Path $PSScriptRoot "install-hook.ps1")
Write-Host (Get-ClmText "install.done")
