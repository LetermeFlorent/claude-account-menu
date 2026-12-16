. Import-ClmModule claude-drive-sealed, claude-drive-folders, claude-drive-presence, claude-state, claude-drive-lock, claude-text
$script:CredentialMarginMs = 60000
$script:CredLockWaitMs = 15000
$script:CredentialMaxAheadMs = [long]30 * 24 * 3600 * 1000
$script:CredentialArea = "credentials/"

function Get-CredentialExpiry {
  param($Cred)
  if ($null -eq $Cred -or $null -eq $Cred.claudeAiOauth) { return [long]0 }
  return [long]$Cred.claudeAiOauth.expiresAt
}

function Select-FresherCredential {
  param([long]$LocalExp, [long]$RemoteExp)
  if ($RemoteExp -gt $LocalExp) { return "remote" }
  if ($LocalExp -gt $RemoteExp) { return "local" }
  return "same"
}

function Get-CredentialName {
  param($Acc)
  return $Acc.Dir + ".json"
}

function Get-CredentialOwner {
  param($Remote)
  if ($null -eq $Remote -or $null -eq $Remote.Props) { return "" }
  return [string]$Remote.Props["who"]
}

function Select-CredentialSlot {
  param($Acc, $Listing)
  $name = Get-CredentialName $Acc
  $mine = Get-AccountEmail $Acc
  $who = Get-CredentialOwner $Listing[$name]
  if (-not $who -or -not $mine -or $who -eq $mine) { return @{ Name = $name; Remote = $Listing[$name] } }
  $slot = @{ Name = ($mine + ".json"); Remote = $null }
  foreach ($n in $Listing.Keys) {
    if ((Get-CredentialOwner $Listing[$n]) -ne $mine) { continue }
    if ($null -eq $slot.Remote -or [long]$Listing[$n].Exp -gt [long]$slot.Remote.Exp) { $slot = @{ Name = $n; Remote = $Listing[$n] } }
  }
  return $slot
}

function Read-LocalCredential {
  param($Acc)
  if ($script:OsName -eq "MacOS") { return Read-AccountCredential $Acc }
  $p = Join-Path (Get-AccountPath $Acc) ".credentials.json"
  if (-not (Test-Path -LiteralPath $p)) { return $null }
  try { $raw = Read-SharedText $p } catch { throw (Get-ClmText "drive.cred.unreadable") }
  try { return $raw | ConvertFrom-Json } catch { return $null }
}

function Assert-CredentialOwner {
  param($Acc, $Remote)
  $who = Get-CredentialOwner $Remote
  $mine = Get-AccountEmail $Acc
  if ($who -and -not $mine) { throw (Get-ClmText "drive.cred.unknownOwner") }
  if ($who -and $who -ne $mine) { throw (Get-ClmText "drive.cred.otherOwner" @($who)) }
}

function Assert-RemoteCredentialTrusted {
  param($Acc, $Remote)
  if (-not (Get-CredentialOwner $Remote)) { throw (Get-ClmText "drive.cred.noOwner") }
  if (-not (Get-AccountEmail $Acc)) { throw (Get-ClmText "drive.cred.unknownOwner") }
  if ([long]$Remote.Exp -gt [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() + $script:CredentialMaxAheadMs) { throw (Get-ClmText "drive.cred.tooFar") }
}

function Read-RemoteCredential {
  param($Slot, $Keys)
  $Remote = $Slot.Remote
  $text = Get-SealedText $Remote.Id ($script:CredentialArea + $Slot.Name) $Keys
  try { $cred = $text | ConvertFrom-Json } catch { throw (Get-ClmText "drive.cred.invalid") }
  if ($null -eq $cred -or [string]::IsNullOrEmpty([string]$cred.claudeAiOauth.accessToken)) { throw (Get-ClmText "drive.cred.invalid") }
  if ((Get-CredentialExpiry $cred) -ne [long]$Remote.Exp) { throw (Get-ClmText "drive.cred.invalid") }
  return $cred
}

function Send-LocalCredential {
  param($Acc, $Folders, $Slot, $Local, $Keys)
  $id = ""
  if ($null -ne $Slot.Remote) { $id = $Slot.Remote.Id }
  $props = @{ exp = ("" + (Get-CredentialExpiry $Local)) }
  $who = Get-AccountEmail $Acc
  if ($who) { $props["who"] = $who }
  $json = $Local | ConvertTo-Json -Depth 10 -Compress
  $name = $Slot.Name
  $null = Send-SealedText @{ FolderId = $Folders.Credentials; Name = $name; Seal = ($script:CredentialArea + $name); Text = $json; Props = $props; Id = $id; Keys = $Keys }
}

function Sync-CredentialUnlocked {
  param($Acc, $Folders, $Listing, $Keys)
  $local = Read-LocalCredential $Acc
  $slot = Select-CredentialSlot $Acc $Listing
  $remote = $slot.Remote
  Assert-CredentialOwner $Acc $remote
  $remoteExp = [long]0
  if ($null -ne $remote) { $remoteExp = [long]$remote.Exp }
  $pick = Select-FresherCredential (Get-CredentialExpiry $local) $remoteExp
  if ($pick -eq "local") { Send-LocalCredential $Acc $Folders $slot $local $Keys }
  if ($pick -ne "remote") { return $pick }
  Assert-RemoteCredentialTrusted $Acc $remote
  $cred = Read-RemoteCredential $slot $Keys
  if ((Get-CredentialExpiry (Read-LocalCredential $Acc)) -ge $remoteExp) { return "same" }
  Write-AccountCredential $Acc $cred
  return "remote"
}

function Sync-AccountCredential {
  param($Acc, $Folders, $Listing, $Keys = $null)
  if ($null -eq $Keys) { $Keys = Get-SyncKeys }
  $lock = Open-MachineLock $script:DriveCredsLock $script:CredLockWaitMs
  if ($null -eq $lock) { return "left" }
  try { return Sync-CredentialUnlocked $Acc $Folders $Listing $Keys } finally { Close-MachineLock $lock }
}

function Sync-DriveCredentials {
  param($Folders, $Accs, $Keys, $Res = $null)
  $listing = Get-DriveListing $Folders.Credentials
  $failed = 0
  foreach ($a in $Accs) {
    try { $null = Sync-AccountCredential $a $Folders $listing $Keys }
    catch {
      $failed++
      if ($null -ne $Res -and -not $Res.Failure) { $Res.Failure = $a.Dir + " : " + $_.Exception.Message }
    }
  }
  return $failed
}

function Sync-OneCredential {
  param($Acc)
  $keys = Get-SyncKeys
  $f = Get-DriveFolders
  return Sync-AccountCredential $Acc $f (Get-DriveListing $f.Credentials) $keys
}

function Receive-DriveCredential {
  param($Acc)
  if (-not (Test-DriveConnected)) { return $null }
  try { if ((Sync-OneCredential $Acc) -eq "remote") { return Read-AccountCredential $Acc } } catch { Write-Verbose $_.Exception.Message }
  return $null
}

function Send-DriveCredential {
  param($Acc)
  if (-not (Test-DriveConnected)) { return }
  try { $null = Sync-OneCredential $Acc } catch { Write-Verbose $_.Exception.Message }
}

function Test-CredentialUsable {
  param($Cred)
  return (Get-CredentialExpiry $Cred) -gt [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() + $script:CredentialMarginMs
}
