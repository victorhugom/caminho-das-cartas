<#
.SYNOPSIS  Creates (or rotates with -Force) the local auth token shared by the Godot MCP server and addon.
.DESCRIPTION
  * 32 random bytes (CSPRNG) as 64 hex chars, written WITHOUT a trailing newline.
  * File ACL is reduced to the current user only (inheritance removed).
  * The token is NEVER printed, logged, passed as an argument or placed in a repo.
  Default location: %LOCALAPPDATA%\godot-mcp\auth_token (override: -Path, or env GODOT_MCP_TOKEN_FILE for tests).
#>
param([string]$Path = $(if ($env:GODOT_MCP_TOKEN_FILE) { $env:GODOT_MCP_TOKEN_FILE } else { Join-Path $env:LOCALAPPDATA "godot-mcp\auth_token" }), [switch]$Force)
$ErrorActionPreference = "Stop"
if ((Test-Path $Path) -and -not $Force) { Write-Host "Token already exists at $Path (use -Force to rotate)."; exit 0 }
New-Item -ItemType Directory -Force (Split-Path -Parent $Path) | Out-Null
$bytes = New-Object byte[] 32
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create(); $rng.GetBytes($bytes); $rng.Dispose()
$hex = -join ($bytes | ForEach-Object { $_.ToString("x2") })
[System.IO.File]::WriteAllText($Path, $hex, (New-Object System.Text.UTF8Encoding($false)))
$hex = $null; [Array]::Clear($bytes, 0, $bytes.Length)
$me = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
& icacls $Path /inheritance:r /grant:r "${me}:(R,W)" | Out-Null
Write-Host "Token written to $Path (restricted to $me). Value not displayed."
