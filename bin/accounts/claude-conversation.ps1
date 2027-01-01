. Import-ClmModule claude-accounts, claude-json
$script:TalkMessagePattern = [regex]'(?<!\\)"type"\s*:\s*"(user|assistant)"'
$script:TalkFolderPattern = [regex]'(?<!\\)"cwd"\s*:\s*"((?:[^"\\]|\\.)*)"'

function Find-ConversationFile {
  param($Acc, [string]$Id)
  $root = Join-Path (Get-AccountPath $Acc) "projects"
  $found = @(Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue |
      ForEach-Object { Get-Item -LiteralPath (Join-Path $_.FullName ($Id + ".jsonl")) -Force -ErrorAction SilentlyContinue } |
      Where-Object { -not $_.PSIsContainer } | Sort-Object LastWriteTimeUtc -Descending)
  if ($found.Count -eq 0) { return "" }
  return $found[0].FullName
}

function Read-TalkField {
  param([string]$Line, [string]$Name)
  try { return [string](ConvertFrom-JsonText $Line)[$Name] } catch { return "" }
}

function Read-Conversation {
  param([string]$Path)
  $talk = @{ Messages = $false; Folder = "" }
  $tried = New-Object 'System.Collections.Generic.HashSet[string]'
  $reader = New-Object IO.StreamReader([IO.File]::Open($Path, "Open", "Read", "ReadWrite, Delete"), [Text.Encoding]::UTF8)
  try {
    while (-not ($talk.Messages -and $talk.Folder) -and $null -ne ($line = $reader.ReadLine())) {
      if (-not $talk.Messages -and $script:TalkMessagePattern.IsMatch($line)) { $talk.Messages = (Read-TalkField $line "type") -in @("user", "assistant") }
      if ($talk.Folder) { continue }
      $cwd = $script:TalkFolderPattern.Match($line)
      if (-not $cwd.Success -or -not $tried.Add($cwd.Groups[1].Value)) { continue }
      $folder = Read-TalkField $line "cwd"
      if ([IO.Directory]::Exists($folder) -and [IO.Path]::IsPathRooted($folder)) { $talk.Folder = $folder }
    }
  } finally { $reader.Dispose() }
  return $talk
}

function Get-Conversation {
  param($Acc, [string]$Id)
  $path = Find-ConversationFile $Acc $Id
  if (-not $path) { return $null }
  try { $talk = Read-Conversation $path } catch { return $null }
  if (-not $talk.Messages) { return $null }
  return $talk
}
