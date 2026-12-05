<#
.SYNOPSIS
  Fast static checks for GDScript. READ-ONLY: never rewrites a file.
.DESCRIPTION
  1. gdparse : every game script must parse (syntax gate, all files).
  2. gdlint  : (a) baseline of ALL scripts - informational;
               (b) NEW scripts (untracked) must be lint-clean;
               (c) MODIFIED legacy scripts must not get worse than their HEAD version (no new problems).
  3. gdformat: NEW scripts must be formatted (gdformat --line-length 120). Modified legacy scripts are only
               reported (forcing a whole-file reformat would bury a small change in diff noise).
  Requires gdtoolkit 4.5.0:  uv tool install "gdtoolkit==4.5.0"
.PARAMETER Files  Optional explicit list of .gd files to check instead of "everything git reports". Each is classified by git:
                  untracked = NEW (strict lint + format); tracked = legacy (lint must not get worse; format only reported).
#>
param([string[]]$Files = @())
$ErrorActionPreference = "Continue"
$env:PYTHONUTF8 = "1"
$project = Split-Path -Parent $PSScriptRoot
Set-Location $project

function Get-ProblemCount([string[]]$paths) {
    if ($paths.Count -eq 0) { return 0 }
    $out = & gdlint @paths 2>&1 | ForEach-Object { "$_" }
    $m = $out | Select-String "Failure: (\d+) problems? found" | Select-Object -Last 1
    if ($m) { [int]$m.Matches[0].Groups[1].Value } else { 0 }
}

$all = Get-ChildItem -Recurse -Filter *.gd -File |
    Where-Object { $_.FullName -notmatch "\\(addons|\.godot|\.git)\\" } |
    ForEach-Object { Resolve-Path -Relative $_.FullName }
$failed = $false

Write-Host "== gdparse ($($all.Count) files)"
foreach ($f in $all) {
    & gdparse $f *> $null
    if ($LASTEXITCODE -ne 0) { Write-Host "PARSE FAIL: $f"; $failed = $true }
}

$isTarget = { $_ -and $_ -notmatch "^(addons|\.godot)/" -and (Test-Path $_) }
# @(...) around the WHOLE expression: a single result would otherwise be a bare string and `@new` would splat it into characters (B7)
# -Files: a TRACKED file is legacy even if named explicitly (it used to be forced into the strict "new" rules, which wrongly
# demanded a whole-file gdformat of legacy code); an untracked one is new. Paths are normalised to the git form (forward slashes).
if ($Files.Count) {
    $given = @($Files | ForEach-Object { ($_ -replace "\\", "/") -replace "^\./", "" } | Where-Object $isTarget)
    $tracked = @(@(git ls-files -- "*.gd") | Where-Object { $given -contains $_ })
    $new = @($given | Where-Object { $tracked -notcontains $_ })
    $modified = $tracked
} else {
    $new = @(@(git ls-files --others --exclude-standard -- "*.gd") | Where-Object $isTarget)
    $modified = @(@(git diff --name-only HEAD -- "*.gd") | Where-Object $isTarget | Where-Object { $new -notcontains $_ })
}

Write-Host "== gdlint baseline of ALL scripts (informational): $(Get-ProblemCount $all) problems"

Write-Host "== gdlint NEW scripts (must be clean): $($new.Count) file(s)"
if ($new.Count) {
    & gdlint @new
    if ($LASTEXITCODE -ne 0) { $failed = $true }
}

Write-Host "== gdlint MODIFIED legacy scripts (must not get worse): $($modified.Count) file(s)"
foreach ($f in $modified) {
    $tmp = Join-Path $env:TEMP ("head_" + [IO.Path]::GetFileName($f))
    # UTF-8 WITHOUT BOM: a BOM made gdlint report 1 spurious problem, which silently loosened this "no worse" check
    [IO.File]::WriteAllText($tmp, ((git show "HEAD:$f") -join "`n") + "`n", (New-Object Text.UTF8Encoding($false)))
    $before = Get-ProblemCount @($tmp); $after = Get-ProblemCount @($f)
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue
    if ($after -gt $before) { Write-Host "  WORSE  $f : $before -> $after problems"; & gdlint $f | Select-Object -First 5; $failed = $true }
    else { Write-Host "  ok     $f : $before -> $after problems" }
}

Write-Host "== gdformat NEW scripts (must be formatted)"
if ($new.Count) {
    & gdformat --check --line-length 120 @new
    if ($LASTEXITCODE -ne 0) { $failed = $true }
} else { Write-Host "(no new .gd files)" }
if ($modified.Count) {
    $notFmt = @($modified | Where-Object { & gdformat --check --line-length 120 $_ *> $null; $LASTEXITCODE -ne 0 })
    Write-Host "(info) modified legacy scripts not gdformat-clean (not enforced): $($notFmt.Count) of $($modified.Count)"
}

if ($failed) { Write-Host "[check] FAILED"; exit 1 }
Write-Host "[check] OK"; exit 0
