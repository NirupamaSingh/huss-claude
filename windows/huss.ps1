# huss (Windows) - plays the huss huss sound while Claude is thinking.
# Usage: huss.ps1 start | poke | stop | mute | unmute | status
#   start  restart the sound (used by Claude Code hooks)
#   poke   start only if nothing is playing (used by the floating button for Chat)
param([string]$Action = 'status')

$Dir     = Join-Path $env:USERPROFILE '.claude\huss'
$PidFile = Join-Path $Dir 'loop.pid'
$OffFile = Join-Path $Dir 'off'

function Get-Times {
    if ($env:HUSS_TIMES) { return [int]$env:HUSS_TIMES }
    $f = Join-Path $Dir 'times'
    if (Test-Path $f) { return [int](Get-Content $f -Raw).Trim() }
    return 2
}

function Test-Playing {
    if (-not (Test-Path $PidFile)) { return $false }
    $id = [int](Get-Content $PidFile -Raw).Trim()
    return [bool](Get-Process -Id $id -ErrorAction SilentlyContinue)
}

function Stop-Huss {
    if (Test-Path $PidFile) {
        $id = [int](Get-Content $PidFile -Raw).Trim()
        Stop-Process -Id $id -Force -ErrorAction SilentlyContinue
        Remove-Item $PidFile -Force -ErrorAction SilentlyContinue
    }
}

function Start-Huss {
    if (Test-Path $OffFile) { return }
    Stop-Huss
    $p = Start-Process powershell.exe -WindowStyle Hidden -PassThru -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", 'loop')
    Set-Content -Path $PidFile -Value $p.Id
}

function Invoke-Loop {
    $clip = @('mp3', 'm4a', 'wav') | ForEach-Object { Join-Path $Dir "huss.$_" } |
        Where-Object { Test-Path $_ } | Select-Object -First 1
    $times = Get-Times
    $wmp = $null
    if ($clip) { try { $wmp = New-Object -ComObject WMPlayer.OCX } catch { $wmp = $null } }
    for ($i = 0; $i -lt $times; $i++) {
        if ($wmp) {
            $wmp.URL = $clip
            $wmp.controls.play()
            Start-Sleep -Milliseconds 300
            while ($wmp.playState -ne 1 -and $wmp.playState -ne 10) { Start-Sleep -Milliseconds 50 }  # 1 stopped, 10 ready
        } else {
            Add-Type -AssemblyName System.Speech
            $voice = New-Object System.Speech.Synthesis.SpeechSynthesizer
            $voice.Rate = 3
            $voice.Speak('huss huss huss')
        }
    }
    if ((Test-Path $PidFile) -and ((Get-Content $PidFile -Raw).Trim() -eq "$PID")) {
        Remove-Item $PidFile -Force -ErrorAction SilentlyContinue
    }
}

New-Item -ItemType Directory -Force -Path $Dir | Out-Null
switch ($Action) {
    'start'  { Start-Huss }
    'poke'   { if (-not (Test-Playing)) { Start-Huss } }
    'stop'   { Stop-Huss }
    'mute'   { New-Item -ItemType File -Force -Path $OffFile | Out-Null; Stop-Huss }
    'unmute' { Remove-Item $OffFile -Force -ErrorAction SilentlyContinue }
    'status' { if (Test-Path $OffFile) { 'muted' } else { 'on' } }
    'loop'   { Invoke-Loop }
    default  { Write-Error 'usage: huss.ps1 start|poke|stop|mute|unmute|status'; exit 1 }
}
exit 0
