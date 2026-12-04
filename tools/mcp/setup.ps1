<#
.SYNOPSIS  Reproducible install of the LOCAL Godot MCP infrastructure (server + editor addon + auth token + registration).
.DESCRIPTION
  The MCP bridge is local dev infrastructure (it is NOT committed to the game's remote). Everything needed to rebuild it is
  here: the pinned upstream (UPSTREAM.txt), our two patches (loopback binding + HMAC authentication), the dependency lockfile
  and the expected hashes. Steps:
    1. clone upstream and check out the PINNED commit (verified)
    2. server: copy mcp-server, apply server-auth.patch, use our package-lock.json
    3. addon : copy godot_mcp, apply addon-auth.patch
    4. verify the patched sources against EXPECTED.sha256 (line-ending independent)   <- this is what -DryRun stops after
    5. build the server (npm ci, tsc, then production-only node_modules)
    6. install the addon into this project, create the per-user token, register the MCP server for the user (claude mcp add)
  -DryRun performs 1-4 in a temp folder and installs NOTHING (no npm, no registration, no project change).
.PARAMETER Upstream      Git URL or path of signalcompose/godot-mcp (default from UPSTREAM.txt)
.PARAMETER Dir           Install folder for the built server (default: <TOOLS>\godot-mcp)
.PARAMETER DryRun        Steps 1-4 only, in a temp folder
.PARAMETER WriteExpected Regenerate EXPECTED.sha256 from the patched result (maintainers only)
.PARAMETER SkipRegister  Do not run `claude mcp add`
#>
param([string]$Upstream = "", [string]$Dir = "", [switch]$DryRun, [switch]$WriteExpected, [switch]$SkipRegister)
$ErrorActionPreference = "Stop"
$here = $PSScriptRoot
$project = Split-Path -Parent (Split-Path -Parent $here)
. "$here\..\lib\config.ps1"
$meta = @{}; Get-Content "$here\UPSTREAM.txt" | Where-Object { $_ -match '^\s*(\w+)\s*=\s*(.+?)\s*$' } | ForEach-Object { $meta[$Matches[1]] = $Matches[2] }
if (-not $Upstream) { $Upstream = $meta.url }
$sha = $meta.commit
if (-not $Dir) { $Dir = Join-Path $OMDC.Tools "godot-mcp" }

function Get-LfHash([string]$file) {     # SHA-256 of the file with CR removed: independent of git's line-ending settings
    $b = [IO.File]::ReadAllBytes($file); $ms = New-Object IO.MemoryStream
    foreach ($x in $b) { if ($x -ne 13) { $ms.WriteByte($x) } }
    $ms.Position = 0; ([BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($ms)) -replace '-', '').ToLower()
}
function Invoke-Git { & git @args; if ($LASTEXITCODE -ne 0) { throw "git $($args -join ' ') failed ($LASTEXITCODE)" } }

$work = Join-Path ([IO.Path]::GetTempPath()) ("omdc-mcp-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory -Force $work | Out-Null
try {
    # 1. pinned upstream (LF checkout so the patches apply on any machine)
    Invoke-Git -c core.autocrlf=false clone --quiet $Upstream "$work\upstream"
    Invoke-Git -C "$work\upstream" -c core.autocrlf=false checkout --quiet $sha
    $got = (git -C "$work\upstream" rev-parse HEAD).Trim()
    if ($got -ne $sha) { throw "upstream is at $got, expected pinned $sha" }
    Write-Host "1. upstream pinned at $sha"

    # 2. server
    $srv = Join-Path $work "server"
    New-Item -ItemType Directory $srv | Out-Null
    foreach ($i in "src", "tests", "package.json", "tsconfig.json", "vitest.config.ts", "eslint.config.js", "LICENSE") { Copy-Item "$work\upstream\plugins\godot-mcp\mcp-server\$i" $srv -Recurse -Force }
    Push-Location $srv; Invoke-Git apply -p1 --whitespace=nowarn "$here\server-auth.patch"; Pop-Location
    Copy-Item "$here\package-lock.json" "$srv\package-lock.json" -Force
    Write-Host "2. server patched (auth) + pinned lockfile"

    # 3. addon
    $add = Join-Path $work "addon"; New-Item -ItemType Directory $add | Out-Null
    Copy-Item "$work\upstream\godot-plugin\addons\godot_mcp" $add -Recurse -Force
    Push-Location $add; Invoke-Git apply -p1 --whitespace=nowarn "$here\addon-auth.patch"; Pop-Location
    Write-Host "3. addon patched (loopback + auth)"

    # 4. verification
    $files = @("server\src\auth.ts", "server\src\godot-client.ts", "server\tests\auth.test.ts", "server\tests\godot-client-auth.test.ts", "server\tests\godot-client.test.ts", "server\package-lock.json", "addon\godot_mcp\plugin.gd", "addon\godot_mcp\mcp_auth.gd")
    $actual = $files | ForEach-Object { "{0}  {1}" -f (Get-LfHash (Join-Path $work $_)), ($_ -replace '\\', '/') }
    if ($WriteExpected) { Set-Content "$here\EXPECTED.sha256" $actual -Encoding ascii; Write-Host "EXPECTED.sha256 rewritten"; return }
    $expected = Get-Content "$here\EXPECTED.sha256"
    $diff = Compare-Object $expected $actual
    if ($diff) { $diff | ForEach-Object { Write-Host "  MISMATCH $($_.SideIndicator) $($_.InputObject)" }; throw "patched sources do not match EXPECTED.sha256" }
    Write-Host "4. VERIFIED: $($files.Count) patched files match EXPECTED.sha256"
    if ($DryRun) { Write-Host "DryRun: nothing installed (work folder removed)."; return }

    # 5. build
    $final = Join-Path $Dir ("server-" + $sha.Substring(0, 7) + "-auth")
    if (Test-Path $final) { throw "$final already exists: remove it or choose another -Dir (nothing was overwritten)" }
    New-Item -ItemType Directory -Force $Dir | Out-Null
    Copy-Item $srv $final -Recurse
    Push-Location $final
    & npm ci --ignore-scripts; if ($LASTEXITCODE) { throw "npm ci failed" }
    & npx tsc; if ($LASTEXITCODE) { throw "tsc failed" }
    & npx vitest run; if ($LASTEXITCODE) { throw "server tests failed" }
    Remove-Item node_modules -Recurse -Force
    & npm ci --omit=dev --ignore-scripts; if ($LASTEXITCODE) { throw "npm ci --omit=dev failed" }
    Pop-Location
    Write-Host "5. server built and tested: $final"

    # 6. addon + token + registration
    $dest = Join-Path $project "addons\godot_mcp"
    if (Test-Path $dest) { Write-Host "   addon already present at $dest (left untouched; compare with $add\godot_mcp)" } else { Copy-Item "$add\godot_mcp" $dest -Recurse; Write-Host "6. addon installed: $dest" }
    & "$here\generate-token.ps1"
    if (-not $SkipRegister) {
        & claude mcp remove godot -s user 2>$null | Out-Null
        & claude mcp add --scope user godot -e GODOT_MCP_PORT=6505 -e GODOT_MCP_HOST=127.0.0.1 -- node ($final -replace '\\', '/') + "/dist/index.js" | Out-Null
        Write-Host "   MCP server 'godot' registered (user scope)"
    }
    Write-Host "NEXT: open the project, enable Project Settings > Plugins > Godot MCP (a LOCAL change to project.godot: do not commit that hunk), then run tools\mcp\verify-auth.ps1."
} finally {
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}
