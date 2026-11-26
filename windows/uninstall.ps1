# Removes huss from Windows: the button, the startup item, the Claude Code hooks and %USERPROFILE%\.claude\huss.
# Run:  powershell -ExecutionPolicy Bypass -File windows\uninstall.ps1
$Dir      = Join-Path $env:USERPROFILE '.claude\huss'
$Settings = Join-Path $env:USERPROFILE '.claude\settings.json'
$Startup  = Join-Path ([Environment]::GetFolderPath('Startup')) 'huss.vbs'
$Utf8     = New-Object System.Text.UTF8Encoding($false)

foreach ($f in 'button.pid', 'loop.pid') {
    $p = Join-Path $Dir $f
    if (Test-Path $p) { Stop-Process -Id ([int](Get-Content $p -Raw).Trim()) -Force -ErrorAction SilentlyContinue }
}
Remove-Item $Startup -Force -ErrorAction SilentlyContinue

if (Test-Path $Settings) {
    $s = Get-Content $Settings -Raw | ConvertFrom-Json
    if ($s.hooks) {
        foreach ($ev in @($s.hooks.PSObject.Properties.Name)) {
            $kept = @($s.hooks.$ev | Where-Object { $_ -and (($_ | ConvertTo-Json -Depth 20 -Compress) -notmatch 'huss/huss\.') })
            if ($kept.Count -gt 0) { $s.hooks | Add-Member -NotePropertyName $ev -NotePropertyValue $kept -Force }
            else { $s.hooks.PSObject.Properties.Remove($ev) }
        }
        [IO.File]::WriteAllText($Settings, ($s | ConvertTo-Json -Depth 100), $Utf8)
        Write-Host "Removed huss hooks from $Settings"
    }
}

Remove-Item $Dir -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "huss is uninstalled."
