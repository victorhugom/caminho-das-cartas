<#
.SYNOPSIS  Runs a scenario N times and proves (or refutes) determinism.
.DESCRIPTION
  Compares, run against run#0: the per-frame hash of the REAL rendered viewport, the sampled game-state
  trail and every snapshot hash. Also reports how many distinct frames the scenario produces so a
  static scene cannot masquerade as proof. Exit code 0 = DETERMINISTIC.
#>
param([Parameter(Mandatory = $true)][string]$Scenario, [int]$Runs = 3, [switch]$NoSync, [string]$OutRoot = "")
$ErrorActionPreference = "Continue"
$here = $PSScriptRoot
. "$PSScriptRoot\..\lib\config.ps1"
if (-not $OutRoot) { $OutRoot = $OMDC.Runs }

$dirs = @()
for ($i = 1; $i -le $Runs; $i++) {
    $a = @{ Scenario = $Scenario; Label = "det$i" }
    if ($NoSync -or $i -gt 1) { $a.NoSync = $true }
    $out = & "$here\run_scenario.ps1" @a *>&1 | ForEach-Object { "$_" }
    $line = $out | Where-Object { $_ -like "RUN_DIR=*" } | Select-Object -Last 1
    if (-not $line) { Write-Host ($out -join "`n"); Write-Host "run $i failed"; exit 2 }
    $dirs += $line.Substring(8)
}
node "$here\compare.mjs" determinism @dirs
exit $LASTEXITCODE
