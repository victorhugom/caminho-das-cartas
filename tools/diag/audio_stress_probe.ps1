<# Audio Polish V0.3 G-E: combate sintetico com musica; compara bancos. Uso: audio_stress_probe.ps1 [-Bank current|v03] #>
param([string]$Bank = "current")
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$project\tools\lib\config.ps1"
. "$project\tools\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "audio-stress"
$env:OMDC_AUDIO_BANK = $Bank
robocopy $project $OMDC.Testbed /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
. "$project\tools\lib\godot_import.ps1"
$null = Invoke-GodotImport -Godot $OMDC.Godot -Project $OMDC.Testbed -StdoutLog (Join-Path $OMDC.Testbed "import.log") -StderrLog (Join-Path $OMDC.Testbed "import.log.err") -TimeoutSec 300
$ErrorActionPreference = "Continue"
& $OMDC.Godot --headless --path $OMDC.Testbed res://tools/diag/audio_stress_probe.tscn --audio-driver Dummy 2>&1 | Where-Object { $_ -match "AUDIO_STRESS|SCRIPT ERROR|audio-bank" }
