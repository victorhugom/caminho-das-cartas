# TEMPORARY helper: run m2v_<env>_<variant> scenarios. usage: run_all.ps1 -Variants A,D -Envs lobby,main -Sync
param([string[]]$Variants = @("A","D"), [string[]]$Envs = @("lobby","main","d1","d2","d3","d4"), [switch]$Sync)
$p = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
$first = [bool]$Sync
foreach ($e in $Envs) { foreach ($v in $Variants) {
  $a = @{ Scenario = "$p\tools\m2_chromatic\void_world\scenarios\m2v_${e}_${v}.json"; Label = $v }
  if (-not $first) { $a.NoSync = $true }; $first = $false
  $out = & "$p\tools\visual\run_scenario.ps1" @a *>&1 | ForEach-Object { "$_" }
  "{0}/{1} :: {2}" -f $e, $v, (($out | Where-Object { $_ -like "*run_scenario]*" }) -join " ")
} }
