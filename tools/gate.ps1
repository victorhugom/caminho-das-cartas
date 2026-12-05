<#
.SYNOPSIS  Objective "definition of done" for a development task. Exit 0 only if every applicable gate passes.
.DESCRIPTION
  Workflow:
    1. BEFORE starting a task:   .\tools\gate.ps1 -Snapshot
       (records the hash of every file that is already dirty, so pre-existing changes are not blamed on the task)
    2. do the work
    3. WHEN you think you are done:  .\tools\gate.ps1 -AllowedPaths "player/**","tests/**","docs/**"
  Gates (a gate that does not apply is SKIPped with the reason; nothing is silently skipped):
    G1 scope        every file changed since the snapshot (and, with -BaseRef <commit>, since that commit) matches -AllowedPaths
    G2 static       gdparse (all scripts) + gdlint/gdformat on changed scripts            (tools\check.ps1)
    G3 tests        gdUnit4 suite, headless, isolated copy                                (tools\run_tests.ps1)
    G4 parse        no parse/compile errors in the import and test logs of the isolated copy
    G5 behaviour    the scenarios mapped to the changed files (tests\visual\coverage.json) are judged by their policy:
                    baseline REQUIRED (default): baseline PASS = game STATE exact, pixels by hash/SSIM, no new engine errors;
                    expectations_only / baseline_deferred (coverage.json scenario_policy, each with a documented reason):
                    every explicit expectation met + no unexpected engine error/warning (deferred = pending, listed).
                    An unclassified scenario without baseline FAILS; an existing baseline is always compared. A changed
                    gameplay file with no mapped scenario FAILS (write a scenario first).
    G6 visual       graphics files changed -> own criteria (NOT 'G5 passed'): the FULL suite ran, EVERY approved baseline
                    on disk was compared and passed, nothing unclassified, policy valid, HTML reports listed
                    (an intended visual change needs a human review + run_suite -Approve)
    G7 export       dev-only files (gdUnit4, godot_mcp, tests, tools, docs...) are NOT in the packaged build
    G8 limitations  behaviour/graphics changed -> a docs\** file must be part of the change
  "Scene loaded" or "exit code 0" alone never passes a mechanic: G5 asserts game state and logs.
#>
param(
    [switch]$Snapshot,
    [string[]]$AllowedPaths = @(),
    [string[]]$Scenarios = @(),
    [switch]$StrictHash,
    [switch]$SkipExport,
    [switch]$ScopeOnly,
    [string]$GateDir = "",
    [string]$BaseRef = ""
)
$ErrorActionPreference = "Continue"
$here = $PSScriptRoot
. "$PSScriptRoot\lib\config.ps1"
if (-not $GateDir) { $GateDir = $OMDC.Gate }

$project = Split-Path -Parent $here
Set-Location $project
New-Item -ItemType Directory -Force $GateDir | Out-Null
$snapFile = Join-Path $GateDir "snapshot.json"

