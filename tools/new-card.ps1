<#
.SYNOPSIS
  Creates a card (cards/defs/<id>.tres) from parameters or a JSON config, validates it and prepares the playtest (Sprint 03).
.DESCRIPTION
  Humans and AI agents use the same entry point. The resource is written by Godot itself (headless + ResourceSaver, never by
  editing text) inside the throw-away testbed copy of the project, then copied into the repository. Steps: validate the
  config (id, parameters, module, assets) -> refuse to overwrite -> save -> copy -> validate.ps1 Quick with the generic
  catalog suite -> print the exact playtest command and the measured time.
  New cards are EXPERIMENTAL by default (debug builds only, never in the permanent collection, loot or any reserve) and
  use placeholder art when none is given. Nothing outside cards/defs/ is touched.
  Exit codes: 0 ok | 1 invalid config / id conflict / validation failed | 2 infrastructure | 3 another validation running.
.EXAMPLE
  .\tools\new-card.ps1 -Id ember -Name "Brasa" -Element Fire -Delivery meteor -Damage 2 -Mana 8 -Cooldown 1.2 -RangeMin 40 -RangeMax 150 -AreaRadius 24 -Params @{ conjure = 0.2; fall = 0.2; impact_scale = 1.5 } -SheetDir res://assets/props/projectile/fire_v04
.EXAMPLE
  .\tools\new-card.ps1 -Id water_lance -From water -Name "Lança d'água" -Damage 2.5 -Mana 10 -Cooldown 0.6 -Params @{ count = 2; interval = 0.12 }
.EXAMPLE
  .\tools\new-card.ps1 -Config tools\cards\my_card.json
.PARAMETER Config   JSON file with the config (keys: see docs/card-creation.md). Direct parameters override it.
.PARAMETER Json     The same config as an inline JSON string (handy for agents).
.PARAMETER From     Duplicate an existing card as the template (a catalog card id or an original one: fire, water, wind, earth).
.PARAMETER Delivery projectile | sequential | meteor | area_burst
.PARAMETER Params   Hashtable of module fields (projectile: count interval speed scale behavior projectile_config; sequential: count
                    spacing interval hit_radius; meteor: conjure fall height impact_scale; area_burst: same as meteor).
.PARAMETER Playtest Also put the card in the reserve of the playtest builds (playtest_reserve = true).
.PARAMETER SkipValidation  Do not run validate.ps1 Quick afterwards.
.PARAMETER DryRun   Validate and print the config only; create nothing.
#>
param(
    [string]$Config = "",
    [string]$Json = "",
    [string]$Id = "",
    [string]$Name = "",
    [string]$Description = "",
    [string]$Element = "",
    [string]$Rarity = "",
    [string]$Delivery = "",
    [string]$From = "",
    [double]$Damage = 0,
    [double]$Mana = 0,
    [double]$Cooldown = 0,
    [double]$RangeMin = 0,
    [double]$RangeMax = 0,
    [double]$AreaRadius = 0,
    [hashtable]$Params = @{},
    [string]$CardBg = "",
    [string]$CardIcon = "",
    [string]$SheetDir = "",
    [switch]$Playtest,
    [switch]$SkipValidation,
    [switch]$DryRun,
    [int]$TimeoutSec = 300
)
$ErrorActionPreference = "Stop"
$sw = [Diagnostics.Stopwatch]::StartNew()
$project = Split-Path -Parent $PSScriptRoot
Set-Location $project
. "$PSScriptRoot\lib\config.ps1"
. "$PSScriptRoot\lib\godot_import.ps1"
function Fail([string]$msg, [int]$code = 1) { Write-Host "[new-card] $msg"; exit $code }

# ---- build the config: JSON first, direct parameters override ----
$cfg = @{}
$raw = ""
if ($Config) { if (-not (Test-Path $Config)) { Fail "config file not found: $Config" }; $raw = Get-Content $Config -Raw -Encoding UTF8 }
elseif ($Json) { $raw = $Json }
if ($raw) {
    try { $obj = $raw | ConvertFrom-Json } catch { Fail "the config is not valid JSON: $($_.Exception.Message)" }
    foreach ($p in $obj.PSObject.Properties) {
        $v = $p.Value
        if ($v -is [pscustomobject]) { $h = @{}; foreach ($q in $v.PSObject.Properties) { $h[$q.Name] = $q.Value }; $v = $h }
        $cfg[$p.Name] = $v
    }
}
$map = @{ id = $Id; name = $Name; description = $Description; element = $Element; rarity = $Rarity; delivery = $Delivery; from = $From }
foreach ($k in $map.Keys) { if ($map[$k]) { $cfg[$k] = $map[$k] } }
$nums = @{ damage = "Damage"; mana = "Mana"; cooldown = "Cooldown"; range_min = "RangeMin"; range_max = "RangeMax"; area_radius = "AreaRadius" }
foreach ($k in $nums.Keys) { if ($PSBoundParameters.ContainsKey($nums[$k])) { $cfg[$k] = [double]$PSBoundParameters[$nums[$k]] } }
if ($Params.Count) { $cfg["params"] = $Params }
$art = @{}; if ($cfg["art"]) { $art = $cfg["art"] }
if ($CardBg) { $art["card_bg"] = $CardBg }
if ($CardIcon) { $art["card_icon"] = $CardIcon }
if ($SheetDir) { $art["sheet_dir"] = $SheetDir }
if ($art.Count) { $cfg["art"] = $art }
if ($Playtest) { $cfg["playtest_reserve"] = $true }

