<#
.SYNOPSIS  Captures the M2 lobby proof-of-concept scenarios (versions A-D, combat, grayscale, vegetation alternatives).
.DESCRIPTION  Runs tools\m2_chromatic\scenarios\*.json with the real-window scenario runner into OutRoot (default
  <TOOLS>\omdc-m2\runs). They are NOT in tests\visual\scenarios, so they never enter the gates. Read-only for the repo.
#>
param([string]$OutRoot = "", [string[]]$Only = @())
. "$PSScriptRoot\..\lib\config.ps1"
if (-not $OutRoot) { $OutRoot = $OMDC.Runs }
$names = Get-ChildItem "$PSScriptRoot\scenarios" -Filter *.json | ForEach-Object { $_.BaseName } | Sort-Object
if ($Only.Count) { $names = $names | Where-Object { $Only -contains $_ } }
$first = $true
foreach ($n in $names) {
    $a = @{ Scenario = "$PSScriptRoot\scenarios\$n.json"; Label = "m2"; OutRoot = $OutRoot }
    if (-not $first) { $a.NoSync = $true }; $first = $false
    $out = & "$PSScriptRoot\..\visual\run_scenario.ps1" @a *>&1 | ForEach-Object { "$_" }
    $dir = ($out | Where-Object { $_ -like "RUN_DIR=*" } | Select-Object -Last 1)
    Write-Host ("{0,-22} {1}" -f $n, $dir)
}
