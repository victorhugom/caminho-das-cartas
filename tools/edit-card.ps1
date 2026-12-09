<#
.SYNOPSIS
  Shows or edits an existing card (cards/defs/<id>.tres) through Godot's ResourceSaver, validates it and (optionally) runs the Quick suite (Sprint 06).
.DESCRIPTION
  Same entry point for humans and AI agents. The card is LOADED, changed and saved back (never regenerated from defaults,
  never edited as text): everything not mentioned stays as it was, and the resource uid in the file header is kept. The id is
  persistent and cannot be changed. The edit is validated by the catalog rules BEFORE anything is written; an invalid edit
  changes nothing. Works on the six original cards too (their numbers are provisional): use -DryRun first and prefer
  experimental copies (new-card.ps1 -From <id>) for tests.
  Exit codes: 0 ok | 1 invalid edit / card not found / validation failed | 2 infrastructure | 3 another validation running.
.EXAMPLE
  .\tools\edit-card.ps1 -Id water -Show                       # current configuration as JSON (no change)
.EXAMPLE
  .\tools\edit-card.ps1 -Id ember -Mana 3 -Cooldown 0.8 -Damage 2 -DryRun
.EXAMPLE
  .\tools\edit-card.ps1 -Id ember -Set @{ "delivery.impact_scale" = 2; "mana_cost" = 4 }
.EXAMPLE
  .\tools\edit-card.ps1 -Id water_lance -Params @{ count = 3 } -Rarity RARE -CardIcon res://assets/cards/water/watershooticon.png
.EXAMPLE
  .\tools\edit-card.ps1 -Id ember -Json '{"mana":2,"art":{"sheet_dir":"res://assets/props/projectile/fire_v04"}}'
.PARAMETER Id        Card id (file name without .tres). Required.
.PARAMETER Show      Print the current configuration (JSON) and exit.
.PARAMETER Config    JSON file with the changes (keys: name description element rarity kind sort_order damage mana cooldown range_min
                     range_max area_radius uses delivery params effect_params art{card_bg card_icon sheet_dir orbit_key}
                     sounds{cast travel impact} experimental placeholder playtest_reserve in_collection provisional set{...}).
.PARAMETER Json      The same as an inline JSON string.
.PARAMETER Set       Hashtable of generic changes: property of the card ("mana_cost") or "delivery.<field>" / "effect.<field>".
.PARAMETER Params    Hashtable of module fields (projectile: count interval speed scale behavior projectile_config; sequential: count spacing interval hit_radius; meteor: conjure fall height impact_scale).
.PARAMETER Rarity    COMMON | UNCOMMON | RARE | EPIC
.PARAMETER DryRun    Validate and list the changes; write nothing.
.PARAMETER SkipValidation  Do not run validate.ps1 Quick (catalog suite) afterwards.
#>
param(
    [Parameter(Mandatory = $true)][string]$Id,
    [switch]$Show,
    [string]$Config = "",
    [string]$Json = "",
    [string]$Name = "",
    [string]$Description = "",
    [string]$Element = "",
    [string]$Rarity = "",
    [double]$Damage = 0,
    [double]$Mana = 0,
    [double]$Cooldown = 0,
    [double]$RangeMin = 0,
    [double]$RangeMax = 0,
    [double]$AreaRadius = 0,
    [hashtable]$Params = @{},
    [hashtable]$Set = @{},
    [string]$CardBg = "",
    [string]$CardIcon = "",
    [string]$SheetDir = "",
    [switch]$DryRun,
    [switch]$SkipValidation,
    [int]$TimeoutSec = 300
)
$ErrorActionPreference = "Stop"
$sw = [Diagnostics.Stopwatch]::StartNew()
$project = Split-Path -Parent $PSScriptRoot
Set-Location $project
. "$PSScriptRoot\lib\config.ps1"
. "$PSScriptRoot\lib\godot_import.ps1"
function Fail([string]$msg, [int]$code = 1) { Write-Host "[edit-card] $msg"; exit $code }

if ($Id -notmatch '^[a-z][a-z0-9_]{1,31}$') { Fail "invalid id '$Id'" }
$target = Join-Path $project "cards\defs\$Id.tres"
if (-not (Test-Path $target)) { Fail "card '$Id' not found ($target). Cards: $((Get-ChildItem (Join-Path $project 'cards\defs') -Filter *.tres | ForEach-Object { $_.BaseName }) -join ', ')" }

