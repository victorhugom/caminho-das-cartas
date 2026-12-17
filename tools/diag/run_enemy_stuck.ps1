<#
.SYNOPSIS  Diagnostico RC11 de inimigos presos em props (headless, testbed isolado, --fixed-fps para ir mais rapido que o tempo real).
.EXAMPLE   .\tools\diag\run_enemy_stuck.ps1 -Label before -Enemy melee_t1      |  -Regions "01_despertar,04_travessia"
  Saida: <RUNS>\enemy_stuck\<label>.json (+ log).
#>
param([string]$Label = "", [string]$Enemy = "melee_t1", [string]$Regions = "", [int]$Seconds = 6, [string]$Trace = "", [string]$Wall = "0", [string]$Unstick = "1", [string]$Classify = "0", [string]$OldRegionFrom = "", [string]$Lateral = "0", [string]$MoveAfter = "0", [string]$Gaps = "", [switch]$NoSync, [int]$TimeoutSec = 900)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$PSScriptRoot\..\lib\config.ps1"
. "$PSScriptRoot\..\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "enemy_stuck"
$testbed = $OMDC.Testbed; $godot = $OMDC.Godot
if ($testbed -notmatch "testbed") { throw "Testbed path must contain 'testbed'." }
$outDir = Join-Path $OMDC.Runs "enemy_stuck"; New-Item -ItemType Directory -Force $outDir | Out-Null
if (-not $Label) { $Label = "stuck_" + (Get-Date -Format "HHmmss") }
if (-not $NoSync) {
    robocopy $project $testbed /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed" }
    . "$PSScriptRoot\..\lib\godot_import.ps1"
    $c = Invoke-GodotImport -Godot $godot -Project $testbed -StdoutLog "$outDir\import.out.log" -StderrLog "$outDir\import.err.log" -TimeoutSec 240
    if ($c -eq 124) { throw "import timeout" }
}
if ($OldRegionFrom) { cmd /c "git -C `"$project`" show ${OldRegionFrom}:world/region.gd > `"$(Join-Path $testbed "world\region.gd")`"" }  # diag: baked mesh of an older commit
$pg = Join-Path $testbed "project.godot"; $text = Get-Content $pg -Raw
if ($text -match "ScenarioDriver=") { $text = $text -replace "ScenarioDriver=`"[^`"]*`"\r?\n", ""; Set-Content $pg $text -Encoding utf8 -NoNewline }
if ($text -notmatch "use_custom_user_dir") {
    $text = $text -replace "(config/name=""[^""]*"")", "`$1`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=""OMdC_testbed"""
    Set-Content $pg $text -Encoding utf8 -NoNewline
}
Start-Process $godot -ArgumentList @("--headless", "--path", "`"$testbed`"", "-s", "res://tools/diag/make_enemy_stuck_scene.gd") -Wait -NoNewWindow | Out-Null
$json = Join-Path $outDir "$Label.json"; $log = Join-Path $outDir "$Label.log"
$gargs = @("--headless", "--path", "`"$testbed`"", "--fixed-fps", "60", "--audio-driver", "Dummy", "res://tools/diag/enemy_stuck.tscn", "--", "out=`"$json`"", "enemy=$Enemy", "seconds=$Seconds")
$gargs += "wall=$Wall"; $gargs += "unstick=$Unstick"; $gargs += "classify=$Classify"; $gargs += "lateral=$Lateral"; $gargs += "move_after=$MoveAfter"; if ($Gaps) { $gargs += "gaps=$Gaps" }
if ($Trace) { $gargs += "trace=$Trace" }
if ($Regions) { $gargs += "regions=$Regions" }
$p = Start-Process $godot -ArgumentList $gargs -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err"
if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; Write-Host "TIMEOUT"; exit 124 }
Get-Content $log | Select-String "ENEMY_STUCK_DONE" | ForEach-Object { $_.Line }
Write-Host "RESULT=$json"
