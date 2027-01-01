function New-FakeTrame {
  param([string]$Dir, [int]$Code = 0, [int]$Seconds = 0)
  $null = New-Item -ItemType Directory -Path $Dir -Force
  $log = Join-Path $Dir "trame.log"
  if ($script:OsName -eq "Windows") {
    $path = Join-Path $Dir "trame.cmd"
    $wait = ""
    if ($Seconds -gt 0) { $wait = "ping -n " + ($Seconds + 1) + " 127.0.0.1 >nul`r`n" }
    [IO.File]::WriteAllText($path, "@echo off`r`n" + $wait + "echo [%~1][%~2][%~3]>>`"" + $log + "`"`r`necho --rerun is not known`r`nexit /b " + $Code + "`r`n")
    return [PSCustomObject]@{ Path = $path; Log = $log }
  }
  $path = Join-Path $Dir "trame"
  [IO.File]::WriteAllText($path, "#!/bin/sh`nsleep " + $Seconds + "`n{ printf '[%s]' `"`$@`"; echo; } >> '" + $log.Replace("'", "'\''") + "'`necho '--rerun is not known'`nexit " + $Code + "`n")
  & chmod 700 $path
  return [PSCustomObject]@{ Path = $path; Log = $log }
}

function Read-FakeTrame {
  param($Fake)
  if (-not [IO.File]::Exists($Fake.Log)) { return "" }
  return @([IO.File]::ReadAllLines($Fake.Log)) -join "|"
}
