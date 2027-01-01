. (Join-Path (Split-Path -Parent $PSScriptRoot) "race-helpers.ps1")
. Import-ClmModule claude-conversation-claim
$claimChild = Join-Path $PSScriptRoot "claim-child.ps1"
$claimDir = Get-StatePath "reopen"

function Wait-ClaimFiles {
  param([string]$Gate, [int]$Count)
  $end = [DateTime]::UtcNow.AddSeconds(60)
  while (@(Get-ChildItem -LiteralPath $Gate -Filter "fini-*").Count -lt $Count -and [DateTime]::UtcNow -lt $end) { Start-Sleep -Milliseconds 25 }
}

$claimGate = Join-Path $script:Sandbox "claim-gate"
$null = New-Item -ItemType Directory -Path $claimGate -Force
$claimIds = @(foreach ($i in 1..20) { [guid]::NewGuid().ToString() })
$claimKids = @(foreach ($n in 1..4) { Start-RaceChild $claimChild @{ Bin = $bin; Gate = $claimGate; Name = ("c" + $n); Ids = ($claimIds -join ",") } })
Open-RaceGate $claimGate 4
Wait-ClaimFiles $claimGate 4
Assert-Null (Enter-ConversationLock $claimIds[0]) "reservation : tenue par un autre, refusee"
[IO.File]::WriteAllText((Join-Path $claimGate "lacher"), "x")
$claimRuns = @(foreach ($k in $claimKids) { Wait-RaceChild $k })
Assert-Equal "" (Format-RaceFailures $claimRuns) "reservation : aucun clm en erreur"
$claimTaken = @($claimRuns | ForEach-Object { $_.Out -split "\r?\n" } | Where-Object { $_ } | ForEach-Object { $_.Substring(5) })
Assert-Equal ((@($claimIds | Sort-Object)) -join ",") ((@($claimTaken | Sort-Object)) -join ",") "reservation : 4 clm en meme temps, chaque conversation prise une seule fois"
$claimMine = Enter-ConversationLock $claimIds[0]
Assert-True ($null -ne $claimMine) "reservation : libre des que l'autre clm finit"
Assert-Equal ($claimIds[0] + ".claim") ((Get-ChildItem -LiteralPath $claimDir -Filter "*.claim" | ForEach-Object { $_.Name }) -join ",") "reservation : les anciennes sont effacees"
$claimMine.Dispose()

$claimGate = Join-Path $script:Sandbox "claim-mort"
$null = New-Item -ItemType Directory -Path $claimGate -Force
$claimKid = Start-RaceChild $claimChild @{ Bin = $bin; Gate = $claimGate; Name = "mort"; Ids = $claimIds[1] }
Open-RaceGate $claimGate 1
Wait-ClaimFiles $claimGate 1
$claimBusy = Enter-ConversationLock $claimIds[1]
$claimKid.Proc.Kill()
$claimKid.Proc.WaitForExit()
Start-Sleep -Milliseconds 200
$claimFree = Enter-ConversationLock $claimIds[1]
$claimHeir = [int][IO.File]::ReadAllText((Join-Path $claimGate "fini-mort"))
Assert-True ($null -ne (Get-Process -Id $claimHeir -ErrorAction SilentlyContinue)) "reservation : le programme lance par le clm tue vit encore"
Assert-True ($null -eq $claimBusy -and $null -ne $claimFree) "reservation : clm tue, conversation de nouveau libre"
Stop-Process -Id $claimHeir -Force -ErrorAction SilentlyContinue
if ($null -ne $claimFree) { $claimFree.Dispose() }
Remove-Item -LiteralPath $claimDir -Recurse -Force
