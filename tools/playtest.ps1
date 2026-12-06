<#
.SYNOPSIS  Starts the game for an instrumented playtest with the REAL collection, on a SAFE profile (M4.3b).
.DESCRIPTION
  Default: a named profile slot ("playtest") that lives in its own folder (user://profiles/<slot>/): the player's real
  profile (user://profile.json), its .bak files and user://legacy_backup are never read, written or moved.
  -Fresh   starts the slot from zero: the slot's existing files are MOVED to an archive folder next to it (never deleted).
  -Main    uses the player's real profile instead of a slot (real collection, real progression).
  -DryRun  prints what would run and which folder is used, without starting the game.
  The run is recorded by the dev telemetry (start_mode=real_collection, profile_slot, profile_state new|with_progression);
  read it with: .\tools\telemetry_report.ps1 -Today -StartMode real_collection
  The game opens on the main scene in a window (the project's debug build, run by Godot directly).
.PARAMETER Slot   Profile slot name, [A-Za-z0-9_-]{1,40}. Default "playtest".
#>
param(
    [string]$Slot = "playtest",
    [switch]$Fresh,
    [switch]$Main,
    [switch]$DryRun
)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\lib\config.ps1"
if (-not $Main -and $Slot -notmatch '^[A-Za-z0-9_-]{1,40}$') { throw "Invalid slot name '$Slot' (allowed: letters, digits, _ and -, up to 40)." }
$userRoot = Join-Path $env:APPDATA "Godot\app_userdata\O Misterio das Cartas"
$project = Split-Path -Parent $PSScriptRoot
$godotArgs = @("--path", $project, "--", "--real-collection")
if ($Main) {
    $where = Join-Path $userRoot "profile.json"
    Write-Host "Profile: the REAL one ($where) - progress made now is kept."
} else {
    $godotArgs += "--profile=$Slot"
    $slotDir = Join-Path $userRoot "profiles\$Slot"
    $where = Join-Path $slotDir "profile.json"
    if ($Fresh -and (Test-Path $slotDir)) {
        $files = Get-ChildItem $slotDir -File
        if ($files) {
            $archive = Join-Path $userRoot ("profiles\_archive\{0}-{1}" -f $Slot, (Get-Date -Format "yyyyMMdd-HHmmss"))
            if ($DryRun) { Write-Host "[dry-run] would move $($files.Count) file(s) of the slot to $archive" }
            else {
                New-Item -ItemType Directory -Force $archive | Out-Null
                $files | Move-Item -Destination $archive
                Write-Host "Slot '$Slot' archived to $archive (nothing deleted)."
            }
        }
    }
    Write-Host "Profile: slot '$Slot' ($where). The real profile and its backups are not touched."
}
Write-Host "Command: $($OMDC.Godot) $($godotArgs -join ' ')"
if ($DryRun) { exit 0 }
& $OMDC.Godot @godotArgs
