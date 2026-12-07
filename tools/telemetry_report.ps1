<#
.SYNOPSIS  Gathers the dev-only playtest telemetry (RunTelemetry) of the last runs into ONE shareable file.
.DESCRIPTION
  The game writes one JSON per run to user://telemetry (Windows: %APPDATA%\Godot\app_userdata\<project>\telemetry).
  This script reads the newest -Last runs, prints a summary table and writes a single combined JSON
  (default: telemetry-report.json in the current folder). The records contain only game numbers: no user name, no
  machine name, no file path is copied into the output (the source folder is shown on screen only).
  Read-only on the source files.
.PARAMETER Last     How many runs (newest first). Default 5.
.PARAMETER Out      Output file. Default .\telemetry-report.json
.PARAMETER Since   Ignore runs written before this local date/time, ISO format: -Since '2026-12-06' or -Since '2026-12-06 14:30'.
.PARAMETER Today   Only runs written today (local date); same as -Since <today 00:00>.
.PARAMETER MinDuration  Ignore runs shorter than this many seconds (default 10): automated-test leftovers last ~0 s.
.PARAMETER StartMode     Only runs that started in this mode: dev_deck | real_collection (M4.3). Representative balance playtests = real_collection.
.PARAMETER ProfileState  Only runs from this profile state: new | with_progression (M4.3). Older records say 'unknown'.
.PARAMETER Dir      Telemetry folder (default: the game's user folder).
#>
param(
    [int]$Last = 5,
    [string]$Out = ".\telemetry-report.json",
    [string]$Dir = "",
    [datetime]$Since = [datetime]::MinValue,
    [switch]$Today,
    [ValidateSet('', 'dev_deck', 'real_collection', 'unknown')][string]$StartMode = '',
    [ValidateSet('', 'new', 'with_progression', 'unknown')][string]$ProfileState = '',
    [double]$MinDuration = 10
)
$ErrorActionPreference = "Stop"
if ($Today) { $Since = (Get-Date).Date }
if (-not $Dir) { $Dir = Join-Path $env:APPDATA "Godot\app_userdata\O Misterio das Cartas\telemetry" }
if (-not (Test-Path $Dir)) { Write-Host "No telemetry folder yet: $Dir`nPlay one instrumented run from the editor (debug build) first."; exit 1 }
$files = Get-ChildItem $Dir -Filter "run_*.json" | Where-Object { $_.LastWriteTime -ge $Since } | Sort-Object LastWriteTime -Descending | Select-Object -First $Last
if (-not $files) { Write-Host "No run_*.json in $Dir (a run is written when you die or start a new run)."; exit 1 }
$runs = @()
foreach ($f in $files) {
    $r = Get-Content $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    $mode = if ($r.start_mode) { $r.start_mode } else { 'unknown' }
    $state = if ($r.profile_state) { $r.profile_state } else { 'unknown' }
    if ($StartMode -and $mode -ne $StartMode) { continue }
    if ($ProfileState -and $state -ne $ProfileState) { continue }
    if ([double]$r.duration_s -ge $MinDuration) { $runs += $r }
}
if (-not $runs) { Write-Host "No run lasted at least $MinDuration s since $Since (lower -MinDuration to include shorter ones)."; exit 1 }
$runs | ForEach-Object {
    [pscustomobject]@{
        run = $_.run_id; mode = $(if ($_.start_mode) { $_.start_mode } else { 'unknown' }); profile = $(if ($_.profile_state) { $_.profile_state } else { 'unknown' }); cards0 = $_.collection_at_start; unlocked = $_.cards_unlocked; result = $_.cause; death_by = $_.death_cause; secs = $_.duration_s; combat = $_.combat_s
        dmg_hp = $_.damage_taken_hp; shots = $_.shots; hits = $_.hits; kills = $_.enemies_defeated
        mp_spent = $_.mana_spent_mp; mp_nat = $_.mana_recovered_natural_mp; mp_kill = $_.mana_from_kills_mp
        mp_waste = $_.mana_wasted_at_full_mp; mp_max = $_.mana_max_mp; mp_orb = $_.mana_from_orbs_mp; starved_s = $_.mana_seconds_starved_s; full_s = $_.mana_seconds_full_s; denied = $_.mana_denied; upg = $_.upgrades; orbs = $_.orbs; heals = $_.heals; shuffles = $_.shuffles; areas = ($_.area_order | ForEach-Object { Split-Path $_ -Leaf }) -join ">"
    }
} | ConvertTo-Csv -NoTypeInformation -Delimiter ";" | ForEach-Object { Write-Host $_ }
$report = [ordered]@{ generated_runs = $runs.Count; note = "dev telemetry, units: HP (1 heart = 3 HP), MP, seconds"; runs = $runs }
$report | ConvertTo-Json -Depth 8 | Set-Content -Path $Out -Encoding UTF8
Write-Host "Wrote $((Resolve-Path $Out).Path) ($($runs.Count) run(s))"
