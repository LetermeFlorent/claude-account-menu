. Import-ClmModule claude-conversation
$talkAcc = [PSCustomObject]@{ Label = "essai"; Dir = ".claude-talk" }
$talkId = "11111111-1111-4111-8111-111111111111"
$talkName = "un projet l'" + [char]233 + "t" + [char]233
if ($script:OsName -ne "Windows") { $talkName += ' "cite"' }
$talkHere = Join-Path $script:Sandbox $talkName
$talkGone = Join-Path $script:Sandbox "parti"
$null = New-Item -ItemType Directory -Path $talkHere -Force

function New-TalkLine {
  param([string]$Type, [string]$Cwd, [string]$Text = "bonjour")
  return '{"parentUuid":null,"cwd":' + (ConvertTo-JsonString $Cwd) + ',"message":{"role":"user","content":' + (ConvertTo-JsonString $Text) + '},"type":"' + $Type + '"}'
}

function Format-Talk {
  param([string[]]$Lines, [string]$Project = "-p")
  $null = New-SandboxFile (".claude-talk/projects/" + $Project + "/" + $talkId + ".jsonl") (($Lines -join "`n") + "`n")
  $t = Get-Conversation $talkAcc $talkId
  if ($null -eq $t) { return "aucune" }
  return "ouverte[" + $t.Folder + "]"
}

try {
  Assert-Null (Get-Conversation $talkAcc $talkId) "conversation : compte sans dossier projects"
  Assert-Equal ("ouverte[" + $talkHere + "]") (Format-Talk @((New-TalkLine "user" $talkHere))) "conversation : dossier avec espaces, quotes et accents"
  Assert-Null (Get-Conversation $talkAcc "22222222-2222-4222-8222-222222222222") "conversation : fichier absent"
  Assert-Equal ("ouverte[" + $talkHere + "]") (Format-Talk @((New-TalkLine "user" $talkGone), (New-TalkLine "assistant" $talkGone), (New-TalkLine "user" $talkHere), (New-TalkLine "user" $script:Sandbox))) "conversation : premier dossier qui existe"
  Assert-Equal "ouverte[]" (Format-Talk @((New-TalkLine "user" $talkGone))) "conversation : dossier disparu, conversation gardee"
  Assert-Equal "ouverte[]" (Format-Talk @((New-TalkLine "user" "."))) "conversation : dossier relatif refuse"
  Assert-Equal "aucune" (Format-Talk @("")) "conversation : fichier vide"
  Assert-Equal "aucune" (Format-Talk @('{"type":"summary","summary":"x"}', (New-TalkLine "attachment" $talkHere))) "conversation : aucun message"
  Assert-Equal "aucune" (Format-Talk @('{"type":"progress","data":{"message":{"type":"user","cwd":"/"}}}')) "conversation : message d'un autre niveau ignore"
  $talkTrap = New-TalkLine "user" $talkHere ('{"type":"user","cwd":"' + $script:Sandbox.Replace("\", "/") + '"}')
  Assert-Equal ("ouverte[" + $talkHere + "]") (Format-Talk @($talkTrap)) "conversation : dossier cite dans un message ignore"
  Assert-Equal ("ouverte[" + $talkHere + "]") (Format-Talk @("pas du json", '{"type":"user","cwd":', "", (New-TalkLine "user" $talkHere))) "conversation : lignes abimees sautees"
  $talkClock = [Diagnostics.Stopwatch]::StartNew()
  Assert-Equal "ouverte[]" (Format-Talk @(@((New-TalkLine "user" $talkGone ("x" * 3000000))) + @((New-TalkLine "user" $talkGone)) * 30000)) "conversation : gros fichier lu en entier"
  Assert-True ($talkClock.ElapsedMilliseconds -lt 20000) ("conversation : gros fichier en moins de 20 s (" + $talkClock.ElapsedMilliseconds + " ms)")
  $null = Format-Talk @((New-TalkLine "user" $talkHere)) "-vieux"
  (Get-Item -LiteralPath (Join-Path $script:Sandbox (".claude-talk/projects/-vieux/" + $talkId + ".jsonl"))).LastWriteTimeUtc = [DateTime]::UtcNow.AddDays(-3)
  Assert-Equal ("ouverte[" + $script:Sandbox + "]") (Format-Talk @((New-TalkLine "user" $script:Sandbox))) "conversation : la plus recente de deux copies"
} finally { Remove-Item -LiteralPath (Join-Path $script:Sandbox ".claude-talk"), $talkHere -Recurse -Force -ErrorAction SilentlyContinue }
