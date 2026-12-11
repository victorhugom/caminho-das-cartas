<#
.SYNOPSIS  Keeps development tools, tests, docs and sensitive files OUT of distributed builds (export_presets.cfg is not versioned).
.DESCRIPTION
  export_presets.cfg is machine-local (git-ignored), so the export filters cannot travel with the repo. This script makes the
  protection reproducible on any machine: it MERGES the required patterns into the `exclude_filter` of EVERY preset, keeping
  every pattern that is already there (existing export settings are preserved), is idempotent, and backs the file up first.
    .\tools\apply_export_filters.ps1            apply (creates export_presets.cfg.bak-<time> next to the file)
    .\tools\apply_export_filters.ps1 -Check     only report (exit 1 if any preset lacks a required pattern)
  No export_presets.cfg yet? Create the presets once in the editor (Project > Export), then run this script.
  Verify the RESULT (what actually ships) with:  .\tools\check_export.ps1 -Boot
.PARAMETER Path   Presets file (default: <project>\export_presets.cfg)
#>
param([string]$Path = "", [switch]$Check)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
if (-not $Path) { $Path = Join-Path $project "export_presets.cfg" }
if (-not (Test-Path $Path)) { Write-Host "No export_presets.cfg at $Path. Create the presets in the editor (Project > Export) and run this script again."; exit 2 }

# Patterns are Godot export globs relative to res://. Keep in sync with FORBIDDEN_* in tools/check_export_pck.mjs.
$required = @(
    "addons/gdUnit4/*", "addons/godot_mcp/*",               # development addons
    "tests/*", "tools/*", "docs/*", "_probe/*", "reports/*", # tests, tooling, documentation, scratch
    ".claude/*", "CLAUDE.md", ".gdlintrc", ".gitignore", ".gitattributes",   # agent / lint / git configuration
    ".env", ".env.*", "*.pem", "*.key", "auth_token", "local.config.ps1",    # anything that could hold a secret
    "export_presets.cfg*"                                                    # the presets themselves (and any backup of them)
)

# Runtime data that is NOT a Godot resource: "all_resources" skips it, so a build boots but cannot build any region.
$requiredInclude = @("world/layouts/*.txt")

$raw = [IO.File]::ReadAllText($Path)
$nl = if ($raw.Contains("`r`n")) { "`r`n" } else { "`n" }
$presets = 0; $missing = New-Object System.Collections.Generic.List[string]
$new = [regex]::Replace($raw, '(?m)^exclude_filter="(?<v>[^"]*)"', {
    param($m)
    $script:presets++
    $have = @($m.Groups['v'].Value -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $add = @($required | Where-Object { $have -notcontains $_ })
    if ($add.Count) { [void]$missing.Add("preset #$($script:presets): +$($add.Count)") }
    'exclude_filter="' + ((@($have) + $add) -join ', ') + '"'
})
$inclMissing = 0
$new = [regex]::Replace($new, '(?m)^include_filter="(?<v>[^"]*)"', {
    param($m)
    $have = @($m.Groups['v'].Value -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $add = @($requiredInclude | Where-Object { $have -notcontains $_ })
    if ($add.Count) { $script:inclMissing++; [void]$missing.Add("include_filter +$($add.Count)") }
    'include_filter="' + ((@($have) + $add) -join ', ') + '"'
})
if ($presets -eq 0) { Write-Host "No exclude_filter line found: is this a Godot 4 export_presets.cfg?"; exit 2 }

if ($Check) {
    if ($missing.Count) { Write-Host "FAIL: required patterns missing -> $($missing -join '; ')"; exit 1 }
    Write-Host "OK: all $presets preset(s) already exclude the required patterns"; exit 0
}
if ($missing.Count -eq 0) { Write-Host "Nothing to do: all $presets preset(s) already up to date (idempotent)."; exit 0 }
# The backup goes OUTSIDE the project (a copy inside it could itself be exported or show up in git).
. "$PSScriptRoot\lib\config.ps1"
$bakDir = Join-Path $OMDC.Tools "backups"
New-Item -ItemType Directory -Force $bakDir | Out-Null
$bak = Join-Path $bakDir ("export_presets.cfg.bak-" + (Get-Date -Format "yyyyMMdd-HHmmss"))
Copy-Item $Path $bak
[IO.File]::WriteAllText($Path, $new, (New-Object Text.UTF8Encoding($false)))
Write-Host "Updated $presets preset(s): $($missing -join '; '). Backup: $bak"
Write-Host "Next: .\tools\check_export.ps1 -Boot   (proves nothing from tests/tools/docs/addons ships)"
