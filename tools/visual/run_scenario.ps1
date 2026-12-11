<#
.SYNOPSIS
  Runs ONE visual scenario in the isolated testbed and collects real captures, hashes, state and logs.
.DESCRIPTION
  * The live project is never touched: it is mirrored to a throw-away testbed, which gets the test-only
    ScenarioDriver autoload and an isolated user:// (custom user dir) - saves of the real game are safe.
  * Godot runs windowed (real renderer) with --fixed-fps so time is deterministic. Headless cannot
    capture (dummy renderer) and is therefore not used.
  * Hard limits: wall-clock timeout, max log size, run retention and total storage cap.
  Exit codes: 0 completed | 124 timeout | 3 log too large | 4 no report produced | 2 setup error
  Last stdout line: RUN_DIR=<folder with report.json and snapshots\>
.PARAMETER Scenario   Name (tests\visual\scenarios\<name>.json) or a path to a scenario JSON.
.PARAMETER Label      Sub-folder name for this run (default: timestamp).
.PARAMETER Record     Also record the whole run with Movie Maker to <run>\movie.avi.
.PARAMETER NoSync     Reuse the current testbed (faster for repeated runs; use after one synced run).
.PARAMETER WindowMode Visible (default) | OffScreen (window placed outside the visible desktop).
#>
param(
    [Parameter(Mandatory = $true)][string]$Scenario,
    [string]$Label = "",
    [switch]$Record,
    [switch]$NoSync,
    [ValidateSet("Visible", "OffScreen")][string]$WindowMode = "Visible",
    [int]$TimeoutSec = 180,
    [int]$MaxLogMB = 20,
    [int]$KeepRuns = 6,
    [int]$MaxStoreGB = 2,
    [string]$OutRoot = "",
    [string]$Testbed = "",
    [string]$Godot = "",
    [ValidateSet("", "gl_compatibility", "mobile", "forward_plus")][string]$Renderer = ""
)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$PSScriptRoot\..\lib\config.ps1"
. "$PSScriptRoot\..\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "scenarios"   # automated run: never the player's real user data
if (-not $OutRoot) { $OutRoot = $OMDC.Runs }
if (-not $Testbed) { $Testbed = $OMDC.Testbed }
if (-not $Godot) { $Godot = $OMDC.Godot }

if ($Testbed -notmatch "testbed") { throw "Testbed path must contain 'testbed'." }
if ($OutRoot -notmatch "omdc-runs") { throw "OutRoot must contain 'omdc-runs'." }
if (-not (Test-Path $Godot)) { Write-Host "Godot not found: $Godot"; exit 2 }

# --- resolve scenario -------------------------------------------------------------------------
$scenarioPath = if (Test-Path $Scenario) { (Resolve-Path $Scenario).Path } else { Join-Path $project "tests\visual\scenarios\$Scenario.json" }
if (-not (Test-Path $scenarioPath)) { Write-Host "Scenario not found: $Scenario"; exit 2 }
$spec = Get-Content $scenarioPath -Raw | ConvertFrom-Json
$name = $spec.name
$w = if ($spec.window) { [int]$spec.window[0] } else { 960 }
$h = if ($spec.window) { [int]$spec.window[1] } else { 540 }
$fps = if ($spec.fps) { [int]$spec.fps } else { 30 }
$frames = [int]$spec.frames
if ($frames -lt 1 -or $frames -gt 3600) { Write-Host "frames out of range (1..3600)"; exit 2 }

$stamp = if ($Label) { $Label } else { Get-Date -Format "yyyyMMdd-HHmmss" }
$runDir = Join-Path $OutRoot "$name\$stamp"
if (Test-Path $runDir) { Remove-Item $runDir -Recurse -Force }
New-Item -ItemType Directory -Force (Join-Path $runDir "snapshots") | Out-Null

