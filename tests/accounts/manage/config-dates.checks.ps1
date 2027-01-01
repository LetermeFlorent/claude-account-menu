. Import-ClmModule claude-accounts, claude-json

$keepsText = $PSVersionTable.PSVersion.Major -lt 6 -or $PSVersionTable.PSVersion -ge [version]"7.5"

function Get-Instant {
  param([string]$Text)
  return [DateTimeOffset]::Parse($Text, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal).UtcTicks
}

function Get-DateFault {
  param([string]$Text)
  $written = ConvertTo-JsonText (ConvertFrom-JsonText ('{"when":"' + $Text + '","list":["' + $Text + '"]}'))
  $found = @([regex]::Matches($written, '"(\d{4}-\d\d-\d\d[^"]*)"') | ForEach-Object { $_.Groups[1].Value })
  if ($found.Count -ne 2) { return $Text + " -> " + $written }
  foreach ($f in $found) {
    if ($keepsText -and $f -cne $Text) { return $Text + " -> " + $f }
    if ((Get-Instant $f) -ne (Get-Instant $Text)) { return $Text + " -> " + $f }
  }
}

$odd = @("2026-12-11T08:35:30.000Z", "2026-12-11T08:35:30.120Z", "2026-12-11T08:35:30.1234567Z", "2026-12-11T09:35:30+01:00",
  "2026-12-21T11:15:00-08:00", "2026-12-11T08:35:30", "2026-12-11", "0001-01-01T00:00:00Z", "9999-12-31T23:59:59Z", "2028-02-29T00:00:00Z")
Assert-Equal "" (@($odd | ForEach-Object { Get-DateFault $_ }) -join " | ") "une date lue puis ecrite reste la meme date, entre guillemets"

$seed = [Environment]::TickCount -band 0x7fffffff
$dice = New-Object Random $seed
$faults = @(foreach ($i in 1..300) {
  $day = ([DateTime]"2000-01-01").AddSeconds($dice.Next()).AddMilliseconds($dice.Next(1000))
  $zone = @("Z", "+00:00", "+05:30", "-08:00", "+14:00")[$dice.Next(5)]
  $form = @("yyyy-MM-ddTHH:mm:ss", "yyyy-MM-ddTHH:mm:ss.f", "yyyy-MM-ddTHH:mm:ss.fff", "yyyy-MM-ddTHH:mm:ss.ffffff")[$dice.Next(4)]
  Get-DateFault ($day.ToString($form, [Globalization.CultureInfo]::InvariantCulture) + $zone)
})
Assert-Equal "" ($faults -join " | ") ("300 dates au hasard restent les memes (graine " + $seed + ")")

$utc = New-Object DateTime 2026, 12, 11, 8, 35, 30, ([DateTimeKind]::Utc)
Assert-Equal '"2026-12-11T08:35:30Z"' (ConvertTo-JsonText $utc) "un objet date s ecrit entre guillemets"
Assert-Equal '"2026-12-11T09:35:30+01:00"' (ConvertTo-JsonText ([DateTimeOffset]::new(2026, 12, 11, 9, 35, 30, [TimeSpan]::FromHours(1)))) "une date avec fuseau s ecrit entre guillemets"

$null = New-SandboxFile ".claude-dates/.claude.json" '{"oauthAccount":{"emailAddress":"a@example.org"},"cache":{"until":"2027-01-03T16:00:00-08:00"},"projects":{"/x":{"n":1}}}'
$datesAcc = [PSCustomObject]@{ Dir = ".claude-dates"; Name = "dates" }
Clear-AccountLogin $datesAcc
$after = Read-JsonFile (Get-AccountConfigFile $datesAcc)
Assert-True (-not $after.ContainsKey("oauthAccount")) "deconnexion : le compte est retire du fichier"
Assert-Equal "1" ("" + $after["projects"]["/x"]["n"]) "deconnexion : un fichier avec une date reste lisible, projets gardes"
Assert-Equal (Get-Instant "2027-01-03T16:00:00-08:00") (Get-Instant ([string](@([regex]::Matches([IO.File]::ReadAllText((Get-AccountConfigFile $datesAcc)), '"until": "([^"]+)"'))[0].Groups[1].Value))) "deconnexion : la date du fichier est gardee"
