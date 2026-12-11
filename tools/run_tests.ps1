<#
.SYNOPSIS
  Runs the gdUnit4 suite headless against a throw-away COPY of the project.
.DESCRIPTION
  The live project (and its .godot cache) is never touched: the project is mirrored to a
  scratch "testbed" outside the repo, imported there, and tested there. Safe to run while the
  editor is open. Every Godot invocation has a hard timeout so a hang can never run away.
  Exit code 0 = all tests passed; 124 = timeout; other = gdUnit4/Godot failure.
.PARAMETER Path       Test folder/file(s), res:// style, comma-separated for several in ONE Godot session (default res://tests)
.PARAMETER Testbed    Scratch directory (must contain "testbed" in its name)
.PARAMETER Godot      Godot executable (default: Steam install)
.PARAMETER TimeoutSec Per-invocation timeout (default 300)
#>
param(
    [string]$Path = "res://tests",   # "res://tests/a.gd,res://tests/b.gd" = one session, one import
    [string]$Testbed = "",
    [string]$Godot = "",
    [int]$TimeoutSec = 300
)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\lib\config.ps1"
. "$PSScriptRoot\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "tests"   # automated run: never the player's real user data
if (-not $Testbed) { $Testbed = $OMDC.Testbed }
if (-not $Godot) { $Godot = $OMDC.Godot }


if ($Testbed -notmatch "testbed") { throw "Refusing to mirror into '$Testbed': name must contain 'testbed'." }
if (-not (Test-Path $Godot)) { throw "Godot executable not found: $Godot" }

function Invoke-Godot([string[]]$GodotArgs, [string]$LogName) {
    $log = Join-Path $Testbed $LogName
    $p = Start-Process -FilePath $Godot -ArgumentList $GodotArgs -NoNewWindow -PassThru `
        -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    if (-not $p.WaitForExit($TimeoutSec * 1000)) {
        Stop-Process -Id $p.Id -Force
        Write-Host "[run_tests] TIMEOUT after $TimeoutSec s ($LogName)"
        return 124
    }
    $p.WaitForExit()   # parameterless call flushes the process so ExitCode is populated
    return [int]$p.ExitCode
}

# 1. Mirror project -> testbed (robocopy exit codes < 8 are success). .git is not needed.
robocopy $project $Testbed /MIR /XD ".git" "reports" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE)" }

# 2. Import inside the testbed (fills its own .godot cache only; rebuilds the class cache).
. "$PSScriptRoot\lib\godot_import.ps1"
$importCode = Invoke-GodotImport -Godot $Godot -Project $Testbed -StdoutLog (Join-Path $Testbed "import.log") `
    -StderrLog (Join-Path $Testbed "import.log.err") -TimeoutSec $TimeoutSec
if ($importCode -eq 124) { Write-Host "[run_tests] import failed (code $importCode), see import.log"; exit $importCode }

# 3. Run gdUnit4 headless. -c = continue after first failure, -rd = report directory.
$reports = Join-Path $Testbed "reports"
$code = Invoke-Godot (@("--headless", "--path", "`"$Testbed`"", "-s", "res://addons/gdUnit4/bin/GdUnitCmdTool.gd",
    "--ignoreHeadlessMode", "-c") + @($Path -split "," | Where-Object { $_ } | ForEach-Object { "-a"; $_.Trim() }) + @("-rd", "`"$reports`"")) "last-run.log"

Get-Content (Join-Path $Testbed "last-run.log") -Tail 60

# The process exit code is NOT trustworthy here (observed: gdUnit printed "Exit code: 100" and 22 errors /
# 46 failures while the process reported 0). The authoritative result is what gdUnit itself printed.
$log = (Get-Content (Join-Path $Testbed "last-run.log") -Raw) -replace "\x1b\[[0-9;]*m", ""
if ($code -eq 0) {
    if ($log -match "Exit code: (\d+)" -and [int]$Matches[1] -ne 0) { $code = [int]$Matches[1] }
    elseif ($log -match "(\d+) test cases \| (\d+) errors \| (\d+) failures" -and (([int]$Matches[2] + [int]$Matches[3]) -gt 0)) { $code = 100 }
    elseif ($log -notmatch "Overall Summary") { $code = 2 }   # no summary at all: the suite did not run
}
Write-Host "`n[run_tests] exit code: $code  (logs: $Testbed\last-run.log, reports: $reports)"
exit $code
