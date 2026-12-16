<#
.SYNOPSIS  Atravessa as 8 pontes nos dois sentidos com o jogador real e mede a continuidade do universo V04 (RC10).
.EXAMPLE   .\tools\perf\run_universe_seams.ps1 -Label seams_v04      |  -Only 01_02
  Saida: <RUNS>\universe_perf\<label>.json (+ log). Janela real, testbed isolado, user:// isolado.
#>
param([string]$Label = "", [string]$Only = "", [int]$Fps = 60, [int]$Width = 1152, [int]$Height = 648, [switch]$NoSync, [switch]$Record, [switch]$Trace, [string]$Shots = "")
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$PSScriptRoot\..\lib\config.ps1"
. "$PSScriptRoot\..\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "universe_seams"
$testbed = $OMDC.Testbed; $godot = $OMDC.Godot
if ($testbed -notmatch "testbed") { throw "Testbed path must contain 'testbed'." }
$outDir = Join-Path $OMDC.Runs "universe_perf"; New-Item -ItemType Directory -Force $outDir | Out-Null
if (-not $Label) { $Label = "seams_" + (Get-Date -Format "HHmmss") }
if (-not $NoSync) {
    robocopy $project $testbed /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed" }
    . "$PSScriptRoot\..\lib\godot_import.ps1"
    $c = Invoke-GodotImport -Godot $godot -Project $testbed -StdoutLog "$outDir\import.out.log" -StderrLog "$outDir\import.err.log" -TimeoutSec 240
    if ($c -eq 124) { throw "import timeout" }
}
$pg = Join-Path $testbed "project.godot"; $text = Get-Content $pg -Raw
if ($text -match "ScenarioDriver=") { $text = $text -replace "ScenarioDriver=`"[^`"]*`"\r?\n", ""; Set-Content $pg $text -Encoding utf8 -NoNewline }
if ($text -notmatch "use_custom_user_dir") {
    $text = $text -replace "(config/name=""[^""]*"")", "`$1`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=""OMdC_testbed"""
    Set-Content $pg $text -Encoding utf8 -NoNewline
}
foreach ($f in @("settings.cfg", "audio_settings.cfg", "performance.cfg", "universe.cfg")) { Remove-Item (Join-Path $env:APPDATA "OMdC_testbed\$f") -Force -ErrorAction SilentlyContinue }
Start-Process $godot -ArgumentList @("--headless", "--path", "`"$testbed`"", "-s", "res://tools/perf/make_universe_seams_scene.gd") -Wait -NoNewWindow | Out-Null
$json = Join-Path $outDir "$Label.json"; $log = Join-Path $outDir "$Label.log"
$gargs = @("--path", "`"$testbed`"", "--resolution", "${Width}x${Height}", "--position", "40,40", "--audio-driver", "Dummy")
if ($Record) { $gargs += @("--write-movie", "`"$(Join-Path $outDir "$Label.avi")`"", "--fixed-fps", "$Fps") }
$gargs += @("res://tools/perf/universe_seams.tscn", "--", "out=`"$json`"", "fps=$Fps")
if ($Only) { $gargs += "only=$Only" }
if ($Trace) { $gargs += "trace=1" }
if ($Shots) { $gargs += "shots=`"$Shots`"" }
$p = Start-Process $godot -ArgumentList $gargs -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err"
if (-not $p.WaitForExit(900000)) { Stop-Process -Id $p.Id -Force; Write-Host "TIMEOUT"; exit 124 }
Get-Content $log | Select-String "UNIVERSE_SEAM" | ForEach-Object { $_.Line }
Write-Host "RESULT=$json"
