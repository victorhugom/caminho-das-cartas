<#
.SYNOPSIS
  Game performance baseline (Consolidation V0.3): scene loads, idle, intense combat, repeated transitions.
.DESCRIPTION
  .\tools\perf-game.ps1 -Label before [-Repeats 3] [-Smoke]
  Mirrors the project to <TOOLS>\omdc-playtest, runs tests/perf/game_perf.gd in a real window (vsync off) with throw-away
  user data, and samples the Godot process (CPU time, working set, peak) from outside. Output: <TOOLS>\perf-game-<Label>.json
  and a table. Numbers are for THIS machine: compare before/after on the same machine, same conditions.
#>
param([string]$Label = "run", [int]$Repeats = 3, [switch]$Smoke, [int]$TimeoutSec = 420)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\lib\config.ps1"
. "$PSScriptRoot\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "perf-game"
. "$PSScriptRoot\lib\godot_import.ps1"
$project = Split-Path -Parent $PSScriptRoot
$run = Join-Path $OMDC.Tools "omdc-playtest"
robocopy $project $run /MIR /XD ".git" "reports" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed" }
$imp = Invoke-GodotImport -Godot $OMDC.Godot -Project $run -StdoutLog (Join-Path $run "import.log") -StderrLog (Join-Path $run "import.log.err") -TimeoutSec 240
if ($Smoke) { $env:OMDC_PERF_SMOKE = "1" } else { Remove-Item Env:\OMDC_PERF_SMOKE -ErrorAction SilentlyContinue }
$all = @()
# windowed = real GPU/draw numbers (frame time is capped by driver-level V-Sync on some machines); headless = the game's
# CPU cost per frame with no renderer, uncapped (the honest CPU number).
foreach ($mode in @("windowed", "headless")) {
for ($i = 1; $i -le $Repeats; $i++) {
    $log = Join-Path $run "perfgame-$Label-$mode-$i.log"
    $args2 = @("--path", "`"$run`"", "--resolution", "1152x648", "--position", "-3000,100", "--disable-vsync", "--max-fps", "0", "-s", "res://tests/perf/game_perf.gd")
    if ($mode -eq "headless") { $args2 = @("--headless") + $args2 }
    # NEVER start the window minimized: Windows throttles a minimized process (EcoQoS) and every CPU number is then
    # 10-50x worse than real play (found while profiling: physics 45 ms minimized vs 0.7 ms on screen). Off-screen instead.
    $p = Start-Process -FilePath $OMDC.Godot -ArgumentList $args2 -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err" -WindowStyle Normal
    $peak = 0; $cpu = 0; $sw = [Diagnostics.Stopwatch]::StartNew()
    while (-not $p.HasExited) {
        Start-Sleep -Milliseconds 500
        $g = Get-Process -Id $p.Id -ErrorAction SilentlyContinue
        if ($g) { $peak = [math]::Max($peak, $g.PeakWorkingSet64); $cpu = [math]::Max($cpu, $g.CPU) }
        if ($sw.Elapsed.TotalSeconds -gt $TimeoutSec) { Stop-Process -Id $p.Id -Force; throw "perf run timed out ($mode $i)" }
    }
    $wall = $sw.Elapsed.TotalSeconds
    $lines = Get-Content $log | Where-Object { $_ -like "PERF *" } | ForEach-Object { $_.Substring(5) | ConvertFrom-Json }
    if (-not $lines) { throw "no PERF lines (see $log and $log.err)" }
    $all += [pscustomobject]@{ mode = $mode; run = $i; wall_s = [math]::Round($wall, 1); cpu_s = [math]::Round($cpu, 1)
        cpu_pct_of_one_core = [math]::Round(100 * $cpu / $wall, 0); peak_ws_mb = [math]::Round($peak / 1MB, 0); phases = $lines }
}
}
$out = Join-Path $OMDC.Tools "perf-game-$Label.json"
$all | ConvertTo-Json -Depth 8 | Set-Content $out -Encoding UTF8
Write-Host "wrote $out"
foreach ($mode in @("windowed", "headless")) {
    Write-Host "== $mode (run 1)"
    ($all | Where-Object { $_.mode -eq $mode })[0].phases | Where-Object { $_.phase -ne "transitions" -and $_.mean_ms } |
        Select-Object phase, mean_ms, p99_ms, hitches_over_20ms, warm_nav_max_ms, physics_ms, physics_max_ms, nav_ms, nav_max_ms, render_cpu_ms, gpu_ms, draw_calls, nodes, enemies, static_mb, video_mb | Format-Table -AutoSize
}
$all | Select-Object mode, run, wall_s, cpu_s, cpu_pct_of_one_core, peak_ws_mb | Format-Table -AutoSize
