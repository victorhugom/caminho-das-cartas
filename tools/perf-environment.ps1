<#
.SYNOPSIS
  Environment cost (Sprint 08): same scene, spawn point and 6 live Eyes, vsync OFF, real window. Runs the game with the
  atmosphere (full + each effect off) and without it (OMDC_NO_ENVIRONMENT=1 = the "before"), then prints a table.
.DESCRIPTION
  .\tools\perf-environment.ps1 [-Repeats 2]
  Uses the isolated mirror (<TOOLS>\omdc-playtest) like playtest.ps1. The numbers are for THIS machine/GPU: compare
  variants with each other, not with other computers. Output also goes to <TOOLS>\perf-environment.json.
#>
param([int]$Repeats = 2, [int]$TimeoutSec = 300)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\lib\config.ps1"
. "$PSScriptRoot\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "perf-env"   # automated run: never the player's real user data
. "$PSScriptRoot\lib\godot_import.ps1"
$project = Split-Path -Parent $PSScriptRoot
$run = Join-Path $OMDC.Tools "omdc-playtest"
robocopy $project $run /MIR /XD ".git" "reports" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed" }
$imp = Invoke-GodotImport -Godot $OMDC.Godot -Project $run -StdoutLog (Join-Path $run "import.log") -StderrLog (Join-Path $run "import.log.err") -TimeoutSec 240
$rows = @()
for ($i = 1; $i -le $Repeats; $i++) {
    foreach ($mode in @("with", "without")) {
        if ($mode -eq "without") { $env:OMDC_NO_ENVIRONMENT = "1" } else { Remove-Item Env:\OMDC_NO_ENVIRONMENT -ErrorAction SilentlyContinue }
        $log = Join-Path $run "perf-$mode-$i.log"
        $p = Start-Process -FilePath $OMDC.Godot -ArgumentList @("--path", "`"$run`"", "--resolution", "1152x648", "--position", "0,0", "-s", "res://tests/perf/environment_perf.gd", "--", "--profile=perf") -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err" -WindowStyle Minimized
        if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; throw "perf run timed out ($mode $i)" }
        Get-Content $log | Where-Object { $_ -like "PERF *" } | ForEach-Object {
            $o = $_.Substring(5) | ConvertFrom-Json
            $o | Add-Member run $i; $o | Add-Member mode $mode
            $rows += $o
        }
    }
}
Remove-Item Env:\OMDC_NO_ENVIRONMENT -ErrorAction SilentlyContinue
if (-not $rows.Count) { throw "no PERF lines (see $run\perf-*.log and .log.err)" }
$rows | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $OMDC.Tools "perf-environment.json") -Encoding UTF8
$rows | Group-Object variant | ForEach-Object {
    $g = $_.Group
    [pscustomobject]@{
        variant = $_.Name
        p50_ms = [math]::Round((($g | Sort-Object p50_ms)[[int]($g.Count / 2)]).p50_ms, 3)
        mean_ms = [math]::Round(($g | Measure-Object mean_ms -Average).Average, 3)
        p95_ms = [math]::Round(($g | Measure-Object p95_ms -Average).Average, 3)
        p99_ms = [math]::Round(($g | Measure-Object p99_ms -Average).Average, 3)
        gpu_ms = [math]::Round(($g | Measure-Object gpu_ms -Average).Average, 3)
        render_cpu_ms = [math]::Round(($g | Measure-Object render_cpu_ms -Average).Average, 3)
        fps = [math]::Round(($g | Measure-Object fps -Average).Average, 1)
        draw_calls = $g[0].draw_calls
        objects = $g[0].objects
        nodes = $g[0].nodes
        decor = $g[0].decor
    }
} | Format-Table -AutoSize
