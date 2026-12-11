<#
.SYNOPSIS  Captures logs, frame time (P50/P95/P99), FPS, memory, temperature and graphics errors from a PHYSICAL Android device over ADB
           while somebody plays a scenario. Needs no rebuild: it works on the playtest APK (see docs/stabilization-v04/android-device-diagnostics.md).
.PARAMETER Serial     adb serial (adb devices); needed only when more than one device is connected.
.PARAMETER Apk        optional APK to install first (adb install -r; the same debug signature keeps the save data).
.PARAMETER Seconds    how long to sample while the tester plays (default 180).
.PARAMETER Scenario   free text recorded in the report (e.g. "lobby -> regiao 01, combate intenso").
.PARAMETER OutDir     where the capture folder goes (default .\device-capture-<timestamp>).
.EXAMPLE   .\tools\android\device_capture.ps1 -Apk .\O-Misterio-das-Cartas-Android-Playtest-v0.4.apk -Seconds 240 -Scenario "regiao 03 combate"
#>
param([string]$Serial = "", [string]$Apk = "", [int]$Seconds = 180, [string]$Scenario = "", [string]$OutDir = "",
    [string]$Adb = "D:\Dev\Gamedev\_tools\android\sdk\platform-tools\adb.exe", [string]$Package = "com.omdc.misteriodascartas")
$ErrorActionPreference = "Continue"
if (-not (Test-Path $Adb)) { $Adb = "adb" }
$A = @(); if ($Serial) { $A = @("-s", $Serial) }
function Adb { & $Adb @A @args 2>&1 }
if (-not $OutDir) { $OutDir = Join-Path (Get-Location) ("device-capture-" + (Get-Date -Format "yyyyMMdd-HHmmss")) }
New-Item -ItemType Directory -Force $OutDir | Out-Null

$state = (Adb get-state) -join ""
if ($state -notmatch "device") { Write-Host "No device in 'device' state ($state). Enable USB debugging and accept the prompt."; exit 2 }

# 1) device identity -------------------------------------------------------------------------------------------------
$props = "ro.product.manufacturer", "ro.product.model", "ro.product.device", "ro.build.version.release", "ro.build.version.sdk",
    "ro.product.cpu.abi", "ro.soc.manufacturer", "ro.soc.model", "ro.hardware", "ro.board.platform", "ro.build.fingerprint"
$info = foreach ($p in $props) { "{0} = {1}" -f $p, ((Adb shell getprop $p) -join "") }
$info += "wm size = " + ((Adb shell wm size) -join " ")
$info += "wm density = " + ((Adb shell wm density) -join " ")
$info += "refresh = " + ((Adb shell "dumpsys display | grep -m1 -o 'fps=[0-9.]*'") -join " ")
$info += (Adb shell "grep -E 'MemTotal|MemAvailable' /proc/meminfo")
$info += "cpu cores = " + ((Adb shell "grep -c ^processor /proc/cpuinfo") -join "")
$info += "GLES (renderer/version) = " + (((Adb shell "dumpsys SurfaceFlinger | grep -m1 'GLES:'") -join " ") -replace "(GL_[A-Za-z0-9_]+|ANDROID_EMU_[A-Za-z0-9_]+)\s*", "").Trim()
Set-Content (Join-Path $OutDir "device.txt") $info -Encoding utf8

# 2) install (optional), clean logs, start ---------------------------------------------------------------------------
if ($Apk) { Adb install -r $Apk | Tee-Object (Join-Path $OutDir "install.txt") | Out-Host }
Adb logcat -c | Out-Null
Adb shell dumpsys gfxinfo $Package reset | Out-Null
Adb shell am force-stop $Package | Out-Null
Adb shell monkey -p $Package -c android.intent.category.LAUNCHER 1 | Out-Null   # GodotApp is not exported; the launcher alias is
Write-Host "Game started. Play the scenario now: '$Scenario'. Sampling for $Seconds s ..."
Start-Sleep -Seconds 8   # let the process come up before sampling

