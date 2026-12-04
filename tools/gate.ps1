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
    G5 behaviour    the scenarios mapped to the changed files (tests\visual\coverage.json) PASS against their
                    baselines: game STATE exact, pixels by hash/SSIM, no new engine errors. A changed gameplay
                    file with no mapped scenario FAILS (write a scenario first).
    G6 visual       graphics files changed -> the FULL suite must pass and its HTML reports are listed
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
    $reports = Get-ChildItem $OMDC.Runs -Recurse -Filter report.html -ErrorAction SilentlyContinue | Where-Object { $_.FullName -match "suite-" } | Sort-Object LastWriteTime -Descending | Select-Object -First $allScen.Count
    $g5 = $results | Where-Object { $_.Gate -eq "G5 behaviour" } | Select-Object -Last 1
    if ($g5 -and $g5.Status -eq "PASS") { Add-Result "G6 visual" "PASS" "graphics changed ($($graphics.Count) file(s)); full suite passed; evidence: $($reports.Count) HTML report(s) under omdc-runs\*\suite-*\compare" }
    else { Add-Result "G6 visual" "FAIL" "graphics changed but the visual suite did not pass; review the reports, and if the change is intended: run_suite.ps1 -Approve" }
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
