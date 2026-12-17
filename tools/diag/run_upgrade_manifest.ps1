<#
.SYNOPSIS  RC12: manifest of the capacity-card spots (mana/life) read from the real regions in a fresh profile.
.EXAMPLE   .\tools\diag\run_upgrade_manifest.ps1 [-Out file.txt]
#>
param([string]$Out = "", [int]$TimeoutSec = 600)
$ErrorActionPreference = "Continue"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$project\tools\lib\config.ps1"
. "$project\tools\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "upgrade-manifest"
. "$project\tools\lib\godot_import.ps1"
$run = Join-Path $OMDC.Tools "omdc-diag"
robocopy $project $run /MIR /XD ".git" "reports" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
$null = Invoke-GodotImport -Godot $OMDC.Godot -Project $run -StdoutLog (Join-Path $run "import.log") -StderrLog (Join-Path $run "import.log.err") -TimeoutSec 240
Start-Process $OMDC.Godot -ArgumentList @("--headless", "--path", "`"$run`"", "-s", "res://tools/diag/make_upgrade_manifest_scene.gd") -Wait -NoNewWindow | Out-Null
$log = Join-Path $run "manifest.log"
$p = Start-Process $OMDC.Godot -ArgumentList @("--headless", "--path", "`"$run`"", "--audio-driver", "Dummy", "res://tools/diag/upgrade_manifest.tscn") -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err"
if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; Write-Host "TIMEOUT" }
$text = (Get-Content $log -ErrorAction SilentlyContinue | Where-Object { $_ -match "^MANIFEST" }) -join "`n"
if ($Out) { Set-Content -Path $Out -Value $text -Encoding utf8 }
$text
