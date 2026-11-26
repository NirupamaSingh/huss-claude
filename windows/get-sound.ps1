# Downloads the huss huss clip for your own use and trims it to the chant.
# Needs yt-dlp and ffmpeg:  winget install yt-dlp.yt-dlp Gyan.FFmpeg
# Run:  powershell -ExecutionPolicy Bypass -File windows\get-sound.ps1 [url] [start] [end]
param(
    [string]$Url = 'https://www.youtube.com/watch?v=cQ43lBq5F2M',
    [double]$From = 2.05,
    [double]$To = 3.75
)
$ErrorActionPreference = 'Stop'
foreach ($t in 'yt-dlp', 'ffmpeg') {
    if (-not (Get-Command $t -ErrorAction SilentlyContinue)) { throw "Needs $t. Install with: winget install yt-dlp.yt-dlp Gyan.FFmpeg" }
}
$Dir = Join-Path $env:USERPROFILE '.claude\huss'
New-Item -ItemType Directory -Force -Path $Dir | Out-Null
$tmp = Join-Path $env:TEMP ("huss-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $tmp | Out-Null
& yt-dlp -q -x --audio-format mp3 -o "$tmp\full.%(ext)s" $Url
$inv = [Globalization.CultureInfo]::InvariantCulture
$fadeAt = ($To - $From - 0.05).ToString($inv)
& ffmpeg -v error -y -ss $From.ToString($inv) -to $To.ToString($inv) -i "$tmp\full.mp3" `
    -af "afade=t=in:d=0.03,afade=t=out:st=${fadeAt}:d=0.05" (Join-Path $Dir 'huss.mp3')
Remove-Item $tmp -Recurse -Force
Write-Host "Saved $Dir\huss.mp3. Test it: powershell -File `"$Dir\huss.ps1`" start"
