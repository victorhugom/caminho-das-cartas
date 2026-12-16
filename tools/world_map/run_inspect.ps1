<#
.SYNOPSIS  Modo de inspecao do Mundo do Vazio: renderiza as regioes reais (sem HUD/jogador/inimigos) no testbed isolado.
.PARAMETER Out   Pasta de saida (padrao: <runs>\world_inspect\<carimbo>).
.PARAMETER Only  Ids de regiao separados por virgula (padrao: todas).
#>
param([string]$Out = "", [string]$Only = "", [string]$Mode = "world", [string]$View = "", [string]$Tag = "", [switch]$Player, [switch]$NoSync)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$PSScriptRoot\..\lib\config.ps1"
. "$PSScriptRoot\..\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "world_inspect"
$Testbed = $OMDC.Testbed
$Godot = $OMDC.Godot
if ($Testbed -notmatch "testbed") { throw "Testbed path must contain 'testbed'." }
if (-not $Out) { $Out = Join-Path $OMDC.Runs ("world_inspect\" + (Get-Date -Format "yyyyMMdd-HHmmss")) }
New-Item -ItemType Directory -Force $Out | Out-Null
if (-not $NoSync) {
    robocopy $project $Testbed /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE)" }
    . "$PSScriptRoot\..\lib\godot_import.ps1"
    $code = Invoke-GodotImport -Godot $Godot -Project $Testbed -StdoutLog (Join-Path $Out "import.stdout.log") -StderrLog (Join-Path $Out "import.stderr.log") -TimeoutSec 180
    if ($code -ne 0) { Write-Host "import exit $code" }
}
Start-Process $Godot -ArgumentList @("--headless", "--path", "`"$Testbed`"", "-s", "res://tools/world_map/make_inspect_scene.gd") -Wait -NoNewWindow | Out-Null
$args2 = @("--path", "`"$Testbed`"", "--resolution", "640x360", "--position", "-3000,100", "--audio-driver", "Dummy",
    "res://tools/world_map/inspect_world.tscn", "--", "--out=`"$Out`"")
if ($Only) { $args2 += "--only=$Only" }
$args2 += "--mode=$Mode"
if ($View) { $args2 += "--view=$View"; $args2 += "--tag=$Tag" }
if ($Player) { $args2 += "--player=1" }
$p = Start-Process $Godot -ArgumentList $args2 -PassThru -NoNewWindow -RedirectStandardOutput (Join-Path $Out "godot.stdout.log") -RedirectStandardError (Join-Path $Out "godot.stderr.log")
if (-not $p.WaitForExit(300000)) { Stop-Process -Id $p.Id -Force; Write-Host "TIMEOUT"; exit 124 }
Write-Host "OUT=$Out"