# 3) sampling loop ------------------------------------------------------------------------------------------------------
$layer = $null
$ts = New-Object System.Collections.Generic.SortedSet[long]
$mem = @(); $temps = @()
$t0 = Get-Date
while (((Get-Date) - $t0).TotalSeconds -lt $Seconds) {
    if (-not $layer) {
        # the game draws into a SurfaceView; on Android 12+ its frames are on the "(BLAST)" layer ("Background for ..." is not it)
        $all = @(Adb shell dumpsys SurfaceFlinger --list | ForEach-Object { "$_".Trim() })
        $pk = [regex]::Escape($Package)
        $layer = $all | Where-Object { $_ -match "^SurfaceView\[$pk.*\]\(BLAST\)" } | Select-Object -First 1
        if (-not $layer) { $layer = $all | Where-Object { $_ -match "^SurfaceView\[$pk" } | Select-Object -First 1 }
        if (-not $layer) { $layer = $all | Where-Object { $_ -match $pk -and $_ -notmatch "^(Background|Bounds)" } | Select-Object -First 1 }
    }
    if ($layer) {
        $lines = Adb shell dumpsys SurfaceFlinger --latency "'$layer'"
        foreach ($l in ($lines | Select-Object -Skip 1)) {
            $c = ("$l").Trim() -split "\s+"
            if ($c.Count -ge 2) { $v = 0L; if ([long]::TryParse($c[1], [ref]$v) -and $v -gt 0 -and $v -lt 9000000000000000000) { [void]$ts.Add($v) } }
        }
    }
    $m = (Adb shell dumpsys meminfo $Package) -join "`n"
    if ($m -match "TOTAL PSS:\s+(\d+)") { $mem += [int]$Matches[1] } elseif ($m -match "TOTAL\s+(\d+)") { $mem += [int]$Matches[1] }
    $bt = (Adb shell "dumpsys battery | grep temperature") -join ""
    if ($bt -match "(\d+)") { $temps += [int]$Matches[1] / 10.0 }
    Start-Sleep -Milliseconds 1500
}

# 4) results ---------------------------------------------------------------------------------------------------------------
Adb logcat -d | Set-Content (Join-Path $OutDir "logcat_full.txt") -Encoding utf8
Adb logcat -d -s godot:V | Set-Content (Join-Path $OutDir "logcat_godot.txt") -Encoding utf8
Select-String -Path (Join-Path $OutDir "logcat_full.txt") -Pattern "SCRIPT ERROR|ERROR:|E godot|SceneShader|CanvasShader|GL_|EGL|OpenGL|shader|FATAL|AndroidRuntime|signal 11|SIGSEGV|lowmemorykiller|ANR in $Package" |
    Select-Object -ExpandProperty Line | Set-Content (Join-Path $OutDir "errors_and_graphics.txt") -Encoding utf8
Adb shell dumpsys meminfo $Package | Set-Content (Join-Path $OutDir "meminfo_end.txt") -Encoding utf8
Adb shell dumpsys gfxinfo $Package | Set-Content (Join-Path $OutDir "gfxinfo_end.txt") -Encoding utf8
Adb shell "dumpsys thermalservice | head -60" | Set-Content (Join-Path $OutDir "thermal_end.txt") -Encoding utf8

function Pct($sorted, [double]$q) { if ($sorted.Count -eq 0) { return 0 } $sorted[[math]::Min($sorted.Count - 1, [int]($q * $sorted.Count))] }
$arr = @($ts)
$dt = New-Object System.Collections.Generic.List[double]
for ($i = 1; $i -lt $arr.Count; $i++) { $d = ($arr[$i] - $arr[$i - 1]) / 1e6; if ($d -gt 0 -and $d -lt 1000) { $dt.Add($d) } }   # ms; drops gaps > 1 s (sampling holes)
$s = @($dt | Sort-Object)
$avg = if ($s.Count) { ($s | Measure-Object -Average).Average } else { 0 }
$report = [ordered]@{
    scenario = $Scenario; seconds = $Seconds; layer = "$layer"; frames_measured = $s.Count
    fps_avg = if ($avg -gt 0) { [math]::Round(1000 / $avg, 1) } else { 0 }
    frame_ms_p50 = [math]::Round((Pct $s 0.50), 2); frame_ms_p95 = [math]::Round((Pct $s 0.95), 2); frame_ms_p99 = [math]::Round((Pct $s 0.99), 2)
    frame_ms_max = if ($s.Count) { [math]::Round($s[-1], 2) } else { 0 }
    frames_over_33ms = @($s | Where-Object { $_ -gt 33.4 }).Count
    mem_pss_kb_first = if ($mem.Count) { $mem[0] } else { 0 }; mem_pss_kb_max = if ($mem.Count) { ($mem | Measure-Object -Maximum).Maximum } else { 0 }
    mem_pss_kb_last = if ($mem.Count) { $mem[-1] } else { 0 }
    battery_temp_c_first = if ($temps.Count) { $temps[0] } else { $null }; battery_temp_c_max = if ($temps.Count) { ($temps | Measure-Object -Maximum).Maximum } else { $null }
    error_lines = @(Get-Content (Join-Path $OutDir "errors_and_graphics.txt")).Count
}
$report | ConvertTo-Json | Set-Content (Join-Path $OutDir "summary.json") -Encoding utf8
$report | ConvertTo-Json
Write-Host "Capture saved in $OutDir (summary.json, device.txt, logcat_*.txt, errors_and_graphics.txt, meminfo_end.txt, gfxinfo_end.txt)"
if (-not $layer) { Write-Host "WARNING: SurfaceFlinger layer of the game not found; frame stats are empty. Use the perf-probe APK (docs) instead." }
