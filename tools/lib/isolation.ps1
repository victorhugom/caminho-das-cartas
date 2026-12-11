# Throw-away user data for AUTOMATED runs (tests, scenarios, diagnostics). Dot-source after config.ps1.
#
#   . "$PSScriptRoot\lib\isolation.ps1"
#   Enter-IsolatedUserData -Name "tests"
#
# Godot resolves user:// from %APPDATA%\Godot\app_userdata\<project>. This points %APPDATA% (for THIS process and
# its children only; the machine/user setting is never changed) at a scratch folder and exports OMDC_ISOLATED_USERDATA
# so utils/test_isolation_guard.gd can refuse to run anywhere else. The player's real folder is never read, listed,
# restored or modified by these tools.
function Enter-IsolatedUserData {
    param([Parameter(Mandatory)][string]$Name, [switch]$Keep)
    if (-not $OMDC) { throw "Dot-source tools\lib\config.ps1 first." }
    if ($Name -notmatch '^[A-Za-z0-9_-]+$') { throw "invalid isolation name '$Name'" }
    $root = Join-Path (Join-Path $OMDC.Tools "omdc-userdata") $Name
    if ($root -notmatch "omdc-userdata") { throw "refusing to use '$root' as isolated user data" }
    if ((Test-Path $root) -and -not $Keep) { Remove-Item $root -Recurse -Force -ErrorAction SilentlyContinue }
    New-Item -ItemType Directory -Force $root | Out-Null
    $env:APPDATA = $root
    $env:OMDC_ISOLATED_USERDATA = $root
    Remove-Item Env:OMDC_PROFILE -ErrorAction SilentlyContinue   # never inherit a profile slot from the caller
    return $root
}
