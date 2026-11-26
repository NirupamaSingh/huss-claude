# Installs huss on Windows (beta): the huss huss sound while Claude thinks, plus a floating mic.
# Run:  powershell -ExecutionPolicy Bypass -File windows\install.ps1
$ErrorActionPreference = 'Stop'
$Here     = Split-Path -Parent $MyInvocation.MyCommand.Path
$Dir      = Join-Path $env:USERPROFILE '.claude\huss'
$Settings = Join-Path $env:USERPROFILE '.claude\settings.json'
$Startup  = Join-Path ([Environment]::GetFolderPath('Startup')) 'huss.vbs'
$Utf8     = New-Object System.Text.UTF8Encoding($false)
function Step($t) { Write-Host ""; Write-Host $t -ForegroundColor Cyan }

Step "1/4 Copying huss to $Dir"
New-Item -ItemType Directory -Force -Path $Dir | Out-Null
Copy-Item (Join-Path $Here 'huss.ps1') $Dir -Force
Copy-Item (Join-Path $Here 'HussButton.ps1') $Dir -Force
# Use the bundled clip unless you already have your own.
$own = @('mp3', 'm4a', 'wav') | Where-Object { Test-Path (Join-Path $Dir "huss.$_") }
if (-not $own) { Copy-Item (Join-Path (Split-Path $Here) 'sounds\huss.mp3') (Join-Path $Dir 'huss.mp3') -Force }
$labels = Join-Path $Dir 'chat-labels'
if (-not (Test-Path $labels)) {
    $text = "# Names of the button Claude shows while a Chat reply is being written.`n" +
            "# One per line. Check yours with: powershell -File `"$Dir\HussButton.ps1`" -Dump`n" +
            "stop response`nstop generating`nstop streaming`nstop`n"
    [IO.File]::WriteAllText($labels, $text, $Utf8)
}

Step "2/4 Adding Claude Code hooks to $Settings"
New-Item -ItemType Directory -Force -Path (Split-Path $Settings) | Out-Null
if (-not (Test-Path $Settings) -or -not (Get-Content $Settings -Raw).Trim()) { [IO.File]::WriteAllText($Settings, '{}', $Utf8) }
Copy-Item $Settings "$Settings.huss-backup" -Force
$s = Get-Content $Settings -Raw | ConvertFrom-Json
if (-not $s.hooks) { $s | Add-Member -NotePropertyName hooks -NotePropertyValue ([pscustomobject]@{}) -Force }
$huss = ((Join-Path $Dir 'huss.ps1') -replace '\\', '/')
function Ours($arg) {
    [pscustomobject]@{ hooks = @([pscustomobject]@{
        type = 'command'; timeout = 5
        command = "powershell -NoProfile -ExecutionPolicy Bypass -File `"$huss`" $arg" }) }
}
$events = [ordered]@{ UserPromptSubmit = 'start'; Stop = 'stop'; StopFailure = 'stop'; Notification = 'stop'; SessionEnd = 'stop' }
foreach ($ev in $events.Keys) {
    $kept = @($s.hooks.$ev | Where-Object { $_ -and (($_ | ConvertTo-Json -Depth 20 -Compress) -notmatch 'huss/huss\.') })
    $s.hooks | Add-Member -NotePropertyName $ev -NotePropertyValue (@($kept) + @(Ours $events[$ev])) -Force
}
[IO.File]::WriteAllText($Settings, ($s | ConvertTo-Json -Depth 100), $Utf8)
Write-Host "Backup of your old settings: $Settings.huss-backup"

Step "3/4 Starting the button at every login"
$vbs = "Set sh = CreateObject(""WScript.Shell"")`r`n" +
       "sh.Run ""powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """"$Dir\HussButton.ps1"""""", 0, False`r`n"
[IO.File]::WriteAllText($Startup, $vbs, (New-Object System.Text.ASCIIEncoding))

Step "4/4 Starting the button now"
Start-Process wscript.exe -ArgumentList "`"$Startup`""

Write-Host ""
$clip = @('mp3', 'm4a', 'wav') | ForEach-Object { Join-Path $Dir "huss.$_" } | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($clip) { Write-Host "Done. Your sound clip is in place." -ForegroundColor Green }
else {
    Write-Host "Done. No sound clip yet, so you'll hear a robot voice saying 'huss huss huss'." -ForegroundColor Green
    Write-Host "   Add the real one with windows\get-sound.ps1, or drop your own clip at $Dir\huss.mp3"
}
Write-Host ""
Write-Host "- Code tab: works in new Claude Code sessions."
Write-Host "- Chat tab: watched automatically (no permission needed on Windows)."
Write-Host "- The mic floats only while Claude is in front. Click to mute, drag to move."
