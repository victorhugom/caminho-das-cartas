<#
.SYNOPSIS  Read-only verification of the LOCAL Godot MCP security posture against the running editor.
.DESCRIPTION
  1. the editor's port (default 6505) listens ONLY on 127.0.0.1
  2. a legitimate server authenticates and runs a command
  3. a command sent WITHOUT authenticating (with a hostile Origin) gets no result and is disconnected
  4. a wrong token is rejected
  Never prints a secret. Exit 0 = all passed. Set GODOT_MCP_PORT to test another port.
#>
param([string]$ServerDir = "")
$ErrorActionPreference = "Continue"
. "$PSScriptRoot\..\lib\config.ps1"
$port = if ($env:GODOT_MCP_PORT) { $env:GODOT_MCP_PORT } else { "6505" }
if (-not $ServerDir) {
    $ServerDir = Get-ChildItem (Join-Path $OMDC.Tools "godot-mcp") -Directory -Filter "server-*-auth*" -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1 -ExpandProperty FullName
}
if (-not $ServerDir -or -not (Test-Path "$ServerDir\dist\index.js")) { Write-Host "Built MCP server not found (run tools\mcp\setup.ps1)."; exit 2 }

Write-Host "== 1) listeners on port $port (expected: ONLY 127.0.0.1)"
$l = @(netstat -ano | Select-String ":$port " | Select-String "LISTENING")
$l | ForEach-Object { "   $_" }
$ext = @($l | Where-Object { $_ -match "0\.0\.0\.0:$port|\[::\]:$port" })
if ($l.Count -eq 0) { Write-Host "   FAIL: nothing listens (editor closed, plugin disabled, or token missing)"; exit 1 }
if ($ext.Count) { Write-Host "   FAIL: external listener present (old addon still loaded: restart the editor)"; exit 1 }
Write-Host "   PASS: loopback only"

Write-Host "== 2-4) authentication behaviour"
$bad = Join-Path ([IO.Path]::GetTempPath()) ("omdc-badtoken-" + [guid]::NewGuid().ToString("N"))
$rng = [Security.Cryptography.RandomNumberGenerator]::Create(); $b = New-Object byte[] 32; $rng.GetBytes($b)
[IO.File]::WriteAllText($bad, (($b | ForEach-Object { $_.ToString("x2") }) -join ""))   # random, never the real token
try { $env:GODOT_MCP_PORT = $port; node "$PSScriptRoot\verify_live.mjs" $ServerDir $bad; exit $LASTEXITCODE }
finally { Remove-Item $bad -Force -ErrorAction SilentlyContinue }
