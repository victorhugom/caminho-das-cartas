<#
.SYNOPSIS  READ-ONLY: proposes independent, reversible commits for the current working tree.
.DESCRIPTION
  Never runs git add/commit/push. It classifies every change and, with -OutDir, writes for each proposed commit
  a path list (use: git add --pathspec-from-file=<list>) and, for the two files that mix concerns
  (player/player.gd, project.godot), one patch per concern (use: git apply --cached <patch>).
  Order matters only where noted (commit 2 provides gdUnit4 + the scenario runner the later commits' tests need).

    1 migration  Godot 4.7 reserialization + generated *.uid / new *.import of the GAME and third-party addons
    2 tooling    gdUnit4 (vendored, pinned), tests/, tools/, docs/, CLAUDE.md, .gdlintrc, .gitignore
    3 joystick   VirtualJoystick -> CardGameVirtualJoystick (+ its tests)
    4 defect A   touching the joystick no longer attacks (+ tests, scenario)
    5 defect B   HealthBar respects max_health; player starts at full health (+ tests, scenarios)
    6 baselines  visual baselines (only AFTER human review/approval)
    7 local-only NOT committed: the project.godot hunk that enables the (git-ignored) Godot MCP addon; reproduce it with tools/mcp/setup.ps1
  Not versioned (ignored/local): .godot/, export_presets.cfg, tools/local.config.ps1, .claude/settings.local.json
.PARAMETER OutDir  Write <n>-<name>.txt path lists and *.patch files here (outside the repo).
.PARAMETER Files   Print every file of every group.
#>
param([string]$OutDir = "", [switch]$Files)
$ErrorActionPreference = "Continue"
$project = Split-Path -Parent $PSScriptRoot
Set-Location $project

$items = foreach ($line in (git status --porcelain=v1 -uall)) {
    if ($line.Length -lt 4) { continue }
    $p = $line.Substring(3).Trim('"'); if ($p -like "* -> *") { $p = ($p -split " -> ")[-1] }
    [pscustomobject]@{ Status = $line.Substring(0, 2).Trim(); Path = $p }
}
$g = [ordered]@{ "1 migration" = @(); "2 tooling" = @(); "3 joystick" = @(); "4 defect-A" = @(); "5 defect-B" = @(); "6 baselines" = @(); "7 local-only" = @(); "UNCLASSIFIED" = @() }
$mixed = @("player/player.gd", "project.godot")   # split by hunk, see below
$uidOf = { param($p) $p -replace '\.uid$', '' }
foreach ($i in $items) {
    $p = $i.Path
    if ($p -like ".claude/*" -or $p -eq "tools/local.config.ps1") { continue }       # local/ignored
    $base = if ($p -like "*.uid") { & $uidOf $p } else { $p }
    if ($p -in $mixed) { continue }
    elseif ($base -like "addons/godot_mcp/*") { continue }   # git-ignored local infrastructure (tools/mcp)
    elseif ($base -like "addons/virtual_joystick/virtual_joystick.gd" -or $base -like "addons/virtual_joystick/test/player.gd" -or $base -eq "gui/hud.gd" -or $base -like "tests/test_virtual_joystick.gd") { $g["3 joystick"] += $p }
    elseif ($base -in @("utils/helper.gd", "player/sausage_monster.gd") -or $base -like "tests/test_input_filters.gd" -or $base -like "tests/visual/scenarios/touch_attack_inputs.json") { $g["4 defect-A"] += $p }
    elseif ($base -like "gui/healthBar/health_bar.gd" -or $base -like "tests/test_health_bar.gd" -or $base -like "tests/visual/scenarios/health_save_max_*.json") { $g["5 defect-B"] += $p }
    elseif ($p -like "tests/visual/baselines/*") { $g["6 baselines"] += $p }
    elseif ($p -like "addons/gdUnit4/*" -or $p -like "tests/*" -or $p -like "tools/*" -or $p -like "docs/*" -or $p -in @("CLAUDE.md", ".gdlintrc", ".gitignore")) { $g["2 tooling"] += $p }
    elseif ($p -eq "export_presets.cfg") { continue }
    elseif ($p -like "*.uid" -or $p -like "*.import" -or $p -match "\.(tres|tscn)$") { $g["1 migration"] += $p }
    else { $g["UNCLASSIFIED"] += $p }
}

# Mixed files: one patch per concern
$patches = @{}
function Split-Hunks([string]$file, [hashtable]$rules) {
    $d = git diff -- $file
    if (-not $d) { return }
    $parts = [regex]::Split(($d -join "`n"), '(?m)^(?=@@ )')
    $header = $parts[0]
    foreach ($h in $parts | Select-Object -Skip 1) {
        $target = "UNMATCHED"
        foreach ($k in $rules.Keys) { if ($h -match $k) { $target = $rules[$k]; break } }
        if (-not $patches.ContainsKey($target)) { $patches[$target] = @() }
        $patches[$target] += ,@($file, $header, $h)
    }
}
Split-Hunks "player/player.gd" @{ 'ui_attack' = "4 defect-A"; 'current_health' = "5 defect-B" }
Split-Hunks "project.godot" @{ 'godot_mcp' = "7 local-only" }
# any project.godot hunk not about godot_mcp belongs to the migration
if ($patches.ContainsKey("UNMATCHED")) {
    $mig = @($patches["UNMATCHED"] | Where-Object { $_[0] -eq "project.godot" }); $rest = @($patches["UNMATCHED"] | Where-Object { $_[0] -ne "project.godot" })
    if ($mig.Count) { $patches["1 migration"] = $mig }
    if ($rest.Count) { $patches["UNMATCHED"] = $rest } else { $patches.Remove("UNMATCHED") }
}

Write-Host "Proposed commits (nothing is staged or committed by this script):`n"
foreach ($k in $g.Keys) {
    $np = if ($patches.ContainsKey($k)) { @($patches[$k]).Count } else { 0 }   # @($null).Count would be 1
    Write-Host ("{0,-24} {1,4} change(s)  [{2} path(s) + {3} hunk patch(es)]" -f $k, ($g[$k].Count + $np), $g[$k].Count, $np)
    if ($Files -or $k -eq "UNCLASSIFIED") { $g[$k] | ForEach-Object { Write-Host "      $_" } }
}
if ($patches.ContainsKey("UNMATCHED")) { Write-Host "`nWARNING: hunks that matched no rule: $(@($patches['UNMATCHED']).Count) (review manually)" }

if ($OutDir) {
    New-Item -ItemType Directory -Force $OutDir | Out-Null
    foreach ($k in $g.Keys) { if ($g[$k].Count) { Set-Content (Join-Path $OutDir (($k -replace '[^\w-]', '_') + ".paths.txt")) $g[$k] -Encoding utf8 } }
    foreach ($k in $patches.Keys) {
        $i = 0
        foreach ($t in $patches[$k]) {
            $i++
            $name = Join-Path $OutDir (($k -replace '[^\w-]', '_') + "." + ($t[0] -replace '[\\/\.]', '_') + ".$i.patch")
            # UTF-8 WITHOUT BOM and exactly one trailing LF (git apply rejects a patch whose last line has no newline)
            [IO.File]::WriteAllText($name, (($t[1] + $t[2]) -replace "`r", "").TrimEnd("`n") + "`n", (New-Object Text.UTF8Encoding($false)))
        }
    }
    Write-Host "`nPath lists and hunk patches written to $OutDir"
}
Write-Host "`nNOTE commit 1 is a ONE-WAY format change (4.3 -> 4.7): align with the owner of the remote before any push."
Write-Host "NOTE order: 1, 2 (gdUnit4 + runner), 3, 4, 5 (each with its tests), 6 only after baseline approval; 7 is never committed."
