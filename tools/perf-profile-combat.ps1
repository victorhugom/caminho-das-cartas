<#
.SYNOPSIS  Isolates what makes the sustained fight expensive: runs only the combat phase with varying enemy count / firing.
.DESCRIPTION  .\tools\perf-profile-combat.ps1  (windowed, isolated user data). Prints physics ms per variant.
#>
param([int]$TimeoutSec = 200)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\lib\config.ps1"
. "$PSScriptRoot\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "perf-combat"
. "$PSScriptRoot\lib\godot_import.ps1"
$project = Split-Path -Parent $PSScriptRoot
$run = Join-Path $OMDC.Tools "omdc-playtest"
robocopy $project $run /MIR /XD ".git" "reports" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
$null = Invoke-GodotImport -Godot $OMDC.Godot -Project $run -StdoutLog (Join-Path $run "import.log") -StderrLog (Join-Path $run "import.log.err") -TimeoutSec 240
$env:OMDC_PERF_ONLY = "combat"
$rows = @()
foreach ($v in @(@{n = "0"; f = "0"}, @{n = "2"; f = "0"}, @{n = "8"; f = "0"}, @{n = "0"; f = "1"}, @{n = "2"; f = "1"}, @{n = "8"; f = "1"}, @{n = "8"; f = "1"}, @{n = "8"; f = "0"})) {
    $env:OMDC_PERF_ENEMIES = $v.n; $env:OMDC_PERF_FIRE = $v.f
    $log = Join-Path $run "perfcombat.log"
    $p = Start-Process -FilePath $OMDC.Godot -ArgumentList @("--path", "`"$run`"", "--resolution", "1152x648", "--position", "-3000,100", "--disable-vsync", "--max-fps", "0", "-s", "res://tests/perf/game_perf.gd") -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err" -WindowStyle Normal
    if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; throw "timeout" }
    $o = (Get-Content $log | Where-Object { $_ -like "PERF *" } | ForEach-Object { $_.Substring(5) | ConvertFrom-Json } | Where-Object { $_.phase -like "combat*" })
    $rows += [pscustomobject]@{ enemies = $v.n; firing = $v.f; physics_ms = $o.physics_ms; physics_max = $o.physics_max_ms; nav_ms = $o.nav_ms; hitches = $o.hitches_over_20ms; bodies2d = $o.bodies2d; nodes = $o.nodes }
}
Remove-Item Env:\OMDC_PERF_ONLY, Env:\OMDC_PERF_ENEMIES, Env:\OMDC_PERF_FIRE -ErrorAction SilentlyContinue
$rows | Format-Table -AutoSize
