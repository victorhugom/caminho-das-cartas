<#
.SYNOPSIS  Replays the proposed commit sequence (tools/git_groups.ps1) either in a DISCARDABLE clone (validation) or in THIS repo (-Real).
.DESCRIPTION
  -Target <dir>   clone this repository (HEAD preserved) into <dir>, create the branch there, copy the working-tree files of each
                  group and commit them. Nothing in this repository is touched. With -Validate every commit state is checked.
  -Real           create the local branch in THIS repository from the current HEAD and commit the groups from the working tree
                  (index operations only; the working tree is never modified; HEAD of the original branch is preserved). Never pushes.
  -IncludeBaselines  also commit group 6 (visual baselines) - only after they were reviewed and approved.
  Validation per commit (in -Target mode): 1 import has no new parse errors beyond the known VirtualJoystick one; 2 gdUnit + check;
  3 gdUnit; 4 gdUnit + touch_attack_inputs expectations; 5 gdUnit + health_save_* expectations; final: committed tree == working tree.
#>
param([string]$Target = "", [switch]$Real, [switch]$Validate, [switch]$IncludeBaselines, [string]$Branch = "chore/godot-4.7-and-dev-infra")
$ErrorActionPreference = "Continue"
$project = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\lib\config.ps1"
if ((-not $Target -and -not $Real) -or ($Target -and $Real)) { Write-Host "Use exactly one of -Target <dir> or -Real."; exit 2 }
$trailer = "`n`nCo-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"