# --- testbed: mirror + test-only patches ------------------------------------------------------
if (-not $NoSync) {
    robocopy $project $Testbed /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { Write-Host "robocopy failed ($LASTEXITCODE)"; exit 2 }
    # Re-import inside the testbed so the class cache / resources match the freshly mirrored scripts.
    . (Join-Path $PSScriptRoot "..\lib\godot_import.ps1")
    $impCode = Invoke-GodotImport -Godot $Godot -Project $Testbed -StdoutLog (Join-Path $runDir "import.stdout.log") `
        -StderrLog (Join-Path $runDir "import.stderr.log") -TimeoutSec 180
    if ($impCode -eq 124) { Write-Host "[run_scenario] import timeout"; exit 124 }
}
$pg = Join-Path $Testbed "project.godot"
$text = Get-Content $pg -Raw
if ($text -notmatch "ScenarioDriver=") {
    $text = $text -replace "\[autoload\]\r?\n", "[autoload]`n`nScenarioDriver=`"*res://tests/visual/scenario_driver.gd`"`n"
}
if ($text -notmatch "use_custom_user_dir") {
    $text = $text -replace "(config/name=""[^""]*"")", "`$1`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=""OMdC_testbed"""
}
Set-Content $pg $text -Encoding utf8 -NoNewline
if ($text -notmatch "ScenarioDriver=" -or $text -notmatch "custom_user_dir_name") { Write-Host "failed to patch testbed project.godot"; exit 2 }

# isolated user data: wipe the testbed's user dir (never the real game's)
# o user:// do testbed (custom_user_dir_name) fica em %APPDATA%\OMdC_testbed: limpa so os arquivos de CONFIGURACAO de teste
foreach ($f in @("settings.cfg", "audio_settings.cfg")) { Remove-Item (Join-Path $env:APPDATA "OMdC_testbed\$f") -Force -ErrorAction SilentlyContinue }
$userDir = Join-Path $env:APPDATA "Godot\app_userdata\OMdC_testbed"
if (Test-Path $userDir) { Remove-Item "$userDir\*" -Recurse -Force -ErrorAction SilentlyContinue }

# --- launch with watchdog ---------------------------------------------------------------------
if ($spec.touch) { $env:OMDC_TOUCH = "1" } else { Remove-Item Env:OMDC_TOUCH -ErrorAction SilentlyContinue }  # touch HUD scenarios (simulated touches)
$borderless = [bool]$spec.borderless  # janela sem moldura em (0,0): tamanho EXATO (responsividade); sem isso o SO reduz a janela
$pos = if ($WindowMode -eq "OffScreen") { "-3000,100" } elseif ($borderless) { "0,0" } else { "40,40" }
$godotArgs = @("--path", "`"$Testbed`"", "--resolution", "${w}x${h}", "--position", $pos,
    "--fixed-fps", "$fps", "--audio-driver", "Dummy", "--quit-after", "$($frames + 600)")
if ($borderless) { $godotArgs += "--borderless" }
if ($spec.fullscreen) { $godotArgs += "--fullscreen" }  # tamanho = o do monitor (exato)
if ($Renderer) { $godotArgs += @("--rendering-method", $Renderer) }  # Android renderer audit (Compatibility / Mobile on desktop)
if ($Record) { $godotArgs += @("--write-movie", "`"$runDir\movie.avi`"") }
if ($spec.scene) { $godotArgs += $spec.scene }
$godotArgs += @("--", "--scenario=`"$scenarioPath`"", "--out=`"$runDir`"")

$outLog = Join-Path $runDir "godot.stdout.log"; $errLog = Join-Path $runDir "godot.stderr.log"
$sw = [Diagnostics.Stopwatch]::StartNew()
$p = Start-Process $Godot -ArgumentList $godotArgs -PassThru -NoNewWindow -RedirectStandardOutput $outLog -RedirectStandardError $errLog
$code = 0
while (-not $p.HasExited) {
    Start-Sleep -Milliseconds 250
    if ($sw.Elapsed.TotalSeconds -gt $TimeoutSec) { Stop-Process -Id $p.Id -Force; $code = 124; Write-Host "[run_scenario] TIMEOUT after $TimeoutSec s"; break }
    $logBytes = ((Get-Item $outLog -ErrorAction SilentlyContinue).Length + (Get-Item $errLog -ErrorAction SilentlyContinue).Length)
    if ($logBytes -gt $MaxLogMB * 1MB) { Stop-Process -Id $p.Id -Force; $code = 3; Write-Host "[run_scenario] LOG TOO LARGE (> $MaxLogMB MB), killed"; break }
}
if ($code -eq 0) { $p.WaitForExit() }
$wall = [int]$sw.Elapsed.TotalSeconds

# --- result -----------------------------------------------------------------------------------
$report = Join-Path $runDir "report.json"
if ($code -eq 0 -and -not (Test-Path $report)) { $code = 4; Write-Host "[run_scenario] no report.json produced (see godot.stderr.log)" }
if (Test-Path $report) {
    $r = Get-Content $report -Raw | ConvertFrom-Json
    Write-Host ("[run_scenario] {0}: {1} frames, {2} snapshots, {3} engine errors, wall {4}s, gpu={5}" -f $r.scenario, $r.frames, $r.snapshots.Count, $r.errors.Count, $wall, $r.gpu)
}

# --- retention: per-scenario count and global size cap (only inside OutRoot) -------------------
$scenarioRoot = Join-Path $OutRoot $name
Get-ChildItem $scenarioRoot -Directory -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -Skip $KeepRuns |
    ForEach-Object { Remove-Item $_.FullName -Recurse -Force }
$all = Get-ChildItem $OutRoot -Directory -Recurse -Depth 1 -ErrorAction SilentlyContinue | Where-Object { $_.Parent.Parent -and $_.Parent.Parent.FullName -eq (Resolve-Path $OutRoot).Path } | Sort-Object LastWriteTime
$size = (Get-ChildItem $OutRoot -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
foreach ($d in $all) { if ($size -le $MaxStoreGB * 1GB) { break }; $s = (Get-ChildItem $d.FullName -Recurse -File | Measure-Object Length -Sum).Sum; Remove-Item $d.FullName -Recurse -Force; $size -= $s }

Write-Host "RUN_DIR=$runDir"
exit $code
