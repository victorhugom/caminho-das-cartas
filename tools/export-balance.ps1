<#
.SYNOPSIS
  Sprint 12A: exports the real balance data (enemies, encounters, boss, tuning, regions) to tools/balance/data/balance_data.json.
.DESCRIPTION
  Godot itself reads the resources (headless, in the throw-away testbed copy), so the simulator consumes the same data as the
  game and never regex-parses scripts. Experimental cards are included and flagged. Re-run after any card change; the
  gdUnit suite fails when the committed file is stale. Exit: 0 ok | 1 catalog invalid | 2 infrastructure | 3 busy.
.PARAMETER Out  Destination (default tools\balance\data\catalog.json).
#>
param([string]$Out = "", [int]$TimeoutSec = 240)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
Set-Location $project
. "$PSScriptRoot\lib\config.ps1"
. "$PSScriptRoot\lib\isolation.ps1"
$null = Enter-IsolatedUserData -Name "diag-balance"   # automated run: never the player's real user data
. "$PSScriptRoot\lib\godot_import.ps1"
function Fail([string]$msg, [int]$code = 1) { Write-Host "[export-balance] $msg"; exit $code }
if (-not $Out) { $Out = Join-Path $project "tools\balance\data\catalog.json" }
$lock = Join-Path $OMDC.Tools "validate.lock"
if (Test-Path $lock) {
    $other = [int](Get-Content $lock -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($other -and (Get-Process -Id $other -ErrorAction SilentlyContinue)) { Fail "another validation is running (PID $other): wait for it" 3 }
}
Set-Content -Path $lock -Value $PID
try {
    $tb = $OMDC.Testbed
    if ($tb -notmatch "testbed") { Fail "refusing to mirror into '$tb'" 2 }
    robocopy $project $tb /MIR /XD ".git" "reports" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { Fail "robocopy failed ($LASTEXITCODE)" 2 }
    Invoke-GodotImport -Godot $OMDC.Godot -Project $tb -StdoutLog "$tb\import.log" -StderrLog "$tb\import.log.err" -TimeoutSec $TimeoutSec | Out-Null
    $made = Join-Path $tb "balance_export.json"
    Remove-Item $made -Force -ErrorAction SilentlyContinue
    $log = Join-Path $tb "export-balance.log"
    $p = Start-Process -FilePath $OMDC.Godot -ArgumentList @("--headless", "--path", "`"$tb`"", "-s", "res://tools/export_balance.gd", "--", "--out", "`"$made`"") `
        -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; Fail "godot timed out" 2 }
    $p.WaitForExit()
    $lines = @(Get-Content $log -ErrorAction SilentlyContinue)
    $errs = @($lines | Where-Object { $_ -like "BALANCE_ERROR*" })
    if ($errs.Count) { $errs | ForEach-Object { Write-Host "[export-balance] $_" }; exit 1 }
    if (-not ($lines | Where-Object { $_ -like "BALANCE_OK*" }) -or -not (Test-Path $made)) { Fail "no result from Godot (see $log and $log.err)" 2 }
    New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
    Copy-Item $made $Out -Force
    Write-Host "[export-balance] $(($lines | Where-Object { $_ -like "BALANCE_OK*" })) export -> $Out"
}
finally { Remove-Item $lock -Force -ErrorAction SilentlyContinue }
