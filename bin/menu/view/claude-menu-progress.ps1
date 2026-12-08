. Import-ClmModule claude-tar-log, claude-ui-bars
$script:SkipNames = @("cache", "paste-cache", "session-env", "shell-snapshots", "ide")
$script:SkipConversations = @("projects/*.jsonl", "projects/*/subagents", "projects/*/tool-results")
$script:HiddenSkillPath = [regex]'^[^/]+/skills/\.[^/]*$'
$script:Sizes = @{}

function Test-Conversation {
  param([string]$Rel)
  foreach ($p in $script:SkipConversations) { if ($Rel -like ("*/" + $p)) { return $true } }
  return $false
}

function Measure-Tree {
  param([IO.FileSystemInfo]$Node, [string]$Rel, [string[]]$SkipPaths)
  if ($script:SkipNames -contains $Node.Name -or $Node.Name -like "*.lock" -or $SkipPaths -contains $Rel -or $script:HiddenSkillPath.IsMatch($Rel) -or (Test-Conversation $Rel)) { return 0 }
  if (-not ($Node -is [IO.DirectoryInfo])) {
    $len = [long]$Node.Length + 1
    $script:Sizes[$Rel] = $len
    return $len
  }
  $n = [long]1
  $script:Sizes[$Rel + "/"] = 1
  try { $children = $Node.EnumerateFileSystemInfos() } catch { return $n }
  foreach ($c in $children) { $n += Measure-Tree $c ($Rel + "/" + $c.Name) $SkipPaths }
  return $n
}

function Measure-Entries {
  param([string[]]$Items, [string[]]$SkipPaths)
  $script:Sizes = @{}
  $total = [long]0
  foreach ($i in $Items) {
    $full = Join-Path $script:HomeDir $i
    if (Test-Path -LiteralPath $full) { $total += Measure-Tree (Get-Item -LiteralPath $full -Force) $i $SkipPaths }
  }
  return $total
}

function Read-TarLog {
  param([string]$Log)
  if (-not (Test-Path -LiteralPath $Log)) { return @() }
  try {
    $fs = [IO.File]::Open($Log, "Open", "Read", "ReadWrite")
    $sr = New-Object IO.StreamReader($fs)
    $txt = $sr.ReadToEnd()
    $sr.Close()
    return @($txt -split "`r?`n" | Where-Object { $_ -ne "" })
  } catch { return @() }
}

function Get-TarEntries {
  param([string]$OutLog, [string]$ErrLog)
  $bsd = @(Read-TarLog $ErrLog | Where-Object { $_ -match "^[ax] " } | ForEach-Object { $_.Substring(2) })
  return @(Read-TarLog $OutLog) + $bsd
}

function Get-ProgressBar {
  param([int]$Pct)
  $n = Get-BarCount $Pct $script:BarCells
  return $script:BarFull * $n + $script:BarEmpty * ($script:BarCells - $n)
}

function Get-WaitBar {
  param([int]$Tick)
  $at = [math]::Abs($Tick) % $script:BarCells
  return $script:BarEmpty * $at + $script:BarFull + $script:BarEmpty * ($script:BarCells - 1 - $at)
}

function Write-TarProgress {
  param([string]$Label, [int]$Pct)
  if ($script:UiOn) { Set-UiProgress $Label $Pct; return }
  Write-Host ("`r  " + $Label + "  " + (Get-ProgressBar $Pct) + "  " + ("" + $Pct + " %").PadLeft(5) + "   ") -NoNewline
}

function Get-EntryWeight {
  param([string]$Path)
  if ($script:Sizes.ContainsKey($Path)) { return $script:Sizes[$Path] }
  if ($script:Sizes.ContainsKey($Path + "/")) { return $script:Sizes[$Path + "/"] }
  if ($script:Sizes.Count -gt 0) { return 0 }
  return 1
}

function Wait-Tar {
  param($Proc, [string]$OutLog, [string]$ErrLog, [long]$Total, [string]$Label)
  $outReader = New-TarLogReader $OutLog
  $errReader = New-TarLogReader $ErrLog
  $last = -1; $done = [long]0
  while (-not $Proc.HasExited) {
    Wait-Progress 400
    foreach ($line in @(Read-TarLogLines $outReader)) { $done += Get-EntryWeight $line }
    foreach ($line in @(Read-TarLogLines $errReader)) { if ($line -match "^[ax] ") { $done += Get-EntryWeight $line.Substring(2) } }
    $pct = 0
    if ($Total -gt 0) { $pct = [int][math]::Min(99, [math]::Floor($done * 100 / $Total)) }
    if ($pct -ne $last) { Write-TarProgress $Label $pct; $last = $pct }
  }
  Write-TarProgress $Label 100
  if (-not $script:UiOn) { Write-Host "" }
}
