<#
.SYNOPSIS  Starts the game for an instrumented playtest with the REAL collection, on a SAFE profile (M4.3b).
.DESCRIPTION
  Default: a named profile slot ("playtest") that lives in its own folder (user://profiles/<slot>/): the player's real
  profile (user://profile.json), its .bak files and user://legacy_backup are never read, written or moved.
  -Fresh   starts the slot from zero: the slot's existing files are MOVED to an archive folder next to it (never deleted).
  -Main    uses the player's real profile instead of a slot (real collection, real progression).
  -Upgrades  debug-only controlled environment: the 3 upgrade cards appear next to the player in the first scene with
             abilities (a card the profile already found or used is not given again: its spot shows a mana orb).
  -Earth     debug-only controlled environment for the Earth spikes (V22 Sprint 01): stations around the player (one target,
             aligned group, dispersed group, walls with a target behind, maximum reach with a 32 px ruler, live Eyes). Dummy
             Eyes never shoot and come back 2 s after dying.
  -Fire      debug-only controlled environment for the Fire meteor (V22 Sprint 02): stations around the player (one target,
             a tight group, a dispersed group, targets at the 48/192 px range limits with dotted range rings, walking
             targets, a wall with a target behind it, a closed room, live Eyes). Same dummy Eyes as -Earth; the hand is
             Basic, Fire and Earth (keys 1-3).
  -Audio     debug-only audio playtest (Sprint 11): overlay with the last cues/voices/music state and keys to play and tune
             any sound event in memory ([ ] pick, \ play, - = volume, ; ' pitch, F8 overlay, F9 print). See docs/audio.md.
  -Ui        debug-only unified playtest of the Sprint 07 UI: HUD (mana under the hearts, 3-card hand), inventory badge and the
             tarot draw (Q). Hand = Fire, Water, Wind; reserve = the rest of the catalog. F1/Shift+F1 damage, F2 heal,
             F3 cooldowns, F4 reserve size 0/1/3/7/9/all, F5 control legend, F9-F12 mana. Rules are the real ones.
  -Environment  debug-only environment playtest (Sprint 08): compare the visual profiles (cold start, intermediate, corrupted,
             boss) with fog/light/corruption/particles on and off, while walking and fighting. Works in any scene with an
             atmosphere (lobby, main map, dungeons): leave the lobby by the door to see the outdoor map. F1/F2 profile, F3 fog,
             F4 light, F5 corruption, F6 particles, F7/F8 six live Eyes / remove, F9 refill, F10 combat relief, F11 panel.
  -Enemy     debug-only enemy arena (Sprint 09A): spawn the Eye / melee variants (tiers 1-3, enemies/defs) one by one, in
             groups, mixed or as a speed race; walls to test the homing shots; clear/restart; compare under any environment
             profile. F1 family, F2 tier, F3 one, F4 x4, F5 mixed, F6 race, F7 walls, F8 clear, F9 refill, F10 profile, F11 panel.
  -World     debug-only integrated playtest of the Void World route (Sprint 09C): start a run in the Lobby, walk 01 > 06,
             visit the optional areas (Desafio, Santuario, Segredo), return and check persistence. F1-F6 jump to a region
             (debug only, never clears an encounter), Shift+F1-3 optional areas, F7 new run, F8 refill, F9 defeat the living
             enemies, F10 report (time per region, kills, cards used, mana and health left), F11 panel.
  -Bot       (with -World) Sprint 12A: UNASSISTED measurement bot (no health refill, no debug kills): plays encounters 01-05 and the
             boss with the real mana/damage and writes user://balance_bot_report.json. A baseline, not a human player.
  -Route     (with -World) Sprint 09E: autopilot of the whole route inside the real game: key, closed gate, finite
             encounters, 01 > 06 bridge crossings, entry/exit of the 4 dungeons (keys 1/2/3/4), optional areas, re-entry,
             reward persistence and the boss arena preparation. Prints [world-route] PASS/FAIL per step, writes
             user://world_route_report.json and quits (exit 1 on any failure).
  -Card <id>  debug-only arena for ANY card (Sprint 03): the Fire stations with the card's own range rings and numbers on
             screen; hand = Basic, the card, Fire (Earth when the card is Fire). Works for original and catalog cards
             (cards/defs, see docs/card-creation.md). Nothing puts the card in progression or loot.
  -InPlace   run straight from the project folder (needs the editor's class cache to be fresh: with new scripts and the
             editor closed Godot fails with 'Identifier not declared'). Default: a mirrored, freshly imported copy
             (<TOOLS>\omdc-playtest) so the editor and its cache are never touched; the user data folder is the same.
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
    [switch]$Upgrades,
    [switch]$Earth,
    [switch]$Fire,
    [switch]$Ui,
    [switch]$Audio,
    [switch]$Environment,
    [switch]$Enemy,
    [switch]$World,
    [switch]$Route,
    [switch]$Bot,
    [string]$Card = "",
    [switch]$InPlace,
    [switch]$DryRun
)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\lib\config.ps1"
if (-not $Main -and $Slot -notmatch '^[A-Za-z0-9_-]{1,40}$') { throw "Invalid slot name '$Slot' (allowed: letters, digits, _ and -, up to 40)." }
$userRoot = Join-Path $env:APPDATA "Godot\app_userdata\O Misterio das Cartas"
$project = Split-Path -Parent $PSScriptRoot
$runPath = $project
if (-not $InPlace) { $runPath = Join-Path $OMDC.Tools "omdc-playtest" }
$godotArgs = @("--path", $runPath, "--", "--real-collection")
if ($Upgrades) { $godotArgs += "--upgrade-test" }
if ($Earth) { $godotArgs += "--earth-test" }
if ($Fire) { $godotArgs += "--fire-test" }
if ($Ui) { $godotArgs += "--ui-test" }
if ($Audio) { $godotArgs += "--audio-test" }
if ($Environment) { $godotArgs += "--environment-test" }
if ($Enemy) { $godotArgs += "--enemy-test" }
if ($World -or $Route -or $Bot) { $godotArgs += "--world-test" }
if ($Bot) { $godotArgs += "--world-bot" }
if ($Route) { $godotArgs += "--world-route" }
if ($Card) {
    if ($Card -notmatch '^[a-z][a-z0-9_]{1,31}$') { throw "Invalid card id '$Card' (lower_snake_case, 2-32 chars)." }
    $godotArgs += "--card-test=$Card"
}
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
if ($DryRun) {
    if (-not $InPlace) { Write-Host "[dry-run] would mirror the project to $runPath and import it (first time: a few minutes)." }
    exit 0
}
if (-not $InPlace) {
    if ($runPath -notmatch "omdc-playtest") { throw "Unexpected playtest copy path: $runPath" }
    robocopy $project $runPath /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE)" }
    . (Join-Path $PSScriptRoot "lib\godot_import.ps1")
    $importLog = Join-Path $OMDC.Tools "omdc-playtest-import"
    New-Item -ItemType Directory -Force $importLog | Out-Null
    $code = Invoke-GodotImport -Godot $OMDC.Godot -Project $runPath -StdoutLog (Join-Path $importLog "import.stdout.log") `
        -StderrLog (Join-Path $importLog "import.stderr.log") -TimeoutSec 600
    if ($code -ne 0) { throw "import of the playtest copy failed (exit $code); see $importLog" }
}
& $OMDC.Godot @godotArgs
