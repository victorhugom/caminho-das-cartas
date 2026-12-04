# Shared configuration for the dev tooling (dot-source it: `. "$PSScriptRoot\lib\config.ps1"`).
# NO machine-specific path is committed. Each setting is resolved in this order:
#   1. environment variable   (OMDC_GODOT, OMDC_TOOLS)
#   2. tools/local.config.ps1 (git-ignored; copy tools/local.config.example.ps1)
#   3. auto-detection / a per-user default under %LOCALAPPDATA%
# Result: $OMDC with .Godot (editor executable) and .Tools/.Testbed/.Runs/.Export/.Gate (scratch + evidence folders,
# all OUTSIDE the repository).

$OMDC_GODOT = $null
$OMDC_TOOLS = $null
$localConfig = Join-Path (Split-Path -Parent $PSScriptRoot) "local.config.ps1"
if (Test-Path $localConfig) { . $localConfig }
if ($env:OMDC_GODOT) { $OMDC_GODOT = $env:OMDC_GODOT }
if ($env:OMDC_TOOLS) { $OMDC_TOOLS = $env:OMDC_TOOLS }

function Find-GodotExecutable {
    # Steam installs: look into every library listed in libraryfolders.vdf, then PATH.
    $steam = Join-Path ${env:ProgramFiles(x86)} "Steam\steamapps\libraryfolders.vdf"
    $roots = @()
    if (Test-Path $steam) {
        $roots += [regex]::Matches((Get-Content $steam -Raw), '"path"\s+"([^"]+)"') | ForEach-Object { $_.Groups[1].Value -replace '\\\\', '\' }
    }
    foreach ($r in $roots) {
        $hit = Get-ChildItem (Join-Path $r "steamapps\common\Godot Engine") -Filter "godot*.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    $cmd = Get-Command "godot*" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    return $null
}

if (-not $OMDC_GODOT) { $OMDC_GODOT = Find-GodotExecutable }
if (-not $OMDC_TOOLS) { $OMDC_TOOLS = Join-Path $env:LOCALAPPDATA "omdc-dev" }

$OMDC = [pscustomobject]@{
    Godot   = $OMDC_GODOT
    Tools   = $OMDC_TOOLS
    Testbed = Join-Path $OMDC_TOOLS "omdc-testbed"   # throw-away copy of the project (tests, captures)
    Runs    = Join-Path $OMDC_TOOLS "omdc-runs"      # scenario runs, reports, screenshots
    Export  = Join-Path $OMDC_TOOLS "omdc-export"    # PCKs produced only to inspect their contents
    Gate    = Join-Path $OMDC_TOOLS "omdc-gate"      # gate snapshot and last report
}
if (-not $OMDC.Godot) { Write-Host "Godot executable not found. Set OMDC_GODOT or tools\local.config.ps1 (see tools\local.config.example.ps1)."; exit 2 }
