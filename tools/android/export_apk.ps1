<#
.SYNOPSIS
  Exports the debug-signed Android APK (Android Playtest V0.1) from the isolated testbed copy.
.DESCRIPTION
  Uses the real (local, git-ignored) export_presets.cfg preset "Android". Needs, all OUTSIDE the repository under
  <TOOLS>\android: sdk\ (platform-tools, build-tools 35.0.1, platforms android-35), export_templates\templates\
  (official 4.7.2.stable templates; the Steam editor reports 4.7.2.stable.steam, so the preset points at the template
  APK by absolute path instead of the version folder), debug.keystore (a throw-away DEBUG key, password "android") and
  godot_portable\ (a copy of the editor executable + steam_api64.dll + an empty "._sc_" file).
  The Godot editor keeps its settings next to the executable (self-contained "._sc_" mode), so the user's own editor
  settings can only be left alone by exporting with that PORTABLE COPY, whose editor_data receives the SDK / JDK paths
  below. Never publishes anything. See docs/android/android-playtest-v0.1.md.
  -EmulatorBuild adds x86_64 to the TESTBED copy of the preset and writes "...-emulator-x86_64.apk": ONLY for the Android
  emulator (an x86_64 PC); the deliverable APK stays ARM64-only.
.EXAMPLE
  .\tools\android\export_apk.ps1
#>
param([string]$Preset = "Android", [string]$OutFile = "", [switch]$NoSync, [switch]$EmulatorBuild, [int]$TimeoutSec = 900)
$ErrorActionPreference = "Continue"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$project\tools\lib\config.ps1"
. "$project\tools\lib\godot_import.ps1"
$android = Join-Path $OMDC.Tools "android"
if (-not $OutFile) { $OutFile = Join-Path $OMDC.Export "O-Misterio-das-Cartas-Android-Playtest-v0.1.apk" }
if ($OMDC.Testbed -notmatch "testbed") { throw "Testbed path must contain 'testbed'." }
foreach ($need in @("sdk\platform-tools\adb.exe", "sdk\build-tools\35.0.1\apksigner.bat", "export_templates\templates\android_debug.apk", "debug.keystore")) {
    if (-not (Test-Path (Join-Path $android $need))) { Write-Host "[export_apk] missing $need under $android"; exit 2 }
}
$portable = Join-Path $android "godot_portable"
$godotExe = Join-Path $portable (Split-Path -Leaf $OMDC.Godot)
if (-not (Test-Path $godotExe)) { Write-Host "[export_apk] missing portable editor copy $godotExe"; exit 2 }
New-Item -ItemType Directory -Force (Split-Path -Parent $OutFile) | Out-Null
if (-not $NoSync) {
    robocopy $project $OMDC.Testbed /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
    $code = Invoke-GodotImport -Godot $OMDC.Godot -Project $OMDC.Testbed -StdoutLog (Join-Path $OMDC.Export "apk_import.out") -StderrLog (Join-Path $OMDC.Export "apk_import.err")
    if ($code -ne 0) { Write-Host "[export_apk] import failed ($code)"; exit 2 }
}
if ($EmulatorBuild) {
    $OutFile = $OutFile -replace "\.apk$", "-emulator-x86_64.apk"
    $cfg = Join-Path $OMDC.Testbed "export_presets.cfg"
    (Get-Content $cfg -Raw) -replace "architectures/x86_64=false", "architectures/x86_64=true" | Set-Content $cfg -NoNewline
}
if (Test-Path $OutFile) { Remove-Item $OutFile -Force }
$jdk = if ($env:JAVA_HOME) { $env:JAVA_HOME } else { "C:\Program Files\Eclipse Adoptium\jdk-21.0.10.7-hotspot" }
$cfgDir = Join-Path $portable "editor_data"
New-Item -ItemType Directory -Force $cfgDir | Out-Null
$sdk = (Join-Path $android "sdk") -replace "\\", "/"
$jdkSlash = $jdk -replace "\\", "/"
$settings = "[gd_resource type=`"EditorSettings`" format=3]`n`n[resource]`nexport/android/android_sdk_path = `"$sdk`"`nexport/android/java_sdk_path = `"$jdkSlash`"`n"
[IO.File]::WriteAllText((Join-Path $cfgDir "editor_settings-4.7.tres"), $settings)
$log = Join-Path $OMDC.Export "apk_export.out"
$p = Start-Process $godotExe -ArgumentList @("--headless", "--path", "`"$($OMDC.Testbed)`"", "--export-debug", "`"$Preset`"", "`"$OutFile`"") `
    -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError ($log + ".err")
if (-not $p.WaitForExit($TimeoutSec * 1000)) { Stop-Process -Id $p.Id -Force; Write-Host "[export_apk] TIMEOUT"; exit 124 }
Get-Content $log, ($log + ".err") -ErrorAction SilentlyContinue | Select-Object -Last 25
if (-not (Test-Path $OutFile)) { Write-Host "[export_apk] no APK produced"; exit 1 }
Write-Host ("[export_apk] APK: {0} ({1:N1} MB)" -f $OutFile, ((Get-Item $OutFile).Length / 1MB))
