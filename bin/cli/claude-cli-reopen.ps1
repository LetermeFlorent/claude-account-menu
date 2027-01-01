. Import-ClmModule claude-accounts, claude-tab-rerun

function Get-ReopenRequest {
  param([object[]]$Argv)
  $list = [string[]]@($Argv | ForEach-Object { [string]$_ })
  $at = [Array]::IndexOf($list, $script:ReopenFlag)
  if ($at -lt 0 -or @($list | Where-Object { $_ -match "^-[1-9]$" }).Count -gt 0) { return $null }
  $end = $at + 1
  while ($end -lt $list.Count -and $end -le $at + 2 -and -not $list[$end].StartsWith("--")) { $end++ }
  $values = @($list | Select-Object -Skip ($at + 1) -First ($end - $at - 1))
  $request = @{ Acc = $null; Id = ""; Rest = [string[]]@(@($list | Select-Object -First $at) + @($list | Select-Object -Skip $end)); Error = "cli.reopen.badValues" }
  if ($values.Count -ne 2 -or -not (Test-AccountDir $values[0]) -or -not (Test-ConversationId $values[1])) { return $request }
  $request.Id = $values[1]
  $request.Acc = Get-Accounts | Where-Object { $_.Dir -ceq $values[0] } | Select-Object -First 1
  $request.Error = ""
  if ($null -eq $request.Acc) { $request.Error = "cli.reopen.noAccount" }
  return $request
}
