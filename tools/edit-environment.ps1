<#
.SYNOPSIS
  Creates, duplicates, edits or shows an environment profile (environment/profiles/<id>.tres) through Godot's ResourceSaver (Sprint 08).
.DESCRIPTION
  .\tools\edit-environment.ps1 -Id 07_nova -From 03_descoberta -Json '{"set":{"fog_strength":0.5,"light_color":"#88aaff","corruption":0.4}}'
  .\tools\edit-environment.ps1 -Id 05_corrupcao -Show
  .\tools\edit-environment.ps1 -Config perfis.json     (object or list of {"id","from","set"})
  Fields: see environment/environment_profile.gd and docs/environment-profiles.md. Validates before writing; the .tres is
  never edited as text. Compare it in the game with: .\tools\playtest.ps1 -Fresh -Environment
#>
param(
    [string]$Id = "",
    [string]$From = "",
    [string]$Json = "",
    [string]$Config = "",
    [switch]$Show,
    [int]$TimeoutSec = 240
)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
Set-Location $project
. "$PSScriptRoot\lib\config.ps1"
. "$PSScriptRoot\lib\godot_import.ps1"
function Fail([string]$msg, [int]$code = 1) { Write-Host "[edit-environment] $msg"; exit $code }
if (-not $Show -and -not $Config -and -not $Json -and -not $From) { Fail "nothing to do: give -Show, -Config, -Json or -From" }
if ($Id -and $Id -notmatch '^[a-z0-9][a-z0-9_]{1,40}$') { Fail "invalid id '$Id' (lower_snake_case)" }

$specFile = Join-Path $OMDC.Tools "edit-environment.json"
if (-not $Show) {
    if ($Config) { if (-not (Test-Path $Config)) { Fail "config not found: $Config" }; $raw = Get-Content $Config -Raw -Encoding UTF8 }
    else {
        if (-not $Id) { Fail "-Id is required" }
        $obj = @{ id = $Id }
        if ($From) { $obj["from"] = $From }
        if ($Json) { $set = ($Json | ConvertFrom-Json); if ($set.set) { $obj["set"] = $set.set } else { $obj["set"] = $set } }
        $raw = $obj | ConvertTo-Json -Depth 8
    }
}
$lock = Join-Path $OMDC.Tools "validate.lock"
if (Test-Path $lock) {
    $other = [int](Get-Content $lock -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($other -and (Get-Process -Id $other -ErrorAction SilentlyContinue)) { Fail "another validation is running (PID $other): wait for it" 3 }
}
Set-Content -Path $lock -Value $PID
try {
    $testbed = $OMDC.Testbed
    if ($testbed -notmatch "testbed") { Fail "refusing to mirror into '$testbed'" 2 }
    robocopy $project $testbed /MIR /XD ".git" "reports" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { Fail "robocopy failed ($LASTEXITCODE)" 2 }
    $imp = Invoke-GodotImport -Godot $OMDC.Godot -Project $testbed -StdoutLog (Join-Path $testbed "import.log") -StderrLog (Join-Path $testbed "import.log.err") -TimeoutSec $TimeoutSec
    if ($imp -eq 124) { Fail "import timed out" 2 }
    $log = Join-Path $testbed "edit-environment.log"
    $gargs = @("--headless", "--path", "`"$testbed`"", "-s", "res://tools/edit_environment.gd", "--")
    if ($Show) { $gargs += @("--show", $Id) } else {
        $raw | Set-Content -Path $specFile -Encoding UTF8
        $gargs += @("--config", "`"$specFile`"")
    }
    $p = Start-Process -FilePath $OMDC.Godot -ArgumentList $gargs -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; Fail "godot timed out" 2 }
    $p.WaitForExit()
    $out = @(Get-Content $log -ErrorAction SilentlyContinue)
    $errs = @($out | Where-Object { $_ -like "EDITENV_ERROR*" })
    if ($errs.Count) { Write-Host "[edit-environment] problems:"; $errs | ForEach-Object { Write-Host "  - $($_.Substring(14))" }; exit 1 }
    if ($Show) {
        $shown = @($out | Where-Object { $_ -like "EDITENV_SHOW*" })
        if (-not $shown.Count) { Fail "no result from Godot (see $log): infrastructure failure" 2 }
        ($shown[0].Substring(13) | ConvertFrom-Json | ConvertTo-Json -Depth 4)
        exit 0
    }
    $done = @($out | Where-Object { $_ -like "EDITENV_OK*" } | ForEach-Object { $_.Substring(11) })
    if (-not $done.Count) { Fail "no result from Godot (see $log and $log.err): infrastructure failure" 2 }
    $out | Where-Object { $_ -like "EDITENV_CHANGE*" } | ForEach-Object { Write-Host ("  " + $_.Substring(15)) }
    foreach ($name in $done) {
        $made = Join-Path $testbed "environment\profiles\$name.tres"
        if (-not (Test-Path $made)) { Fail "Godot reported success but $made is missing" 2 }
        Copy-Item $made (Join-Path $project "environment\profiles\$name.tres") -Force
        Write-Host "[edit-environment] wrote environment/profiles/$name.tres"
    }
}
finally { Remove-Item $lock -Force -ErrorAction SilentlyContinue }
Write-Host "[edit-environment] compare in the game: .\tools\playtest.ps1 -Fresh -Environment"
