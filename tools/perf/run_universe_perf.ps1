<#
.SYNOPSIS  Mede o custo do fundo (universo V04) em cenas reais, numa janela real, no testbed isolado (RC10).
.EXAMPLE   .\tools\perf\run_universe_perf.ps1 -Scenes r01,r04 -Modes current -Label baseline
           .\tools\perf\run_universe_perf.ps1 -Scenes r01,r04,s,r06 -Modes legacy,off,0,1,2 -Label v04
  Modos: current (nao forca nada) | legacy (ceu antigo) | off | 0 Economico | 1 Equilibrado | 2 Alto.
  Saida: <RUNS>\universe_perf\<label>.json. Numeros de PC NAO valem para o Galaxy Tab S9 FE.
#>
param(
    [string]$Scenes = "r01", [string]$Modes = "current", [int]$Seconds = 8,
    [int]$Width = 1152, [int]$Height = 648, [string]$Label = "", [switch]$NoSync
)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$PSScriptRoot\..\lib\config.ps1"
. "$PSScriptRoot\..\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "universe_perf"
$testbed = $OMDC.Testbed; $godot = $OMDC.Godot
if ($testbed -notmatch "testbed") { throw "Testbed path must contain 'testbed'." }
$outDir = Join-Path $OMDC.Runs "universe_perf"; New-Item -ItemType Directory -Force $outDir | Out-Null
if (-not $Label) { $Label = "perf_" + (Get-Date -Format "HHmmss") }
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
Start-Process $godot -ArgumentList @("--headless", "--path", "`"$testbed`"", "-s", "res://tools/perf/make_universe_probe_scene.gd") -Wait -NoNewWindow | Out-Null
$json = Join-Path $outDir "$Label.json"
$log = Join-Path $outDir "$Label.log"
$p = Start-Process $godot -ArgumentList @("--path", "`"$testbed`"", "--resolution", "${Width}x${Height}", "--position", "40,40", "--audio-driver", "Dummy",
    "res://tools/perf/universe_probe.tscn", "--", "scenes=$Scenes", "modes=$Modes", "seconds=$Seconds", "out=`"$json`"") `
    -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err"
$timeout = ([int]($Scenes.Split(",").Count * $Modes.Split(",").Count * ($Seconds + 4) + 60)) * 1000
if (-not $p.WaitForExit($timeout)) { Stop-Process -Id $p.Id -Force; Write-Host "TIMEOUT"; exit 124 }
Get-Content $log | Select-String "UNIVERSE_PERF" | ForEach-Object { $_.Line }
Write-Host "RESULT=$json"
