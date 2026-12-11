<#
.SYNOPSIS  Mede a performance real do menu V0.2 numa janela real (testbed isolado), uma configuracao por chamada.
.EXAMPLE   .\tools\perf\run_menu_perf.ps1 -Mode normal -Vsync on -Width 1152 -Height 648 -Seconds 60
  Saida: <RUNS>\menu_perf\<label>.json (+ log). Ultima linha: RESULT=<arquivo>
#>
param(
    [ValidateSet("normal", "reduced")][string]$Mode = "normal",
    [ValidateSet("on", "off")][string]$Vsync = "on",
    [ValidateSet("idle", "active", "transition")][string]$Workload = "active",
    [int]$Width = 1152, [int]$Height = 648,
    [int]$Cap = 0, [int]$Seconds = 60, [int]$Warmup = 5,
    [switch]$NoSync, [switch]$Borderless, [switch]$Fullscreen, [string]$Label = ""
)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$PSScriptRoot\..\lib\config.ps1"
. "$PSScriptRoot\..\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "perf"   # automated run: never the player's real user data
$testbed = $OMDC.Testbed; $godot = $OMDC.Godot
if ($testbed -notmatch "testbed") { throw "Testbed path must contain 'testbed'." }
$outDir = Join-Path $OMDC.Runs "menu_perf"; New-Item -ItemType Directory -Force $outDir | Out-Null
if (-not $Label) { $Label = "{0}_{1}_{2}x{3}_vsync-{4}_cap{6}_{5}" -f $Mode, $Workload, $Width, $Height, $Vsync, (Get-Date -Format "HHmmss"), $Cap }
if ($Fullscreen) { $Label += "_fs" }
if (-not $NoSync) {
    robocopy $project $testbed /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed" }
    . "$PSScriptRoot\..\lib\godot_import.ps1"
    $c = Invoke-GodotImport -Godot $godot -Project $testbed -StdoutLog "$outDir\import.out.log" -StderrLog "$outDir\import.err.log" -TimeoutSec 240
    if ($c -eq 124) { throw "import timeout" }
}
$pg = Join-Path $testbed "project.godot"; $text = Get-Content $pg -Raw
if ($text -match "ScenarioDriver=") { $text = $text -replace "ScenarioDriver=`"[^`"]*`"
?
", ""; Set-Content $pg $text -Encoding utf8 -NoNewline }  # o driver de cenarios nao pode rodar junto
if ($text -notmatch "use_custom_user_dir") {
    $text = $text -replace "(config/name=""[^""]*"")", "`$1`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=""OMdC_testbed"""
    Set-Content $pg $text -Encoding utf8 -NoNewline
}
# o user:// do testbed (custom_user_dir_name) fica em %APPDATA%\OMdC_testbed: limpa so os arquivos de CONFIGURACAO de teste
foreach ($f in @("settings.cfg", "audio_settings.cfg")) { Remove-Item (Join-Path $env:APPDATA "OMdC_testbed\$f") -Force -ErrorAction SilentlyContinue }
$userDir = Join-Path $env:APPDATA "Godot\app_userdata\OMdC_testbed"
if (Test-Path $userDir) { Remove-Item "$userDir\*" -Recurse -Force -ErrorAction SilentlyContinue }
$result = Join-Path $outDir "$Label.json"
$pos = if ($Borderless) { "0,0" } else { "40,40" }
$args2 = @("--path", "`"$testbed`"", "--resolution", "${Width}x${Height}", "--position", $pos, "--audio-driver", "Dummy")
if ($Borderless) { $args2 += "--borderless" }
if ($Fullscreen) { $args2 += "--fullscreen" }
$args2 += @("-s", "res://tools/perf/menu_perf.gd", "--", "--mode=$Mode", "--vsync=$Vsync", "--workload=$Workload", "--cap=$Cap",
    "--seconds=$Seconds", "--warmup=$Warmup", "--out=`"$result`"")
$p = Start-Process $godot -ArgumentList $args2 -PassThru -NoNewWindow -RedirectStandardOutput "$outDir\$Label.out.log" -RedirectStandardError "$outDir\$Label.err.log"
if (-not $p.WaitForExit(($Seconds + $Warmup + 90) * 1000)) { Stop-Process -Id $p.Id -Force; Write-Host "TIMEOUT"; exit 124 }
if (-not (Test-Path $result)) { Write-Host "no result (see $outDir\$Label.err.log)"; exit 4 }
Write-Host "RESULT=$result"
