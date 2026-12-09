<#
.SYNOPSIS
  Creates, duplicates, edits, lists or shows an enemy variant (enemies/defs/<id>.tres) through Godot's ResourceSaver (Sprint 09A).
.DESCRIPTION
  .\tools\edit-enemy.ps1 -List
  .\tools\edit-enemy.ps1 -Id eye_t2 -Show
  .\tools\edit-enemy.ps1 -Id eye_t4 -From eye_t2 -Json '{"set":{"max_health":7,"projectile_count":2,"homing_turn_degrees":70}}'
  .\tools\edit-enemy.ps1 -Config variants.json     (object or list of {"id","from","set"})
  Fields: see enemies/enemy_definition.gd and docs/enemy-variants.md. Validates before writing; the .tres is never edited
  as text. attack_behavior = STRAIGHT | HOMING | MELEE. Textures as "res://...png", colors as "#rrggbb".
  Compare in the game with: .\tools\playtest.ps1 -Fresh -Enemy
#>
param(
    [string]$Id = "",
    [string]$From = "",
    [string]$Json = "",
    [string]$Config = "",
    [switch]$Show,
    [switch]$List,
    [int]$TimeoutSec = 240
)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
Set-Location $project
. "$PSScriptRoot\lib\config.ps1"
. "$PSScriptRoot\lib\godot_import.ps1"
function Fail([string]$msg, [int]$code = 1) { Write-Host "[edit-enemy] $msg"; exit $code }
if (-not $Show -and -not $List -and -not $Config -and -not $Json -and -not $From) { Fail "nothing to do: give -List, -Show, -Config, -Json or -From" }
if ($Id -and $Id -notmatch '^[a-z0-9][a-z0-9_]{1,40}$') { Fail "invalid id '$Id' (lower_snake_case)" }

$specFile = Join-Path $OMDC.Tools "edit-enemy.json"
if (-not $Show -and -not $List) {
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
    $log = Join-Path $testbed "edit-enemy.log"
    $gargs = @("--headless", "--path", "`"$testbed`"", "-s", "res://tools/edit_enemy.gd", "--")
    if ($List) { $gargs += @("--list") } elseif ($Show) { $gargs += @("--show", $Id) } else {
        $raw | Set-Content -Path $specFile -Encoding UTF8
        $gargs += @("--config", "`"$specFile`"")
    }
    $p = Start-Process -FilePath $OMDC.Godot -ArgumentList $gargs -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; Fail "godot timed out" 2 }
    $p.WaitForExit()
    $out = @(Get-Content $log -ErrorAction SilentlyContinue)
    $errs = @($out | Where-Object { $_ -like "ENEMY_ERROR*" })
    if ($errs.Count) { Write-Host "[edit-enemy] problems:"; $errs | ForEach-Object { Write-Host "  - $($_.Substring(12))" }; exit 1 }
    if ($List) {
        $out | Where-Object { $_ -like "ENEMY_LIST*" } | ForEach-Object { $_.Substring(11) }
        exit 0
    }
    if ($Show) {
        $shown = @($out | Where-Object { $_ -like "ENEMY_SHOW*" })
        if (-not $shown.Count) { Fail "no result from Godot (see $log): infrastructure failure" 2 }
        ($shown[0].Substring(11) | ConvertFrom-Json | ConvertTo-Json -Depth 4)
        exit 0
    }
    $done = @($out | Where-Object { $_ -like "ENEMY_OK*" } | ForEach-Object { $_.Substring(9) })
    if (-not $done.Count) { Fail "no result from Godot (see $log and $log.err): infrastructure failure" 2 }
    $out | Where-Object { $_ -like "ENEMY_CHANGE*" } | ForEach-Object { Write-Host ("  " + $_.Substring(13)) }
    foreach ($name in $done) {
        $made = Join-Path $testbed "enemies\defs\$name.tres"
        if (-not (Test-Path $made)) { Fail "Godot reported success but $made is missing" 2 }
        Copy-Item $made (Join-Path $project "enemies\defs\$name.tres") -Force
        Write-Host "[edit-enemy] wrote enemies/defs/$name.tres"
    }
}
finally { Remove-Item $lock -Force -ErrorAction SilentlyContinue }
Write-Host "[edit-enemy] compare in the game: .\tools\playtest.ps1 -Fresh -Enemy"