# ---- build the config: JSON first, direct parameters override ----
function ConvertTo-Table($obj) {
    $h = @{}
    foreach ($p in $obj.PSObject.Properties) {
        $v = $p.Value
        if ($v -is [pscustomobject]) { $v = ConvertTo-Table $v }
        $h[$p.Name] = $v
    }
    return $h
}
$cfg = @{}
$raw = ""
if ($Config) { if (-not (Test-Path $Config)) { Fail "config file not found: $Config" }; $raw = Get-Content $Config -Raw -Encoding UTF8 }
elseif ($Json) { $raw = $Json }
if ($raw) {
    try { $cfg = ConvertTo-Table ($raw | ConvertFrom-Json) } catch { Fail "the config is not valid JSON: $($_.Exception.Message)" }
}
$map = @{ name = $Name; description = $Description; element = $Element; rarity = $Rarity }
foreach ($k in $map.Keys) { if ($map[$k]) { $cfg[$k] = $map[$k] } }
$nums = @{ damage = "Damage"; mana = "Mana"; cooldown = "Cooldown"; range_min = "RangeMin"; range_max = "RangeMax"; area_radius = "AreaRadius" }
foreach ($k in $nums.Keys) { if ($PSBoundParameters.ContainsKey($nums[$k])) { $cfg[$k] = [double]$PSBoundParameters[$nums[$k]] } }
if ($Params.Count) { $cfg["params"] = $Params }
if ($Set.Count) { $cfg["set"] = $Set }
$art = @{}; if ($cfg["art"]) { $art = $cfg["art"] }
if ($CardBg) { $art["card_bg"] = $CardBg }
if ($CardIcon) { $art["card_icon"] = $CardIcon }
if ($SheetDir) { $art["sheet_dir"] = $SheetDir }
if ($art.Count) { $cfg["art"] = $art }
if (-not $Show -and $cfg.Count -eq 0) { Fail "nothing to change: give -Show, -Config, -Json or at least one attribute (-Mana, -Cooldown, -Damage, -Params, -Set ...)" }

# ---- lock (one Godot job per testbed) ----
$lock = Join-Path $OMDC.Tools "validate.lock"
if (Test-Path $lock) {
    $other = [int](Get-Content $lock -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($other -and (Get-Process -Id $other -ErrorAction SilentlyContinue)) { Fail "another validation is running (PID $other): wait for it" 3 }
}
Set-Content -Path $lock -Value $PID
$cfgFile = Join-Path $OMDC.Tools "edit-card-$Id.json"
$made = $null
try {
    ($cfg | ConvertTo-Json -Depth 8) | Set-Content -Path $cfgFile -Encoding UTF8
    $testbed = $OMDC.Testbed
    if ($testbed -notmatch "testbed") { Fail "refusing to mirror into '$testbed'" 2 }
    robocopy $project $testbed /MIR /XD ".git" "reports" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { Fail "robocopy failed ($LASTEXITCODE)" 2 }
    $imp = Invoke-GodotImport -Godot $OMDC.Godot -Project $testbed -StdoutLog (Join-Path $testbed "import.log") -StderrLog (Join-Path $testbed "import.log.err") -TimeoutSec $TimeoutSec
    if ($imp -eq 124) { Fail "import timed out (see $testbed\import.log)" 2 }
    $log = Join-Path $testbed "edit-card.log"
    $gargs = @("--headless", "--path", "`"$testbed`"", "-s", "res://tools/edit_card.gd", "--", "--id", $Id)
    if ($Show) { $gargs += "--show" } else { $gargs += @("--config", "`"$cfgFile`"") }
    if ($DryRun) { $gargs += "--dry-run" }
    $p = Start-Process -FilePath $OMDC.Godot -ArgumentList $gargs -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; Fail "godot timed out editing the card" 2 }
    $p.WaitForExit()
    $out = @(Get-Content $log -ErrorAction SilentlyContinue)
    $errs = @($out | Where-Object { $_ -like "EDITCARD_ERROR*" } | ForEach-Object { $_.Substring(15) })
    if ($errs.Count) { Write-Host "[edit-card] NOT changed: $($errs.Count) problem(s):"; $errs | ForEach-Object { Write-Host "  - $_" }; exit 1 }
    $shown = @($out | Where-Object { $_ -like "EDITCARD_SHOW*" })
    if ($Show) {
        if (-not $shown.Count) { Fail "no result from Godot (see $log and $log.err): infrastructure failure" 2 }
        ($shown[0].Substring(14) | ConvertFrom-Json | ConvertTo-Json -Depth 8)
        exit 0
    }
    $out | Where-Object { $_ -like "EDITCARD_CHANGE*" } | ForEach-Object { Write-Host ("  " + $_.Substring(15)) }
    if ($out -contains "EDITCARD_NOCHANGE") { Write-Host "[edit-card] the card already has those values" }
    if (-not ($out | Where-Object { $_ -like "EDITCARD_OK*" -or $_ -like "EDITCARD_DRYRUN_OK*" })) { Fail "no result from Godot (see $log and $log.err): infrastructure failure" 2 }
    if ($DryRun) { Write-Host "[edit-card] dry-run: valid, nothing written"; exit 0 }
    $made = Join-Path $testbed "cards\defs\$Id.tres"
    if (-not (Test-Path $made)) { Fail "Godot reported success but $made is missing" 2 }
    Copy-Item $made $target -Force
}
finally {
    Remove-Item $lock -Force -ErrorAction SilentlyContinue
}
$edited = $sw.Elapsed.TotalSeconds
Write-Host ("[edit-card] edited cards/defs/{0}.tres in {1:N1} s" -f $Id, $edited)
$code = 0
if (-not $SkipValidation) {
    & "$PSScriptRoot\validate.ps1" -Mode Quick -NoCheck -Tests "tests/test_card_catalog.gd" | ForEach-Object { Write-Host $_ }
    $code = $LASTEXITCODE
}
Write-Host "[edit-card] playtest: .\tools\playtest.ps1 -Fresh -Card $Id"
Write-Host ("[edit-card] time: edited in {0:N1} s, validated in {1:N1} s total ({2})" -f $edited, $sw.Elapsed.TotalSeconds, $(if ($SkipValidation) { "validation skipped" } elseif ($code -eq 0) { "PASSED" } else { "FAILED code $code" }))
exit $code
