<#
.SYNOPSIS  Runs every visual scenario (or a subset) and compares each with its approved baseline.
.DESCRIPTION
  One synced+imported testbed, then each scenario in turn. For each: run -> compare with
  tests\visual\baselines\<scenario> (hash/SSIM/state/log gate) -> HTML report in the run folder.
  -Approve records the CURRENT runs as the new baselines (an explicit, reviewed action: look at the
  report/snapshots first). Exit code 0 only if every scenario PASSED.
.PARAMETER Only  Optional scenario names to run (default: all in tests\visual\scenarios).
#>
param([string[]]$Only = @(), [switch]$Approve, [switch]$NoSync, [double]$Ssim = 0.995, [switch]$StrictHash, [string]$OutRoot = "")
$ErrorActionPreference = "Continue"
$here = $PSScriptRoot
. "$PSScriptRoot\..\lib\config.ps1"
if (-not $OutRoot) { $OutRoot = $OMDC.Runs }

$project = Split-Path -Parent (Split-Path -Parent $here)
$scenarios = Get-ChildItem (Join-Path $project "tests\visual\scenarios") -Filter *.json | ForEach-Object { $_.BaseName } | Sort-Object
$allCount = @($scenarios).Count
if ($Only.Count) { $scenarios = $scenarios | Where-Object { $Only -contains $_ } }
if (-not $scenarios) { Write-Host "no scenarios selected"; exit 2 }

$label = "suite-" + (Get-Date -Format "yyyyMMdd-HHmmss")
$results = @(); $first = -not $NoSync
foreach ($s in $scenarios) {
    $a = @{ Scenario = $s; Label = $label; OutRoot = $OutRoot }
    if (-not $first) { $a.NoSync = $true }; $first = $false
    $out = & "$here\run_scenario.ps1" @a *>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    $runDir = ($out | Where-Object { $_ -like "RUN_DIR=*" } | Select-Object -Last 1)
    $row = [ordered]@{ Scenario = $s; Run = "ok"; Compare = "-"; Detail = "" }
    if ($code -ne 0 -or -not $runDir) { $row.Run = "FAIL($code)"; $row.Compare = "-"; $row.Detail = ($out | Select-Object -Last 2) -join " | "; $results += [pscustomobject]$row; continue }
    $runDir = $runDir.Substring(8)
    $base = Join-Path $project "tests\visual\baselines\$s"
    if ($Approve) {
        # never record a baseline from a run whose own expectations failed
        $chk = node "$here\compare.mjs" assert $runDir 2>&1
        if ($LASTEXITCODE -ne 0) { $row.Compare = "REFUSED"; $row.Detail = "expectations failed: " + ($chk | Where-Object { $_ -like "FAIL*" } | Select-Object -First 2) -join " | "; $results += [pscustomobject]$row; continue }
        $o = node "$here\compare.mjs" approve $runDir $base 2>&1; $row.Compare = "APPROVED"; $row.Detail = ($o | Select-Object -Last 1)
    } elseif (Test-Path (Join-Path $base "baseline.json")) {
        $flags = @("--ssim", "$Ssim"); if ($StrictHash) { $flags += "--strict-hash" }
        $o = node "$here\compare.mjs" compare $runDir $base @flags 2>&1
        $row.Compare = if ($LASTEXITCODE -eq 0) { "PASS" } else { "FAIL" }
        $row.Detail = ($o | Select-Object -First 3) -join " | "
    } else {
        # no approved baseline: judged by the scenario's policy (tools/visual/policy.mjs): unclassified => FAIL;
        # expectations_only / baseline_deferred => explicit expectations + engine log must be clean
        $o = node "$here\compare.mjs" nobaseline $runDir $s 2>&1
        $head = "$($o | Select-Object -First 1)"
        $row.Compare = if ($LASTEXITCODE -ne 0) { if ($head -like "*category=required*") { "NO-BASELINE" } else { "FAIL" } } elseif ($head -like "DEFERRED*") { "DEFERRED" } else { "EXPECT-ONLY" }
        $row.Detail = ($o | Select-Object -First 3) -join " | "
    }
    $results += [pscustomobject]$row
}
$results | Format-Table Scenario, Run, Compare -AutoSize | Out-String | Write-Host
$bad = $results | Where-Object { $_.Run -ne "ok" -or $_.Compare -in @("FAIL", "NO-BASELINE", "REFUSED") }
$pending = $results | Where-Object { $_.Compare -eq "DEFERRED" }
foreach ($d in $pending) { Write-Host ("  ~ {0}: baseline DEFERRED (pending, see coverage.json scenario_policy)" -f $d.Scenario) }
foreach ($b in $bad) { Write-Host ("  ! {0}: {1} {2}" -f $b.Scenario, $b.Compare, $b.Detail) }
$summary = [ordered]@{
    full = (@($scenarios).Count -eq $allCount); total = $results.Count
    baseline_pass = @($results | Where-Object { $_.Compare -eq "PASS" }).Count
    baseline_fail = @($results | Where-Object { $_.Compare -eq "FAIL" }).Count
    expectations_only = @($results | Where-Object { $_.Compare -eq "EXPECT-ONLY" }).Count
    deferred = @($results | Where-Object { $_.Compare -eq "DEFERRED" } | ForEach-Object { $_.Scenario })
    unclassified_no_baseline = @($results | Where-Object { $_.Compare -eq "NO-BASELINE" }).Count
    run_failures = @($results | Where-Object { $_.Run -ne "ok" }).Count
}
if (-not $Approve) { $summary | ConvertTo-Json -Compress | Set-Content (Join-Path $OutRoot "last-suite-summary.json") -Encoding utf8 }
if ($Approve) { Write-Host "Baselines recorded under tests\visual\baselines (review before committing)."; exit 0 }
if ($bad) { Write-Host "[suite] FAILED"; exit 1 }
Write-Host "[suite] ALL PASSED ($($results.Count) scenarios)"; exit 0
