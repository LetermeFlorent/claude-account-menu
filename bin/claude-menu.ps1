$script:ClmOnce = New-Object 'System.Collections.Generic.HashSet[string]'
if (-not (Test-Path Function:\Import-ClmModule)) { . (Join-Path $PSScriptRoot "claude-import.ps1") }
. Import-ClmModule claude-self-guard
$script:ClmEntryStamp = Wait-ClmInstall
try {
  . Import-ClmModule claude-state-migrate
  if (-not (Test-ClmReloadNeeded $script:ClmEntryStamp)) { $null = Invoke-StateMigration }
  . Import-ClmModule claude-boot-bar, claude-text, claude-cli-args
  $script:BootBar = Start-BootBar $args $PSScriptRoot $script:ClmOnce
  if (Test-CliQuick $args) { . Import-ClmModule claude-cli, claude-accounts, claude-self-update, claude-ui-chrome }
  else {
    . Import-ClmModule claude-usage, claude-menu-view, claude-menu-save, claude-menu-select,
      claude-menu-remove, claude-menu-rename, claude-menu-prefs-data, claude-menu-prefs-pc, claude-statusline-seed, claude-update, claude-self-update,
      claude-menu-loop, claude-menu-startup, claude-drive-cli, claude-account-guard, claude-cli, claude-lazy-load,
      claude-cli-reopen, claude-conversation, claude-conversation-claim
  }
} catch { if (-not (Test-ClmReloadNeeded $script:ClmEntryStamp)) { throw } }
if (Test-ClmReloadNeeded $script:ClmEntryStamp) {
  if (Test-Path Function:\Stop-BootBar) { Stop-BootBar }
  Invoke-ClmReload $PSCommandPath $args
}
Set-BootBarReady
. Import-ClmModule claude-console-utf8, claude-console-clear
$script:ConsoleEncodingBefore = Use-ConsoleUtf8
try {

function Start-Account {
  param($Acc, $Extra)
  try { Update-StatusState $Acc } catch { Write-Verbose $_.Exception.Message }
  Sync-Accounts
  Sync-DriveBeforeLaunch $Acc
  Repair-AccountConfig $Acc
  $session = Open-DriveSession $Acc
  try { Invoke-InTab { Invoke-AsAccount $Acc $Extra } }
  finally { Stop-DriveSession $Acc $session }
  if (Test-DuplicateAccountEmail $Acc) {
    Clear-AccountLogin $Acc
    Write-Host ("  " + (Get-ClmText "accounts.login.duplicate" @($Acc.Label))) -ForegroundColor Yellow
  }
}

function Start-Conversation {
  param($Request, $Extra)
  $talk = Get-Conversation $Request.Acc $Request.Id
  if ($null -eq $talk) { Start-Account $Request.Acc $Extra; return }
  if ($talk.Folder) { Set-Location -LiteralPath $talk.Folder }
  Start-Account $Request.Acc (@("--resume", $Request.Id) + $Extra)
}

function Show-ReopenRefused {
  param([string]$Key)
  Stop-BootBar
  Clear-TabRerun
  Write-Host ("  " + (Get-ClmText $Key)) -ForegroundColor Yellow
  if (Test-RichTerminal) { Start-Sleep -Seconds 3 }
}

function Assert-Online {
  if (Test-Network) { return }
  Stop-BootBar
  Write-Output ("  " + (Get-ClmText "accounts.network.offline"))
  exit 1
}

function Invoke-TextStartup {
  param([bool]$Update, [bool]$Drive)
  if ($Update) { Update-ClaudeForAccounts @(Get-Accounts) }
  if ($Drive -and (Test-DriveAuto) -and (Import-ClmGroup drive)) { $null = Invoke-DriveCliSync $false }
  Assert-Online
}

$cli = Get-CliCommand $args
if ($null -ne $cli) {
  if (-not (Test-CliQuick $args)) { Import-ClmGroupOrReload @("drive", "sync", "mcp") $PSCommandPath $args }
  $code = Invoke-CliCommand $cli $args
  if ($script:CliRestart) { Restart-Clm $PSCommandPath $args }
  exit $code
}

$direct = $null
$update = $true
$selfUpdate = $true
$openWeb = $false
$rest = @()
$argv = $args
$options = $args
$reopen = Get-ReopenRequest $args
if ($null -ne $reopen) { $options = $reopen.Rest }
if ($null -ne $reopen -and $reopen.Error) {
  Show-ReopenRefused $reopen.Error
  $argv = $options
  $reopen = $null
}
foreach ($a in $options) {
  if ($a -match "^-([1-9])$") { $direct = [int]$Matches[1] - 1 }
  elseif ($a -eq "--no-update") { $update = $false; $selfUpdate = $false }
  elseif ($a -eq "--updated") { $selfUpdate = $false }
  elseif ($a -eq $script:WebFlag) { $openWeb = $true }
  elseif ($a -eq "--usage") {
    foreach ($u in Get-AllUsages) { Write-Output (Format-Row $u) }
    exit 0
  }
  else { $rest = $rest + $a }
}

$driveCli = Get-DriveCliAction $argv
$menuMode = $null -eq $driveCli -and $null -eq $direct -and $null -eq $reopen -and (Test-RichTerminal)
if ($openWeb -and -not $menuMode) {
  Write-Output ("  " + (Get-ClmText "menu.cli.web.needs.terminal"))
  exit 1
}
if ($null -eq $driveCli) { Assert-Online }
if ($selfUpdate -and -not $menuMode -and (Update-Clm)) { Restart-Clm $PSCommandPath $argv }
if ($null -ne $driveCli) { Import-ClmGroupOrReload @("drive") $PSCommandPath $argv; exit (Invoke-DriveCli $driveCli) }

if ($null -ne $direct) {
  $accs = @(Get-Accounts)
  if ($direct -ge $accs.Count) { Write-Output (Get-ClmText "menu.cli.no.account.number" @(($direct + 1))); exit 1 }
  Invoke-TextStartup $update $true
  Import-ClmGroupOrReload @("drive", "sync") $PSCommandPath $argv
  Start-Account $accs[$direct] $rest
  exit $LASTEXITCODE
}

if ($null -ne $reopen) {
  Invoke-TextStartup $update $true
  Import-ClmGroupOrReload @("drive", "sync") $PSCommandPath $argv
  $claim = Open-ConversationClaim $reopen.Acc $reopen.Id
  if ($null -ne $claim) {
    try { Start-Conversation $reopen $rest } finally { $claim.Dispose() }
    exit $LASTEXITCODE
  }
  Show-ReopenRefused "cli.reopen.alreadyOpen"
  $argv = $options
  $update = $false
  $selfUpdate = $false
  $menuMode = Test-RichTerminal
}

$chosen = $null
$fallback = -not $menuMode
if ($menuMode) {
  try { $chosen = Invoke-AccountMenu $update $selfUpdate $openWeb }
  catch {
    Exit-UiScreen
    $fallback = $true
    Write-Host ("  " + (Get-ClmText "menu.cli.ui.unavailable" @($_.Exception.Message))) -ForegroundColor DarkGray
  }
}
if ($script:MenuOffline) {
  Write-Output ("  " + (Get-ClmText "accounts.network.offline"))
  exit 1
}
if ($script:ClmUpdated) {
  Write-Host ("  " + (Get-ClmText "menu.cli.clm.updated.restarting")) -ForegroundColor DarkGray
  Restart-Clm $PSCommandPath (Get-WebRestartArgs $argv)
}
if ($fallback) {
  if ($selfUpdate -and $menuMode -and -not $script:ClmChecked -and (Update-Clm)) { Restart-Clm $PSCommandPath $argv }
  Invoke-TextStartup ($update -and -not $script:MenuUpdated) (-not $script:DriveChecked)
  $usages = @(Get-AllUsages)
  foreach ($u in $usages) { Write-Host (Format-Row $u) }
  $chosen = Read-AccountNumber $usages
}

if ($script:MenuRestart) {
  Clear-ConsoleScreen
  if (-not (Update-Clm -Recheck)) { Start-Sleep -Seconds 3 }
  Restart-Clm $PSCommandPath (Get-WebRestartArgs $argv)
}

if ($null -eq $chosen) { exit 0 }
Import-ClmGroupOrReload @("drive", "sync") $PSCommandPath $argv
Clear-ConsoleScreen
Start-Account $chosen $rest
exit $LASTEXITCODE
} finally { Restore-ConsoleEncoding $script:ConsoleEncodingBefore }