# 1. the plan (path lists + hunk patches) from the working tree
$plan = Join-Path ([IO.Path]::GetTempPath()) ("omdc-plan-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
& "$PSScriptRoot\git_groups.ps1" -OutDir $plan | Out-Null
function PlanFile($n) { Join-Path $plan $n }
function Paths($prefix) { $f = Get-ChildItem $plan -Filter "$prefix*.paths.txt" | Select-Object -First 1; if ($f) { @(Get-Content $f.FullName) } else { @() } }
function Patches($prefix) { @(Get-ChildItem $plan -Filter "$prefix*.patch" | Sort-Object Name | ForEach-Object { $_.FullName }) }

$commits = @(
    @{ id = "1_migration"; msg = "chore: migrate project to Godot 4.7.2 (engine reserialization and uid files)`n`nOne-way format change (4.3 -> 4.7): scene/resource reserialization, generated *.uid and *.import files, project.godot migration." },
    @{ id = "2_tooling"; msg = "chore(dev): add gdUnit4 6.2.3, tests, visual scenario runner, quality gates, reproducible MCP setup and docs`n`nDevelopment-only; excluded from builds (tools/apply_export_filters.ps1). The Godot MCP addon stays local (tools/mcp)." },
    @{ id = "3_joystick"; msg = "fix: rename virtual joystick class for Godot 4.7 (VirtualJoystick -> CardGameVirtualJoystick)`n`nGodot 4.7 ships a native VirtualJoystick class; the addon's class_name now collides. Rename only; behaviour unchanged. Includes its tests." },
    @{ id = "4_defect-A"; msg = "fix: touching the virtual joystick no longer triggers an attack`n`nIgnore ui_attack coming from a mouse event emulated from touch. emulate_mouse_from_touch stays enabled (touch UI buttons need it); desktop mouse and the mobile AttackButton still attack." },
    @{ id = "5_defect-B"; msg = "fix: HealthBar respects max_health and the player starts at full health`n`nHearts = ceil(max/3); redraw every heart (no stale frame at multiples of 3); clamp to 0..max; free removed hearts; Player sets current_health = max_health." }
)
if ($IncludeBaselines) { $commits += @{ id = "6_baselines"; msg = "test(visual): add reviewed visual baselines`n`nApproved after human review of the expected differences (HealthBar stale-heart fix, joystick attack fix)." } }

function Run-Git($dir, [string[]]$gitArgs) { $o = & git -C $dir @gitArgs 2>&1; if ($LASTEXITCODE -ne 0) { throw "git $($gitArgs -join ' ') failed: $o" }; $o }

if ($Target) {
    if (Test-Path $Target) { throw "$Target already exists (refusing to overwrite)." }
    # The source folder may belong to another SID ("dubious ownership"): allow it for THIS command only (no global git config change).
    $safe = ($project -replace '\\', '/')
    Run-Git $project @("-c", "safe.directory=$safe", "-c", "safe.directory=$safe/.git", "clone", "--quiet", $project, $Target) | Out-Null
    Run-Git $Target @("config", "user.name", "replay"); Run-Git $Target @("config", "user.email", "replay@invalid"); Run-Git $Target @("config", "core.autocrlf", "false")
    $repo = $Target
    $env:OMDC_GODOT = $OMDC.Godot; $env:OMDC_TOOLS = $OMDC.Tools
    if ($Validate) { robocopy "$project\.godot" "$Target\.godot" /E /NFL /NDL /NJH /NJS /NP | Out-Null }   # import cache only (ignored by git)
} else { $repo = $project }
Run-Git $repo @("switch", "-c", $Branch) | Out-Null
Write-Host "branch '$Branch' created in $repo (original HEAD: $((git -C $project rev-parse --short 'HEAD@{0}' 2>$null)))"

function Test-State($id) {
    $log = Join-Path $OMDC.Tools "replay-$id.log"
    switch ($id) {
        "1_migration" {
            robocopy $repo $OMDC.Testbed /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
            $p = Start-Process $OMDC.Godot -ArgumentList @("--headless", "--path", "`"$($OMDC.Testbed)`"", "--import", "--quit") -PassThru -NoNewWindow -RedirectStandardOutput "$log.out" -RedirectStandardError "$log.err"
            if (-not $p.WaitForExit(240000)) { Stop-Process -Id $p.Id -Force; return "FAIL import timeout" }
            $errs = @(Select-String -Path "$log.err", "$log.out" -Pattern "SCRIPT ERROR|Parse Error" -ErrorAction SilentlyContinue | ForEach-Object { $_.Line.Trim() } | Sort-Object -Unique)
            $known = @($errs | Where-Object { $_ -match "VirtualJoystick" })
            if ($errs.Count -eq $known.Count) { return "OK  import: $($errs.Count) parse error(s), all the KNOWN VirtualJoystick one (fixed by commit 3)" } else { return "FAIL unexpected parse errors: $($errs | Select-Object -First 2)" }
        }
        default {
            $o = & "$repo\tools\run_tests.ps1" *>&1 | ForEach-Object { ($_ -replace "\x1b\[[0-9;]*m", "") }
            $sum = ($o | Select-String "Overall Summary:" | Select-Object -Last 1)
            $res = if ($LASTEXITCODE -eq 0 -and $sum) { "OK  gdUnit: " + ($sum.Line -replace "Overall Summary:\s*", "").Trim() } else { return "FAIL gdUnit: $($sum.Line) exit=$LASTEXITCODE" }
            if ($id -eq "2_tooling") { & "$repo\tools\check.ps1" *>&1 | Out-Null; $res += "; check.ps1 " + $(if ($LASTEXITCODE -eq 0) { "OK" } else { "FAIL($LASTEXITCODE)" }) }
            $sc = switch ($id) { "4_defect-A" { @("touch_attack_inputs") } "5_defect-B" { @("health_save_max_low", "health_save_max_high") } default { @() } }
            foreach ($s in $sc) {
                $r = & "$repo\tools\visual\run_scenario.ps1" -Scenario $s -Label "replay-$id" -NoSync:$false *>&1 | ForEach-Object { "$_" }
                $rd = ($r | Where-Object { $_ -like "RUN_DIR=*" } | Select-Object -Last 1)
                if (-not $rd) { return "$res; FAIL scenario $s did not run" }
                $a = node "$repo\tools\visual\compare.mjs" assert $rd.Substring(8) 2>&1
                $res += "; ${s}: " + $(if ($LASTEXITCODE -eq 0) { "expectations MET" } else { "EXPECTATIONS FAILED" })
            }
            $res
        }
    }
}

foreach ($c in $commits) {
    $id = $c.id
    $paths = Paths $id; $patches = Patches $id
    if ($Target) {
        foreach ($p in $paths) { $dst = Join-Path $Target $p; New-Item -ItemType Directory -Force (Split-Path -Parent $dst) | Out-Null; Copy-Item (Join-Path $project $p) $dst -Force }
        if ($paths.Count) { $list = Join-Path $plan "$id.copy.txt"; [IO.File]::WriteAllLines($list, [string[]]$paths); Run-Git $repo @("add", "--pathspec-from-file=$list") | Out-Null }
        foreach ($pt in $patches) { Run-Git $repo @("apply", "--index", "--whitespace=nowarn", $pt) | Out-Null }
    } else {
        if ($paths.Count) { $list = Join-Path $plan "$id.copy.txt"; [IO.File]::WriteAllLines($list, [string[]]$paths); Run-Git $repo @("add", "--pathspec-from-file=$list") | Out-Null }
        foreach ($pt in $patches) { Run-Git $repo @("apply", "--cached", "--whitespace=nowarn", $pt) | Out-Null }
    }
    $staged = @(git -C $repo diff --cached --name-only).Count
    Run-Git $repo @("commit", "--quiet", "-m", ($c.msg + $trailer)) | Out-Null
    $h = (git -C $repo rev-parse --short HEAD).Trim()
    Write-Host ("[{0}] {1}  {2} file(s)  {3}" -f $id, $h, $staged, ($c.msg -split "`n")[0])
    if ($Target -and $Validate) { Write-Host ("      validation: " + (Test-State $id)) }
}

if ($Target) {
    # the committed tree must equal the working tree for every file that belongs to a commit
    $committed = @(git -C $repo ls-files)
    $bad = @($committed | Where-Object { $f = Join-Path $project $_; -not (Test-Path $f) -or ((Get-FileHash $f).Hash -ne (Get-FileHash (Join-Path $repo $_)).Hash -and -not (($_ -eq "project.godot") -or ($_ -eq "player/player.gd"))) })
    Write-Host ("final tree vs working tree: {0} committed file(s) differ (project.godot/player.gd are compared by hunk patches)" -f $bad.Count)
    $bad | Select-Object -First 5 | ForEach-Object { Write-Host "   differs: $_" }
    $left = @(git -C $repo status --porcelain | Where-Object { $_ -notmatch '^\?\? \.godot/' })
    Write-Host ("scratch clone clean after the last commit: " + ($left.Count -eq 0))
}
Remove-Item $plan -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "No push was performed."
