<#
.SYNOPSIS
  Consulta e edita os eventos sonoros (audio/events/*.tres) e temas (audio/themes/*.tres) pelo ResourceSaver (Sprint 11).
.DESCRIPTION
  .\tools\edit-sound.ps1 -List
  .\tools\edit-sound.ps1 -Id combat.hit_enemy -Show
  .\tools\edit-sound.ps1 -Id combat.hit_enemy -Json '{"set":{"volume_db":-3,"pitch_min":0.9,"pitch_max":1.1,"max_voices":3,"priority":8}}'
  .\tools\edit-sound.ps1 -Id combat.hit_enemy -Json '{"set":{"variants":["res://assets/audio/sfx/combat/sfx_void_hit_enemy_01.wav"]}}'   (troca/limita takes)
  .\tools\edit-sound.ps1 -Id novo.evento -From combat.hit_enemy -Json '{"set":{"volume_db":-6}}'                                         (duplica)
  .\tools\edit-sound.ps1 -Config ajustes.json                       (objeto ou lista de {"id","from","set"})
  .\tools\edit-sound.ps1 -Build [-Force]                            (gera/atualiza eventos e temas a partir de tools/audio/events_spec.json)
  Campos: audio/sound_event.gd e audio/music_theme.gd. Valida antes de gravar; o .tres nunca e editado como texto.
  Os WAV/OGG de runtime vem de: python -I tools/audio/build_runtime.py <Audio extraido> (originais NUNCA sao alterados).
#>
param(
    [string]$Id = "",
    [string]$From = "",
    [string]$Json = "",
    [string]$Config = "",
    [switch]$Show,
    [switch]$List,
    [switch]$Build,
    [switch]$Force,
    [int]$TimeoutSec = 240
)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
Set-Location $project
. "$PSScriptRoot\lib\config.ps1"
. "$PSScriptRoot\lib\godot_import.ps1"
function Fail([string]$msg, [int]$code = 1) { Write-Host "[edit-sound] $msg"; exit $code }
if (-not ($Show -or $List -or $Build -or $Config -or $Json -or $From)) { Fail "nothing to do: -List, -Show, -Json, -From, -Config or -Build" }
if ($Id -and $Id -notmatch '^[a-z0-9_]+(\.[a-z0-9_]+)?$') { Fail "invalid id '$Id' (grupo.nome em lower_snake_case)" }
$testbed = $OMDC.Testbed
if ($testbed -notmatch "testbed") { Fail "refusing to mirror into '$testbed'" 2 }
$specFile = Join-Path $OMDC.Tools "edit-sound.json"
$raw = ""
if ($Config) { $raw = Get-Content $Config -Raw -Encoding UTF8 }
elseif ($Json -or $From) {
    if (-not $Id) { Fail "-Id is required" }
    $obj = @{ id = $Id }
    if ($From) { $obj["from"] = $From }
    if ($Json) { $set = ($Json | ConvertFrom-Json); if ($set.set) { $obj["set"] = $set.set } else { $obj["set"] = $set } }
    $raw = ConvertTo-Json -InputObject @($obj) -Depth 8
}
$lock = Join-Path $OMDC.Tools "validate.lock"
if (Test-Path $lock) {
    $other = [int](Get-Content $lock -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($other -and (Get-Process -Id $other -ErrorAction SilentlyContinue)) { Fail "another validation is running (PID $other)" 3 }
}
Set-Content -Path $lock -Value $PID
try {
    robocopy $project $testbed /MIR /XD ".git" "reports" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { Fail "robocopy failed ($LASTEXITCODE)" 2 }
    $imp = Invoke-GodotImport -Godot $OMDC.Godot -Project $testbed -StdoutLog (Join-Path $testbed "import.log") -StderrLog (Join-Path $testbed "import.log.err") -TimeoutSec $TimeoutSec
    if ($imp -eq 124) { Fail "import timed out" 2 }
    $log = Join-Path $testbed "edit-sound.log"
    $gargs = @("--headless", "--path", "`"$testbed`"", "-s", "res://tools/audio/sound_tool.gd", "--")
    if ($Build) { $gargs += @("--build", "`"$(Join-Path $project 'tools\audio\events_spec.json')`""); if ($Force) { $gargs += "--force" } }
    elseif ($List) { $gargs += "--list" }
    elseif ($Show) { $gargs += @("--show", $Id) }
    else { $raw | Set-Content -Path $specFile -Encoding UTF8; $gargs += @("--config", "`"$specFile`"") }
    $p = Start-Process -FilePath $OMDC.Godot -ArgumentList $gargs -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; Fail "godot timed out" 2 }
    $p.WaitForExit()
    $out = @(Get-Content $log -ErrorAction SilentlyContinue)
    $errs = @($out | Where-Object { $_ -like "SND_ERROR*" })
    if ($errs.Count) { Write-Host "[edit-sound] problems:"; $errs | ForEach-Object { Write-Host "  - $($_.Substring(10))" }; exit 1 }
    if ($List) { $out | Where-Object { $_ -like "SND_LIST*" } | ForEach-Object { $_.Substring(9) }; exit 0 }
    if ($Show) { $s = @($out | Where-Object { $_ -like "SND_SHOW*" }); if (-not $s.Count) { Fail "no result (see $log)" 2 }; ($s[0].Substring(9) | ConvertFrom-Json | ConvertTo-Json -Depth 4); exit 0 }
    if (-not ($out | Where-Object { $_ -like "SND_OK*" })) { Fail "no result from Godot (see $log and $log.err): infrastructure failure" 2 }
    $out | Where-Object { $_ -like "SND_CHANGE*" } | ForEach-Object { Write-Host ("  " + $_.Substring(11)) }
    foreach ($w in @($out | Where-Object { $_ -like "SND_WRITE*" } | ForEach-Object { $_.Substring(10).Trim() })) {
        $rel = $w -replace "^res://", ""
        $src = Join-Path $testbed $rel
        if (-not (Test-Path $src)) { Fail "Godot reported success but $src is missing" 2 }
        Copy-Item $src (Join-Path $project $rel) -Force
    }
    if ($Build) {  # os .import novos (uids) gerados na importacao do testbed passam ao projeto: o editor reaproveita os mesmos uids
        foreach ($imp in Get-ChildItem (Join-Path $testbed "assets\audio") -Recurse -Filter "*.import") {
            $dst = Join-Path $project ($imp.FullName.Substring($testbed.Length + 1))
            if (-not (Test-Path $dst)) { Copy-Item $imp.FullName $dst }
        }
    }
    Write-Host "[edit-sound] ok"
}
finally { Remove-Item $lock -Force -ErrorAction SilentlyContinue }