# ---- cheap checks before touching Godot ----
$cardId = [string]$cfg["id"]
if (-not $cardId) { Fail "an id is required (-Id or \"id\" in the config)" }
if ($cardId -notmatch '^[a-z][a-z0-9_]{1,31}$') { Fail "invalid id '$cardId': lower_snake_case, 2-32 chars, starts with a letter" }
$target = Join-Path $project "cards\defs\$cardId.tres"
if (Test-Path $target) { Fail "card '$cardId' already exists ($target): refusing to overwrite. Choose another id." }
if (-not $cfg["delivery"] -and -not $cfg["from"]) { Fail "give -Delivery (projectile|sequential|meteor|area_burst) or -From <existing card>" }
if ($DryRun) { Write-Host "[new-card] dry-run, config:"; $cfg | ConvertTo-Json -Depth 6; exit 0 }

# ---- lock (one Godot job per testbed) ----
$lock = Join-Path $OMDC.Tools "validate.lock"
if (Test-Path $lock) {
    $other = [int](Get-Content $lock -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($other -and (Get-Process -Id $other -ErrorAction SilentlyContinue)) { Fail "another validation is running (PID $other): wait for it" 3 }
}
Set-Content -Path $lock -Value $PID
$cfgFile = Join-Path $OMDC.Tools "new-card-$cardId.json"
try {
    ($cfg | ConvertTo-Json -Depth 6) | Set-Content -Path $cfgFile -Encoding UTF8
    $testbed = $OMDC.Testbed
    if ($testbed -notmatch "testbed") { Fail "refusing to mirror into '$testbed'" 2 }
    robocopy $project $testbed /MIR /XD ".git" "reports" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { Fail "robocopy failed ($LASTEXITCODE)" 2 }
    $imp = Invoke-GodotImport -Godot $OMDC.Godot -Project $testbed -StdoutLog (Join-Path $testbed "import.log") -StderrLog (Join-Path $testbed "import.log.err") -TimeoutSec $TimeoutSec
    if ($imp -eq 124) { Fail "import timed out (see $testbed\import.log)" 2 }
    $log = Join-Path $testbed "new-card.log"
    $p = Start-Process -FilePath $OMDC.Godot -ArgumentList @("--headless", "--path", "`"$testbed`"", "-s", "res://tools/new_card.gd", "--", "--config", "`"$cfgFile`"") `
        -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; Fail "godot timed out creating the card" 2 }
    $p.WaitForExit()
    $out = Get-Content $log -ErrorAction SilentlyContinue
    $errs = @($out | Where-Object { $_ -like "NEWCARD_ERROR*" } | ForEach-Object { $_.Substring(14) })
    $ok = @($out | Where-Object { $_ -like "NEWCARD_OK*" })
    if ($errs.Count) { Write-Host "[new-card] NOT created: $($errs.Count) problem(s):"; $errs | ForEach-Object { Write-Host "  - $_" }; exit 1 }
    if (-not $ok.Count) { Fail "no result from Godot (see $log and $log.err): infrastructure failure" 2 }
    $made = Join-Path $testbed "cards\defs\$cardId.tres"
    if (-not (Test-Path $made)) { Fail "Godot reported success but $made is missing" 2 }
    if (Test-Path $target) { Fail "card '$cardId' appeared meanwhile: refusing to overwrite" }
    New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
    Copy-Item $made $target
}
finally {
    Remove-Item $lock -Force -ErrorAction SilentlyContinue
}
$created = $sw.Elapsed.TotalSeconds
Write-Host ("[new-card] created cards/defs/{0}.tres in {1:N1} s" -f $cardId, $created)

$code = 0
if (-not $SkipValidation) {
    & "$PSScriptRoot\validate.ps1" -Mode Quick -NoCheck -Tests "tests/test_card_catalog.gd" | ForEach-Object { Write-Host $_ }
    $code = $LASTEXITCODE
}
$total = $sw.Elapsed.TotalSeconds
Write-Host ""
Write-Host "[new-card] files: $(git status --short cards/defs | ForEach-Object { $_.Trim() })"
Write-Host "[new-card] playtest: .\tools\playtest.ps1 -Fresh -Card $cardId"
Write-Host ("[new-card] time: created in {0:N1} s, ready for playtest in {1:N1} s (validation {2})" -f $created, $total, $(if ($SkipValidation) { "skipped" } elseif ($code -eq 0) { "PASSED" } else { "FAILED code $code" }))
exit $code
