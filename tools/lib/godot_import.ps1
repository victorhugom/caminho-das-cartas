<#
.SYNOPSIS
  Runs `godot --headless --import --quit` in a testbed WITHOUT depending on the process exiting by itself.
.DESCRIPTION
  Godot 4.7.2 (Steam build) finishes the import (the progress log ends with "[ DONE ] loading_editor_layout") and then
  never exits: the process sits idle until a timeout. Measured M4.1 (docs/ai-dev-environment/technical-backlog.md):
  it happens with and without the godot_mcp addon, with and without the version-control autoload, with no plugin
  at all, with and without --quit. `--editor --quit-after N` exits but does NOT finish the import of a fresh copy
  (130 of ~14000 cache files), so it is not a replacement.
  This helper keeps the original criteria: the import counts as done ONLY when that final marker was printed. After
  the marker the process gets $GraceSec seconds to exit by itself; then it is stopped (it is our own child process).
  No marker before $TimeoutSec = a real failure/hang, reported as exit code 124 exactly like before.
.OUTPUTS
  [int] 0 = import finished (process exited, or was stopped after the marker); 124 = no completion marker in time;
  otherwise the exit code of Godot.
#>
function Invoke-GodotImport {
    param(
        [Parameter(Mandatory)][string]$Godot,
        [Parameter(Mandatory)][string]$Project,
        [Parameter(Mandatory)][string]$StdoutLog,
        [Parameter(Mandatory)][string]$StderrLog,
        [int]$TimeoutSec = 240,
        [int]$GraceSec = 15
    )
    $p = Start-Process -FilePath $Godot -ArgumentList @("--headless", "--path", "`"$Project`"", "--import", "--quit") `
        -NoNewWindow -PassThru -RedirectStandardOutput $StdoutLog -RedirectStandardError $StderrLog
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $markerAt = $null
    while (-not $p.HasExited) {
        Start-Sleep -Milliseconds 500
        if ($null -eq $markerAt) {
            $text = ""
            try {
                $fs = [IO.File]::Open($StdoutLog, "Open", "Read", "ReadWrite")
                try { $text = (New-Object IO.StreamReader($fs)).ReadToEnd() } finally { $fs.Dispose() }
            } catch { }
            $clean = $text -replace "\x1b\[[0-9;]*m", ""
            if ($clean -match "\[ DONE \]\s+loading_editor_layout") { $markerAt = $sw.Elapsed.TotalSeconds }
        } elseif (($sw.Elapsed.TotalSeconds - $markerAt) -ge $GraceSec) {
            Stop-Process -Id $p.Id -Force
            Write-Host ("[import] finished in {0:N0} s; Godot did not exit by itself (known 4.7.2 headless --import hang), stopped after {1} s" -f $markerAt, $GraceSec)
            return 0
        }
        if ($sw.Elapsed.TotalSeconds -ge $TimeoutSec) {
            Stop-Process -Id $p.Id -Force
            Write-Host "[import] TIMEOUT after $TimeoutSec s without the completion marker"
            return 124
        }
    }
    $p.WaitForExit()
    return [int]$p.ExitCode
}
