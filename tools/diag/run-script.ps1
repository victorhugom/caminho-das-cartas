<#
.SYNOPSIS  Runs a diagnostic SceneTree script (-s) headless against an isolated mirror of the project; prints stdout+stderr.
.EXAMPLE   .\tools\diag\run-script.ps1 res://tools/diag/nav_diag.gd
#>
param([Parameter(Mandatory)][string]$Script, [switch]$Windowed, [int]$TimeoutSec = 300, [string]$Out = "")
$ErrorActionPreference = "Continue"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$project\tools\lib\config.ps1"
. "$project\tools\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "diag-script"
. "$project\tools\lib\godot_import.ps1"
$run = Join-Path $OMDC.Tools "omdc-diag"
robocopy $project $run /MIR /XD ".git" "reports" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
$null = Invoke-GodotImport -Godot $OMDC.Godot -Project $run -StdoutLog (Join-Path $run "import.log") -StderrLog (Join-Path $run "import.log.err") -TimeoutSec 240
$log = Join-Path $run "diag.log"
$a = @("--path", "`"$run`"", "-s", $Script)
if (-not $Windowed) { $a = @("--headless") + $a } else { $a = $a + @("--resolution", "1152x648", "--position", "-3000,100") }
$p = Start-Process -FilePath $OMDC.Godot -ArgumentList $a -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err" -WindowStyle Normal
if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; Write-Host "TIMEOUT" }
$text = (Get-Content $log, "$log.err" -ErrorAction SilentlyContinue) -join "`n"
if ($Out) { Set-Content -Path $Out -Value $text -Encoding utf8 } else { $text }
