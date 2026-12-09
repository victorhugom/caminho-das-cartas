<#
.SYNOPSIS
  Creates, duplicates, edits, lists or shows an encounter (encounters/defs/<id>.tres) through Godot's ResourceSaver (Sprint 09A).
.DESCRIPTION
  .\tools\edit-encounter.ps1 -List
  .\tools\edit-encounter.ps1 -Id r03_descoberta -Show
  .\tools\edit-encounter.ps1 -Id r03_descoberta -Json '{"set":{"max_alive":6,"spawn_interval":2.5,"budget":{"melee_t1":9,"eye_t1":4,"melee_t2":1,"eye_t2":1}}}'
  .\tools\edit-encounter.ps1 -Id r_nova -From r03_descoberta -Json '{"set":{"reward":"HEAL","reward_value":"2"}}'
  .\tools\edit-encounter.ps1 -Config encontros.json   (objeto ou lista de {"id","from","set"})
  .\tools\edit-encounter.ps1 -Regions                  (recria as cenas levels/world/*.tscn a partir do WorldMap)
  Campos: encounters/encounter_definition.gd e docs/level-design.md. Valida antes de gravar; o .tres nunca e editado como texto.
#>
param(
    [string]$Id = "",
    [string]$From = "",
    [string]$Json = "",
    [string]$Config = "",
    [switch]$Show,
    [switch]$List,
    [switch]$Regions,
    [int]$TimeoutSec = 240
)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
Set-Location $project
. "$PSScriptRoot\lib\config.ps1"
. "$PSScriptRoot\lib\godot_import.ps1"
function Fail([string]$msg, [int]$code = 1) { Write-Host "[edit-encounter] $msg"; exit $code }
if (-not $Show -and -not $List -and -not $Regions -and -not $Config -and -not $Json -and -not $From) { Fail "nothing to do: give -List, -Show, -Config, -Json or -From" }
if ($Id -and $Id -notmatch '^[a-z0-9][a-z0-9_]{1,40}$') { Fail "invalid id '$Id' (lower_snake_case)" }

$specFile = Join-Path $OMDC.Tools "edit-encounter.json"
if (-not $Show -and -not $List -and -not $Regions) {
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
    $log = Join-Path $testbed "edit-encounter.log"
    $gargs = @("--headless", "--path", "`"$testbed`"", "-s", "res://tools/edit_encounter.gd", "--")
    if ($Regions) { $gargs += @("--regions") } elseif ($List) { $gargs += @("--list") } elseif ($Show) { $gargs += @("--show", $Id) } else {
        $raw | Set-Content -Path $specFile -Encoding UTF8
        $gargs += @("--config", "`"$specFile`"")
    }
    $p = Start-Process -FilePath $OMDC.Godot -ArgumentList $gargs -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; Fail "godot timed out" 2 }
    $p.WaitForExit()
    $out = @(Get-Content $log -ErrorAction SilentlyContinue)
    $errs = @($out | Where-Object { $_ -like "ENC_ERROR*" })
    if ($errs.Count) { Write-Host "[edit-encounter] problems:"; $errs | ForEach-Object { Write-Host "  - $($_.Substring(10))" }; exit 1 }
    if ($Regions) {
        $scenes = @($out | Where-Object { $_ -like "SCENE_OK*" } | ForEach-Object { $_.Substring(9) })
        if (-not $scenes.Count) { Fail "no scene generated (see $log)" 2 }
        foreach ($res in $scenes) {
            $rel = $res -replace "^res://", ""
            Copy-Item (Join-Path $testbed $rel) (Join-Path $project $rel) -Force
            Write-Host "[edit-encounter] wrote $rel"
        }
        exit 0
    }
    if ($List) {
        $out | Where-Object { $_ -like "ENC_LIST*" } | ForEach-Object { $_.Substring(9) }
        exit 0
    }
    if ($Show) {
        $shown = @($out | Where-Object { $_ -like "ENC_SHOW*" })
        if (-not $shown.Count) { Fail "no result from Godot (see $log): infrastructure failure" 2 }
        ($shown[0].Substring(9) | ConvertFrom-Json | ConvertTo-Json -Depth 4)
        exit 0
    }
    $done = @($out | Where-Object { $_ -like "ENC_OK*" } | ForEach-Object { $_.Substring(7) })
    if (-not $done.Count) { Fail "no result from Godot (see $log and $log.err): infrastructure failure" 2 }
    $out | Where-Object { $_ -like "ENC_CHANGE*" } | ForEach-Object { Write-Host ("  " + $_.Substring(11)) }
    foreach ($name in $done) {
        $made = Join-Path $testbed "encounters\defs\$name.tres"
        if (-not (Test-Path $made)) { Fail "Godot reported success but $made is missing" 2 }
        Copy-Item $made (Join-Path $project "encounters\defs\$name.tres") -Force
        Write-Host "[edit-encounter] wrote encounters/defs/$name.tres"
    }
}
finally { Remove-Item $lock -Force -ErrorAction SilentlyContinue }
Write-Host "[edit-encounter] compare in the game: .\tools\playtest.ps1 -Fresh -Enemy"