function Get-DirtyMap {
    $map = @{}
    foreach ($line in (git status --porcelain=v1 -uall)) {
        if ($line.Length -lt 4) { continue }
        $path = $line.Substring(3).Trim('"')
        if ($path -like "* -> *") { $path = ($path -split " -> ")[-1] }
        if ($path -match '^(\.godot/|.*\.tmp$)') { continue }
        $full = Join-Path $project $path
        $map[$path] = if (Test-Path $full -PathType Leaf) { (Get-FileHash $full -Algorithm SHA256).Hash } else { "<deleted>" }
    }
    $map
}
function ConvertTo-Regex([string]$glob) {
    $r = [regex]::Escape($glob.Replace("\", "/")) -replace '\\\*\\\*/', '(.*/)?' -replace '\\\*\\\*', '.*' -replace '\\\*', '[^/]*' -replace '\\\?', '.'
    "^$r$"
}
function Test-Glob([string]$path, [string[]]$globs) { foreach ($g in $globs) { if ($path.Replace("\", "/") -match (ConvertTo-Regex $g)) { return $true } }; $false }

if ($Snapshot) {
    $m = Get-DirtyMap
    @{ taken = (Get-Date).ToString("o"); head = (git rev-parse HEAD); files = $m } | ConvertTo-Json -Depth 4 | Set-Content $snapFile -Encoding utf8
    Write-Host "[gate] snapshot recorded: $($m.Count) already-dirty files -> $snapFile"
    exit 0
}
if (-not (Test-Path $snapFile)) { Write-Host "[gate] no snapshot: run '.\tools\gate.ps1 -Snapshot' BEFORE the task"; exit 2 }
if ($AllowedPaths.Count -eq 0) { Write-Host "[gate] -AllowedPaths is required (globs the task may change)"; exit 2 }

$snap = Get-Content $snapFile -Raw | ConvertFrom-Json
$before = @{}; $snap.files.PSObject.Properties | ForEach-Object { $before[$_.Name] = $_.Value }
$now = Get-DirtyMap
$changed = @()
foreach ($k in $now.Keys) { if (-not $before.ContainsKey($k) -or $before[$k] -ne $now[$k]) { $changed += $k } }
foreach ($k in $before.Keys) { if (-not $now.ContainsKey($k)) { $changed += $k } }   # reverted/removed since the snapshot
# -BaseRef <commit>: the work is committed as it goes, so the working tree alone says nothing about it. Every file that
# differs between <commit> and HEAD counts as changed too (the snapshot keeps covering only the uncommitted rest).
if ($BaseRef) {
    git rev-parse --verify --quiet "$BaseRef^{commit}" *> $null
    if ($LASTEXITCODE -ne 0) { Write-Host "[gate] -BaseRef '$BaseRef' is not a commit"; exit 2 }
    $changed += @(git diff --name-only "$BaseRef" HEAD) | Where-Object { $_ -and $_ -notmatch '^(\.godot/|.*\.tmp$)' }
}
$changed = @($changed | Sort-Object -Unique)

$cov = Get-Content (Join-Path $project "tests\visual\coverage.json") -Raw | ConvertFrom-Json
$results = New-Object System.Collections.ArrayList
function Add-Result($gate, $status, $detail) { [void]$results.Add([pscustomobject]@{ Gate = $gate; Status = $status; Detail = $detail }); Write-Host ("[{0}] {1,-5} {2}" -f $gate, $status, $detail) }

Write-Host "[gate] $($changed.Count) file(s) changed since snapshot ($($snap.taken))"
$changed | ForEach-Object { Write-Host "         $_" }

# ---- G1 scope ----------------------------------------------------------------------------------
$outside = @($changed | Where-Object { -not (Test-Glob $_ $AllowedPaths) })
if ($outside.Count) { Add-Result "G1 scope" "FAIL" ("outside allowed paths: " + (($outside | Select-Object -First 8) -join ", ")) }
else { Add-Result "G1 scope" "PASS" "all $($changed.Count) changes are inside: $($AllowedPaths -join ', ')" }

if ($ScopeOnly) {   # quick pre-check while working: only the scope gate
    if ($outside.Count) { Write-Host "`n[gate] scope violated"; exit 1 } else { Write-Host "`n[gate] scope ok (other gates not run: -ScopeOnly)"; exit 0 }
}
$nonBehav = @($cov.non_behavioural)
$behavioural = @($changed | Where-Object { -not (Test-Glob $_ $nonBehav) })
$graphicsExt = @($cov.graphics_extensions)
$graphics = @($behavioural | Where-Object { $ext = [IO.Path]::GetExtension($_).ToLower(); $graphicsExt -contains $ext })

# ---- G2 static ---------------------------------------------------------------------------------
$o = & "$here\check.ps1" *>&1 | ForEach-Object { "$_" }
if ($LASTEXITCODE -eq 0) { Add-Result "G2 static" "PASS" ($o | Where-Object { $_ -match "no problems|\[check\] OK" } | Select-Object -Last 1) }
else { Add-Result "G2 static" "FAIL" ("check.ps1 failed: " + (($o | Select-Object -Last 3) -join " | ")) }

# ---- G3 tests + G4 parse -------------------------------------------------------------------------
$o = & "$here\run_tests.ps1" *>&1 | ForEach-Object { ($_ -replace "\x1b\[[0-9;]*m", "") }
$code = $LASTEXITCODE
$sum = ($o | Select-String "Overall Summary:" | Select-Object -Last 1)
$cases = if ($sum -and $sum.Line -match "(\d+) test cases") { [int]$Matches[1] } else { 0 }
$bad = if ($sum -and $sum.Line -match "(\d+) errors \| (\d+) failures") { [int]$Matches[1] + [int]$Matches[2] } else { -1 }
if ($code -eq 0 -and $cases -gt 0 -and $bad -eq 0) { Add-Result "G3 tests" "PASS" "$cases gdUnit4 test cases, 0 errors/failures" }
else { Add-Result "G3 tests" "FAIL" "exit=$code cases=$cases :: $(($o | Select-String 'FAILED|Statistics' | Select-Object -First 3) -join ' | ')" }
# infrastructure tests: the scenario policy (tools/visual/policy.mjs) is part of the gates, so it is tested too
$o = node --test --test-reporter=tap "$here\visual\test_policy.mjs" *>&1 | ForEach-Object { "$_" }
$npass = ($o | Select-String "^# pass (\d+)" | Select-Object -Last 1); $nfail = ($o | Select-String "^# fail (\d+)" | Select-Object -Last 1)
if ($LASTEXITCODE -eq 0 -and $npass -and $nfail -and $nfail.Matches[0].Groups[1].Value -eq "0") { Add-Result "G3 infra" "PASS" "$($npass.Matches[0].Groups[1].Value) node tests of the validation infrastructure, 0 failures" }
else { Add-Result "G3 infra" "FAIL" "node --test tools/visual/test_policy.mjs failed :: $(($o | Select-String 'not ok|# fail' | Select-Object -First 3) -join ' | ')" }
# M2 recolor tool (deterministic, non-destructive): its own tests; SKIP (never silently pass) without python/Pillow/package
$py = Get-Command python -ErrorAction SilentlyContinue
if (-not $py) { Add-Result "G3 recolor" "SKIP" "python not found" }
else {
    $o = & python -B -I -m unittest discover -s "$here\m2_chromatic" -p "test_*.py" 2>&1 | ForEach-Object { "$_" }
    $okLine = ($o | Select-String "^OK" | Select-Object -Last 1); $ran = ($o | Select-String "^Ran (\d+) tests" | Select-Object -Last 1)
    if ($LASTEXITCODE -eq 0 -and $okLine -and ($o | Select-String "skipped") ) { Add-Result "G3 recolor" "SKIP" "palette package not available on this machine: $($ran.Line)" }
    elseif ($LASTEXITCODE -eq 0 -and $okLine) { Add-Result "G3 recolor" "PASS" "$($ran.Line) (recolor tool: deterministic, originals untouched, alpha/size kept, no invented colours)" }
    else { Add-Result "G3 recolor" "FAIL" "recolor tests failed :: $(($o | Select-Object -Last 4) -join ' | ')" }
}
$tb = $OMDC.Testbed
$parse = Get-Content "$tb\import.log.err", "$tb\last-run.log.err", "$tb\import.log", "$tb\last-run.log" -ErrorAction SilentlyContinue | Select-String "SCRIPT ERROR|Parse Error|Compile Error|Failed to load script"
if ($parse) { Add-Result "G4 parse" "FAIL" ("$($parse.Count) parse/compile error line(s), e.g. " + ($parse | Select-Object -First 2 | ForEach-Object { $_.Line.Trim() }) -join " | ") }
else { Add-Result "G4 parse" "PASS" "no parse/compile errors in import + test logs" }

# ---- G5 behaviour / G6 visual ----------------------------------------------------------------------
$need = New-Object System.Collections.Generic.HashSet[string]
$unmapped = @()
foreach ($f in $behavioural) {
    $hit = $false
    foreach ($rule in $cov.rules) { if (Test-Glob $f @($rule.glob)) { $hit = $true; foreach ($s in $rule.scenarios) { [void]$need.Add($s) } } }
    if (-not $hit -and $f -like "*.gd") { $unmapped += $f }
}
foreach ($s in $Scenarios) { [void]$need.Add($s) }
if ($graphics.Count) { [void]$need.Add("*") }
$allScen = @(Get-ChildItem (Join-Path $project "tests\visual\scenarios") -Filter *.json | ForEach-Object { $_.BaseName })
$run = if ($need.Contains("*")) { $allScen } else { @($need | Where-Object { $allScen -contains $_ }) }
if ($unmapped.Count) { Add-Result "G5 behaviour" "FAIL" ("gameplay script(s) with NO scenario coverage: " + ($unmapped -join ", ") + " -> add a scenario + coverage rule") }
elseif ($run.Count -eq 0) { Add-Result "G5 behaviour" "SKIP" "no behaviour-relevant file changed (only tooling/docs/tests)" }
else {
    $flags = @{ Only = $run }; if ($StrictHash) { $flags.StrictHash = $true }
    $o = & "$here\visual\run_suite.ps1" @flags *>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -eq 0) { Add-Result "G5 behaviour" "PASS" "$($run.Count) scenario(s) PASS vs baselines (state exact; no new engine errors): $($run -join ', ')" }
    else { Add-Result "G5 behaviour" "FAIL" (($o | Where-Object { $_ -match "^\s+!|FAIL" } | Select-Object -First 4) -join " | ") }
}
if ($graphics.Count) {
    # G6 has its OWN criteria (it is not "G5 passed"): the FULL suite ran, every approved baseline on disk was compared
    # and passed (none skipped), no scenario is unclassified, the policy file is valid, and the HTML reports exist.
    $sumFile = Join-Path $OMDC.Runs "last-suite-summary.json"
    $pol = & node "$here\visual\policy.mjs" check 2>&1 | ForEach-Object { "$_" }; $polOk = ($LASTEXITCODE -eq 0)
    $nBase = @(Get-ChildItem (Join-Path $project "tests\visual\baselines") -Directory -ErrorAction SilentlyContinue | Where-Object { Test-Path (Join-Path $_.FullName "baseline.json") }).Count
    $reports = @(Get-ChildItem $OMDC.Runs -Recurse -Filter report.html -ErrorAction SilentlyContinue | Where-Object { $_.FullName -match "suite-" } | Sort-Object LastWriteTime -Descending | Select-Object -First $allScen.Count)
    $why = @()
    if (-not (Test-Path $sumFile)) { $why += "no suite summary (the full suite did not run)" }
    else {
        $sm = Get-Content $sumFile -Raw | ConvertFrom-Json
        if (-not $sm.full) { $why += "the suite was not the FULL suite" }
        if ($sm.baseline_fail -gt 0) { $why += "$($sm.baseline_fail) baseline comparison(s) failed" }
        if ($sm.baseline_pass -ne $nBase) { $why += "$($sm.baseline_pass) of $nBase approved baselines passed (every baseline must be compared)" }
        if ($sm.unclassified_no_baseline -gt 0) { $why += "$($sm.unclassified_no_baseline) scenario(s) without baseline and without a documented exception" }
        if ($sm.run_failures -gt 0) { $why += "$($sm.run_failures) scenario run(s) failed" }
    }
    if (-not $polOk) { $why += "scenario policy invalid" }
    if ($reports.Count -lt $nBase) { $why += "only $($reports.Count) HTML report(s) for $nBase baselines" }
    if ($why.Count -eq 0) { Add-Result "G6 visual" "PASS" "graphics changed ($($graphics.Count) file(s)); full suite: $($sm.baseline_pass)/$nBase baselines PASS, $($sm.expectations_only) expectations-only, $(@($sm.deferred).Count) baseline(s) DEFERRED [$(@($sm.deferred) -join ', ')]; $($reports.Count) HTML report(s) under omdc-runs\*\suite-*\compare. Human visual review of graphics without a scenario (dungeon scenes) still applies" }
    else { Add-Result "G6 visual" "FAIL" ("graphics changed but G6 criteria are not met: " + ($why -join "; ") + ". If the change is intended: review the reports, then run_suite.ps1 -Approve") }
} else { Add-Result "G6 visual" "SKIP" "no graphics file changed" }

# ---- G7 export -------------------------------------------------------------------------------------
if ($SkipExport) { Add-Result "G7 export" "SKIP" "-SkipExport" }
else {
    $o = & "$here\check_export.ps1" *>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -eq 0) { Add-Result "G7 export" "PASS" (($o | Where-Object { $_ -match "^PASS|^pck:" }) -join " ; ") }
    else { Add-Result "G7 export" "FAIL" (($o | Where-Object { $_ -match "^LEAK|^FAIL" } | Select-Object -First 3) -join " | ") }
}

# ---- G8 limitations --------------------------------------------------------------------------------
if ($behavioural.Count) {
    if (@($changed | Where-Object { Test-Glob $_ @("docs/**") }).Count) { Add-Result "G8 limitations" "PASS" "a docs/** file is part of the change" }
    else { Add-Result "G8 limitations" "FAIL" "behaviour/graphics changed: document remaining limitations in docs/ (e.g. docs/ai-dev-environment/limitations-and-pending.md)" }
} else { Add-Result "G8 limitations" "SKIP" "no behaviour/graphics change" }

# ---- verdict ---------------------------------------------------------------------------------------
$fail = @($results | Where-Object { $_.Status -eq "FAIL" })
$md = "# Gate report $(Get-Date -Format s)`n`n| Gate | Status | Detail |`n|---|---|---|`n" + (($results | ForEach-Object { "| $($_.Gate) | $($_.Status) | $($_.Detail -replace '\|','/') |" }) -join "`n")
Set-Content (Join-Path $GateDir "last-gate.md") $md -Encoding utf8
if ($fail.Count) { Write-Host "`n[gate] NOT DONE: $($fail.Count) gate(s) failed ($(($fail | ForEach-Object { $_.Gate }) -join ', ')). Report: $GateDir\last-gate.md"; exit 1 }
Write-Host "`n[gate] DONE: all applicable gates passed. Report: $GateDir\last-gate.md"; exit 0
