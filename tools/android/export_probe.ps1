<#
.SYNOPSIS  Experimental x86_64 EMULATOR APK whose main scene is the shader/feature probe (tools\android\shader_probe\probe.gd).
.DESCRIPTION
  Diagnostic only. Works on the TESTBED copy (never on the project): mirrors the project, overlays the probe, points
  run/main_scene at it and exports through export_apk.ps1 -NoSync. The deliverable APK is not affected.
#>
param([string]$OutFile = "", [string[]]$RenderingSettings = @())
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$project\tools\lib\config.ps1"
if (-not $OutFile) { $OutFile = Join-Path $OMDC.Export "omdc-shader-probe.apk" }
robocopy $project $OMDC.Testbed /MIR /XD ".git" "reports" "baselines" "docs" /XF "*.log" "*.log.err" /NFL /NDL /NJH /NJS /NP | Out-Null
$dst = Join-Path $OMDC.Testbed "shader_probe"
New-Item -ItemType Directory -Force $dst | Out-Null
Copy-Item (Join-Path $PSScriptRoot "shader_probe\probe.gd") $dst -Force
[IO.File]::WriteAllText((Join-Path $dst "probe.tscn"), "[gd_scene load_steps=2 format=3]`n`n[ext_resource type=`"Script`" path=`"res://shader_probe/probe.gd`" id=`"1`"]`n`n[node name=`"Probe`" type=`"Node`"]`nscript = ExtResource(`"1`")`n")
$pg = Join-Path $OMDC.Testbed "project.godot"
$t = Get-Content $pg -Raw
$t = $t -replace 'run/main_scene="[^"]*"', 'run/main_scene="res://shader_probe/probe.tscn"'
if ($RenderingSettings.Count) { $t = $t.Replace("[rendering]", "[rendering]`n" + ($RenderingSettings -join "`n")) }
[IO.File]::WriteAllText($pg, $t)
& "$PSScriptRoot\export_apk.ps1" -NoSync -EmulatorBuild -OutFile $OutFile
