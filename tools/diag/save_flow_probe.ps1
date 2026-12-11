<# Save V0.5 evidence: runs the real save/continue/new-game flow in an isolated user:// (testbed copy). #>
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$project\tools\lib\config.ps1"
. "$project\tools\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "save-flow"
robocopy $project $OMDC.Testbed /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
. "$project\tools\lib\godot_import.ps1"
$null = Invoke-GodotImport -Godot $OMDC.Godot -Project $OMDC.Testbed -StdoutLog (Join-Path $OMDC.Testbed "import.log") -StderrLog (Join-Path $OMDC.Testbed "import.log.err") -TimeoutSec 300
$ErrorActionPreference = "Continue"
& $OMDC.Godot --headless --path $OMDC.Testbed res://tools/diag/save_flow_probe.tscn --audio-driver Dummy 2>&1 | Where-Object { $_ -match "SAVE_FLOW|ERROR|SCRIPT" }
