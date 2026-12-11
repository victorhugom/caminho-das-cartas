<#
.SYNOPSIS  Executa o menu V0.2 numa resolucao EXATA (SubViewport do harness) e salva capturas + report.json.
.EXAMPLE   .\tools\visual\run_menu_res.ps1 -Width 2560 -Height 1440
  Saida: <RUNS>\menu_res_harness\<WxH>\ (snapshots/*.png e report.json).  Ultima linha: OUT=<pasta>
#>
param([int]$Width = 1280, [int]$Height = 720, [switch]$NoSync)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$PSScriptRoot\..\lib\config.ps1"
. "$PSScriptRoot\..\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "menu-res"   # automated run: never the player's real user data
$testbed = $OMDC.Testbed; $godot = $OMDC.Godot
if ($testbed -notmatch "testbed") { throw "Testbed path must contain 'testbed'." }
$out = Join-Path $OMDC.Runs "menu_res_harness\${Width}x${Height}"
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
New-Item -ItemType Directory -Force $out | Out-Null
if (-not $NoSync) {
    robocopy $project $testbed /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed" }
    . "$PSScriptRoot\..\lib\godot_import.ps1"
    if ((Invoke-GodotImport -Godot $godot -Project $testbed -StdoutLog "$out\import.out.log" -StderrLog "$out\import.err.log") -eq 124) { throw "import timeout" }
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
$a = @("--path", "`"$testbed`"", "--resolution", "640x360", "--position", "40,40", "--fixed-fps", "30", "--audio-driver", "Dummy",
    "--quit-after", "900", "-s", "res://tests/visual/menu_res_harness.gd", "--", "--w=$Width", "--h=$Height", "--out=`"$out`"")
$p = Start-Process $godot -ArgumentList $a -PassThru -NoNewWindow -RedirectStandardOutput "$out\godot.stdout.log" -RedirectStandardError "$out\godot.stderr.log"
if (-not $p.WaitForExit(180000)) { Stop-Process -Id $p.Id -Force; Write-Host "TIMEOUT"; exit 124 }
if (-not (Test-Path "$out\report.json")) { Write-Host "no report (see $out\godot.stderr.log)"; exit 4 }
Write-Host "OUT=$out"
