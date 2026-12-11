<#
.SYNOPSIS  Proves that development-only files (gdUnit4, godot_mcp, tests, tools, docs) do NOT ship in a distributed build.
.DESCRIPTION
  Exports a PCK from the isolated testbed copy using the project's REAL export_presets.cfg
  (--export-pack needs no export templates and writes only to -OutDir), parses its directory and fails
  if any development path is inside. -Boot additionally runs the packed game briefly and fails on
  script/parse errors. The real project and its export paths are never touched.
  Exit 0 = clean.
#>
param([string]$Preset = "Windows Desktop", [switch]$Boot, [switch]$NoSync, [int]$TimeoutSec = 240,
    [string]$Testbed = "", [string]$OutDir = "",
    [string]$Godot = "")
$ErrorActionPreference = "Continue"
$project = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\lib\config.ps1"
. "$PSScriptRoot\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "check-export"   # automated run: never the player's real user data
if (-not $Testbed) { $Testbed = $OMDC.Testbed }
if (-not $OutDir) { $OutDir = $OMDC.Export }
if (-not $Godot) { $Godot = $OMDC.Godot }

if ($Testbed -notmatch "testbed") { throw "Testbed path must contain 'testbed'." }
New-Item -ItemType Directory -Force $OutDir | Out-Null
if (-not $NoSync) { robocopy $project $Testbed /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null }
$pck = Join-Path $OutDir "check.pck"; if (Test-Path $pck) { Remove-Item $pck -Force }
$p = Start-Process $Godot -ArgumentList @("--headless", "--path", "`"$Testbed`"", "--export-pack", "`"$Preset`"", "`"$pck`"") -PassThru -NoNewWindow `
    -RedirectStandardOutput (Join-Path $OutDir "export.out") -RedirectStandardError (Join-Path $OutDir "export.err")
if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; Write-Host "[check_export] TIMEOUT"; exit 124 }
if (-not (Test-Path $pck)) { Write-Host "[check_export] no PCK produced (preset '$Preset' missing/invalid?)"; exit 2 }
node (Join-Path $PSScriptRoot "check_export_pck.mjs") $pck --show 2
$code = $LASTEXITCODE
if ($code -eq 0 -and $Boot) {
    $run = Start-Process $Godot -ArgumentList @("--main-pack", "`"$pck`"", "--resolution", "640x360", "--position", "40,40", "--audio-driver", "Dummy", "--quit-after", "150") `
        -WorkingDirectory $OutDir -PassThru -NoNewWindow -RedirectStandardOutput (Join-Path $OutDir "boot.out") -RedirectStandardError (Join-Path $OutDir "boot.err")
    if (-not $run.WaitForExit(90000)) { Stop-Process -Id $run.Id -Force }
    $bad = Get-Content (Join-Path $OutDir "boot.err") -ErrorAction SilentlyContinue | Select-String "SCRIPT ERROR|Parse Error|Failed to load|Compile Error"
    if ($bad) { Write-Host "[check_export] packaged game logged errors:"; $bad | Select-Object -First 5 | ForEach-Object { "  $_" }; $code = 1 }
    else { Write-Host "[check_export] packaged game boots without script/parse errors" }
}
if ($code -eq 0 -and $Boot) {
    # Sprint 06: the production cards must load through the CardCatalog INSIDE the packaged game
    $smoke = Start-Process $Godot -ArgumentList @("--headless", "--main-pack", "`"$pck`"", "-s", "res://cards/catalog_smoke.gd") `
        -WorkingDirectory $OutDir -PassThru -NoNewWindow -RedirectStandardOutput (Join-Path $OutDir "smoke.out") -RedirectStandardError (Join-Path $OutDir "smoke.err")
    if (-not $smoke.WaitForExit(90000)) { Stop-Process -Id $smoke.Id -Force }
    $lines = @(Get-Content (Join-Path $OutDir "smoke.out") -ErrorAction SilentlyContinue)
    $fails = @($lines | Where-Object { $_ -like "CATALOG_SMOKE_FAIL*" })
    $okLine = @($lines | Where-Object { $_ -like "CATALOG_SMOKE_OK*" })
    if ($fails.Count -or -not $okLine.Count) {
        Write-Host "[check_export] catalog smoke test FAILED (packaged game):"
        if ($fails.Count) { $fails | Select-Object -First 8 | ForEach-Object { "  $_" } } else { "  no result line (see $(Join-Path $OutDir 'smoke.out') / smoke.err)" }
        $code = 1
    } else { Write-Host "[check_export] packaged game loads the production cards through the catalog ($($okLine[0]))" }
}
if ($code -eq 0 -and $Boot) {
    # V0.4: the Void World's ASCII plans (world/layouts/*.txt) are not Godot resources and shipped nowhere until include_filter listed them
    $ws = Start-Process $Godot -ArgumentList @("--headless", "--main-pack", "`"$pck`"", "-s", "res://world/world_smoke.gd") `
        -WorkingDirectory $OutDir -PassThru -NoNewWindow -RedirectStandardOutput (Join-Path $OutDir "world_smoke.out") -RedirectStandardError (Join-Path $OutDir "world_smoke.err")
    if (-not $ws.WaitForExit(90000)) { Stop-Process -Id $ws.Id -Force }
    $wl = @(Get-Content (Join-Path $OutDir "world_smoke.out") -ErrorAction SilentlyContinue)
    $wf = @($wl | Where-Object { $_ -like "WORLD_SMOKE_FAIL*" })
    $wo = @($wl | Where-Object { $_ -like "WORLD_SMOKE_OK*" })
    if ($wf.Count -or -not $wo.Count) {
        Write-Host "[check_export] world smoke test FAILED (packaged game):"
        if ($wf.Count) { $wf | Select-Object -First 8 | ForEach-Object { "  $_" } } else { "  no result line (see world_smoke.out / .err)" }
        $code = 1
    } else { Write-Host "[check_export] packaged game builds every region plan ($($wo[0]))" }
}
if ($code -eq 0 -and $Boot) {
    # V0.4 closing: ENTER every region of the packaged game through the real Region scene (plan loaded + terrain + player)
    $rs = Start-Process $Godot -ArgumentList @("--headless", "--main-pack", "`"$pck`"", "res://world/region_smoke.tscn", "--audio-driver", "Dummy") `
        -WorkingDirectory $OutDir -PassThru -NoNewWindow -RedirectStandardOutput (Join-Path $OutDir "region_smoke.out") -RedirectStandardError (Join-Path $OutDir "region_smoke.err")
    if (-not $rs.WaitForExit(180000)) { Stop-Process -Id $rs.Id -Force }
    $rl = @(Get-Content (Join-Path $OutDir "region_smoke.out") -ErrorAction SilentlyContinue)
    $rf = @($rl | Where-Object { $_ -like "REGION_SMOKE_FAIL*" })
    $ro = @($rl | Where-Object { $_ -like "REGION_SMOKE_OK*" })
    $re = @(Get-Content (Join-Path $OutDir "region_smoke.err") -ErrorAction SilentlyContinue | Select-String "sem planta|SCRIPT ERROR")
    if ($rf.Count -or -not $ro.Count -or $re.Count) {
        Write-Host "[check_export] region smoke test FAILED (packaged game):"
        if ($rf.Count) { $rf | Select-Object -First 8 | ForEach-Object { "  $_" } }
        if ($re.Count) { $re | Select-Object -First 5 | ForEach-Object { "  $_" } }
        if (-not $ro.Count) { "  no result line (see region_smoke.out / .err)" }
        $code = 1
    } else { Write-Host "[check_export] packaged game ENTERS every region and builds it from its plan ($($ro[0]))" }
}
exit $code
