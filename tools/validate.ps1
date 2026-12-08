<#
.SYNOPSIS
  Central validation orchestrator (V2.2 methodology: rigour proportional to the risk of the change).
.DESCRIPTION
  Reuses check.ps1, run_tests.ps1, visual\run_suite.ps1 and gate.ps1; it adds selection, one-session test runs, a lock,
  expected-count checks and a compact report.
    Quick        (default, development) changed files -> parse/lint/format -> related gdUnit tests in ONE Godot session
                 -> engine errors. Target: ~60 s.
    Integration  (feature done) Quick + related visual scenarios from tests\visual\coverage.json + working-tree integrity.
                 Target: ~5 min.
    Full         (milestones / releases) full gdUnit suite + gate.ps1 (G1-G8, regressions visuais) + integrity. Mutation
                 testing is selected by criticality and run by hand (docs\ai-dev-environment\validation.md); never automatic.
  Exit codes: 0 = passed | 1 = functional failure (a test/check failed) | 2 = infrastructure failure (timeout, tests did
  not run, count mismatch, Godot crash) | 3 = another validation is running (same testbed).
  Not-run steps are reported as NOT RUN, never as passed.
.PARAMETER Mode       Quick | Integration | Full
.PARAMETER BaseRef    Also consider the files committed since this ref (default: only the working tree vs HEAD).
.PARAMETER Tests      Force these test files (res:// or tests/ paths) instead of the automatic selection.
.PARAMETER AllowedPaths  Full only: forwarded to gate.ps1 -AllowedPaths.
.PARAMETER TimeoutSec Per Godot invocation (default 300).
#>
param(
    [ValidateSet("Quick", "Integration", "Full")][string]$Mode = "Quick",
    [string]$BaseRef = "",
    [string[]]$Tests = @(),
    [string[]]$AllowedPaths = @(),
    [switch]$NoCheck,   # skip parse/lint/format (e.g. new-card.ps1: the change is data, no script changed because of it)
    [int]$TimeoutSec = 300
)
$ErrorActionPreference = "Continue"
$project = Split-Path -Parent $PSScriptRoot
Set-Location $project
. "$PSScriptRoot\lib\config.ps1"
$sw = [Diagnostics.Stopwatch]::StartNew()
$report = New-Object System.Collections.Generic.List[string]
$worst = 0   # 0 ok, 1 functional, 2 infra
function Note([string]$s) { $report.Add($s); Write-Host $s }
function Raise([int]$c) { if ($c -gt $script:worst) { $script:worst = $c } }
$lap = [Diagnostics.Stopwatch]::StartNew()
function Step([string]$name, [string]$status, [string]$detail = "") {
    Note ("[{0,-11}] {1,-8} {2} ({3:N0} s)" -f $name, $status, $detail, $lap.Elapsed.TotalSeconds)
    $lap.Restart()
}

# ---- lock: one validation per testbed at a time (concurrent runs corrupted results in the past) ----
$lock = Join-Path $OMDC.Tools "validate.lock"
if (Test-Path $lock) {
    $other = [int](Get-Content $lock -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($other -and (Get-Process -Id $other -ErrorAction SilentlyContinue)) {
        Write-Host "[validate] another validation is running (PID $other): wait for it. exit 3"
        exit 3
    }
}
Set-Content -Path $lock -Value $PID
try {
    # ---- changed files (working tree vs HEAD, plus committed since BaseRef) ----
    $changed = @(git status --porcelain 2>$null | ForEach-Object { $_.Substring(3).Trim('"') -replace " -> .*", "" })
    if ($BaseRef) { $changed += @(git diff --name-only "$BaseRef" HEAD 2>$null) }
    $changed = @($changed | Where-Object { $_ -and ($_ -notmatch '\.(import|uid)$') } | Sort-Object -Unique)
    $gd = @($changed | Where-Object { $_ -like "*.gd" -and (Test-Path $_) })
    Note ("[validate] mode={0} changed={1} gd={2}" -f $Mode, $changed.Count, $gd.Count)

    if ($Mode -eq "Full") {
        # the gate already runs the whole suite, parse/lint/format, scenarios, build filters and the docs check
        $gateArgs = @()
        if ($BaseRef) { $gateArgs += @("-BaseRef", $BaseRef) }
        if ($AllowedPaths.Count) { $gateArgs += @("-AllowedPaths", ($AllowedPaths -join ",")) }
        & "$PSScriptRoot\gate.ps1" @gateArgs | Tee-Object -Variable gateOut | Out-Null
        $gateOut | Select-Object -Last 25 | ForEach-Object { Write-Host $_ }
        $gateText = ($gateOut -join "`n") -replace "\x1b\[[0-9;]*m", ""
        if ($LASTEXITCODE -eq 0) { Step "full gate" "PASS" } else { Step "full gate" "FAIL" "(see the lines above; baselines pending human approval fail G5/G6 on purpose)"; Raise 1 }
        Step "mutation" "NOT RUN" "selected by criticality, manual (docs/ai-dev-environment/validation.md)"
    }
    else {
        # ---- 1. parse / lint / format of the changed scripts ----
        if ($NoCheck) { Step "check" "SKIP" "-NoCheck requested" }
        elseif ($gd.Count) {
            & "$PSScriptRoot\check.ps1" -Files $gd | ForEach-Object { Write-Host $_ }
            if ($LASTEXITCODE -eq 0) { Step "check" "PASS" "$($gd.Count) script(s)" } else { Step "check" "FAIL" "parse/lint/format"; Raise 1 }
        } else { Step "check" "SKIP" "no .gd changed" }

        # ---- 2. related tests: changed tests + tests that mention a changed script (file name or class_name) ----
        $selected = @()
        if ($Tests.Count) { $selected = @($Tests | ForEach-Object { $_ -replace "^res://", "" -replace "^(?!tests/)", "tests/" }) }
        else {
            $allTests = @(Get-ChildItem tests -Filter "test_*.gd" -File | ForEach-Object { "tests/" + $_.Name })
            $selected += @($changed | Where-Object { $_ -like "tests/test_*.gd" -and (Test-Path $_) })
            $tokens = @()
            foreach ($f in $gd | Where-Object { $_ -notlike "tests/*" }) {
                $tokens += [IO.Path]::GetFileNameWithoutExtension($f)
                $cn = Select-String -Path $f -Pattern '^class_name\s+(\w+)' | Select-Object -First 1
                if ($cn) { $tokens += $cn.Matches[0].Groups[1].Value }
            }
            $tokens = @($tokens | Sort-Object -Unique)
            foreach ($t in $allTests) {
                if ($selected -contains $t) { continue }
                $text = Get-Content $t -Raw
                foreach ($tok in $tokens) { if ($text -match "(?<![A-Za-z_])$([regex]::Escape($tok))(?![A-Za-z_])") { $selected += $t; break } }
            }
            $selected = @($selected | Sort-Object -Unique)
        }
        $expected = 0
        foreach ($t in $selected) { $expected += @(Select-String -Path $t -Pattern '^func test_' ).Count }
        if (-not $selected.Count) { Step "tests" "NOT RUN" "no test relates to the changed files (pass -Tests to force)" }
        else {
            $paths = ($selected | ForEach-Object { "res://$_" }) -join ","
            Write-Host "[validate] $($selected.Count) suite(s), $expected test(s) expected, one Godot session"
            & "$PSScriptRoot\run_tests.ps1" -Path $paths -TimeoutSec $TimeoutSec | Out-Null
            $code = $LASTEXITCODE
            $log = (Get-Content (Join-Path $OMDC.Testbed "last-run.log") -Raw -ErrorAction SilentlyContinue) -replace "\x1b\[[0-9;]*m", ""
            $m = [regex]::Match($log, "Overall Summary: (\d+) test cases \| (\d+) errors \| (\d+) failures")
            if ($code -eq 124 -or -not $m.Success) { Step "tests" "INFRA" "no summary / timeout (code $code): not a verdict on the code"; Raise 2 }
            else {
                $ran = [int]$m.Groups[1].Value; $errs = [int]$m.Groups[2].Value; $fails = [int]$m.Groups[3].Value
                $bad = @([regex]::Matches($log, "> (test_\w+) (?:FAILED|ERROR)") | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
                if ($ran -ne $expected) { Step "tests" "INFRA" "ran $ran, expected $expected (a suite did not load?)"; Raise 2 }
                elseif ($errs + $fails -gt 0) { Step "tests" "FAIL" "$ran ran, $fails failures, $errs errors: $($bad -join ', ')"; Raise 1 }
                else { Step "tests" "PASS" "$ran/$expected in $($selected.Count) suite(s)" }
            }
        }
        # engine errors in the Godot log of that run
        $err = Join-Path $OMDC.Testbed "last-run.log.err"
        if (Test-Path $err) {
            $n = @(Select-String -Path $err -Pattern "SCRIPT ERROR|Parse Error" -ErrorAction SilentlyContinue).Count
            if ($n) { Step "engine" "FAIL" "$n script/parse error line(s) in last-run.log.err"; Raise 1 } else { Step "engine" "PASS" "no script/parse errors" }
        }

        # ---- 3. Integration: related scenarios + tree integrity ----
        if ($Mode -eq "Integration") {
            $cov = Get-Content "tests\visual\coverage.json" -Raw | ConvertFrom-Json
            $scn = @()
            foreach ($rule in $cov.rules) {
                $g = ($rule.glob -replace "\*\*", "<DS>" -replace "\*", "[^/]*" -replace "<DS>", ".*" -replace "\?", ".")
                if ($changed | Where-Object { $_ -match "^$g$" }) { $scn += $rule.scenarios }
            }
            $scn = @($scn | Where-Object { $_ -and $_ -ne "*" } | Sort-Object -Unique | Where-Object { Test-Path "tests\visual\scenarios\$_.json" })
            if ($scn.Count) {
                Write-Host "[validate] $($scn.Count) scenario(s): $($scn -join ' ')"
                & "$PSScriptRoot\visual\run_suite.ps1" -Only $scn | ForEach-Object { Write-Host $_ }
                $sc = $LASTEXITCODE
                if ($sc -eq 0) { Step "scenarios" "PASS" "$($scn.Count)" }
                else { Step "scenarios" "FAIL" "exit $sc (a missing baseline or approved-diff is expected for NEW scenarios: read the summary)"; Raise 1 }
            } else { Step "scenarios" "SKIP" "no scenario maps to the changed files" }
            $dirty = @(git status --porcelain | Where-Object { $_ -notmatch '^\?\?' })
            Step "integrity" "INFO" "$($dirty.Count) tracked file(s) modified in the working tree: $(($dirty | ForEach-Object { $_.Substring(3) }) -join ', ')"
            $marks = @(git grep -n -E "MUTATION|F[0-9]{2}_MUT" -- "*.gd" 2>$null)
            if ($marks.Count) { Step "integrity" "FAIL" "mutation markers found"; Raise 1 }
        }
    }
}
finally {
    Remove-Item $lock -Force -ErrorAction SilentlyContinue
}
$verdict = @("PASSED", "FAILED (functional)", "NOT CONCLUSIVE (infrastructure)")[$worst]
Note ("[validate] {0}: {1} in {2:N0} s" -f $Mode, $verdict, $sw.Elapsed.TotalSeconds)
Set-Content -Path (Join-Path $OMDC.Tools "validate-last.txt") -Value $report -Encoding utf8
exit $worst
