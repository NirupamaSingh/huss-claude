# HussButton (Windows) - a floating mic that shows only while the Claude app is in front.
#  * Click: mute / unmute.  Drag: move it.  Right-click: menu.
#  * Border glows orange while the huss sound is playing.
#  * Chat tab: watches the Claude window (Windows UI Automation) for its "stop"
#    button, shown while a reply is being written, and plays the sound then.
#  * HussButton.ps1 -Dump prints the buttons it can see in the Claude window,
#    to tune the names in %USERPROFILE%\.claude\huss\chat-labels.
param([switch]$Dump)

$ErrorActionPreference = 'Continue'
$Dir      = Join-Path $env:USERPROFILE '.claude\huss'
$Script   = Join-Path $Dir 'huss.ps1'
$OffFile  = Join-Path $Dir 'off'
$PidFile  = Join-Path $Dir 'loop.pid'
$PosFile  = Join-Path $Dir 'button-pos.txt'
$SelfFile = Join-Path $Dir 'button.pid'
$ClaudeNames = @('claude')   # process name of the Claude desktop app (Claude.exe)

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, UIAutomationClient, UIAutomationTypes

Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class HussWin32 {
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
    public static uint ForegroundPid() { uint p; GetWindowThreadProcessId(GetForegroundWindow(), out p); return p; }
}
'@

function Get-StopLabels {
    $f = Join-Path $Dir 'chat-labels'
    $labels = @()
    if (Test-Path $f) {
        $labels = Get-Content $f | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ -and -not $_.StartsWith('#') }
    }
    if (-not $labels) { $labels = @('stop response', 'stop generating', 'stop streaming', 'stop') }
    return @($labels)
}

if ($Dump) {
    $ae = [System.Windows.Automation.AutomationElement]
    $buttonCond = New-Object System.Windows.Automation.PropertyCondition($ae::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)
    $procs = Get-Process -Name $ClaudeNames -ErrorAction SilentlyContinue
    if (-not $procs) { 'Claude is not running.'; exit 1 }
    foreach ($p in $procs) {
        $pc = New-Object System.Windows.Automation.PropertyCondition($ae::ProcessIdProperty, $p.Id)
        foreach ($w in $ae::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, $pc)) {
            foreach ($b in $w.FindAll([System.Windows.Automation.TreeScope]::Descendants, $buttonCond)) {
                if ($b.Current.Name) { $b.Current.Name }
            }
        }
    }
    exit 0
}

# Only one button at a time.
if (Test-Path $SelfFile) {
    $old = [int](Get-Content $SelfFile -Raw).Trim()
    if ($old -ne $PID) { Stop-Process -Id $old -Force -ErrorAction SilentlyContinue }
}
Set-Content -Path $SelfFile -Value $PID

function Invoke-Huss([string]$arg) {
    Start-Process powershell.exe -WindowStyle Hidden -Wait -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$Script`"", $arg)
}

# ---- The window ----
$win = New-Object System.Windows.Window
$win.WindowStyle = 'None'
$win.AllowsTransparency = $true
$win.Background = 'Transparent'
$win.Topmost = $true
$win.ShowInTaskbar = $false
$win.ShowActivated = $false
$win.ResizeMode = 'NoResize'
$win.Width = 48; $win.Height = 48
$area = [System.Windows.SystemParameters]::WorkArea
$win.Left = $area.Right - 90; $win.Top = $area.Bottom - 170
if (Test-Path $PosFile) {
    $xy = (Get-Content $PosFile -Raw).Trim().Split(',')
    if ($xy.Count -eq 2) { $win.Left = [double]$xy[0]; $win.Top = [double]$xy[1] }
}

$idle = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#2EFFFFFF')
$glow = [System.Windows.Media.Brushes]::Orange
$border = New-Object System.Windows.Controls.Border
$border.CornerRadius = 24
$border.BorderThickness = 1
$border.BorderBrush = $idle
$border.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#D91F1F1F')
$label = New-Object System.Windows.Controls.TextBlock
$label.FontFamily = 'Segoe UI Emoji'
$label.FontSize = 22
$label.HorizontalAlignment = 'Center'
$label.VerticalAlignment = 'Center'
$border.Child = $label
$border.ToolTip = 'huss: click to mute or unmute, drag to move, right-click for more'
$win.Content = $border

function Update-Icon {
    $muted = Test-Path $OffFile
    $label.Text = if ($muted) { [char]::ConvertFromUtf32(0x1F507) } else { [char]::ConvertFromUtf32(0x1F3A4) }
    $win.Opacity = if ($muted) { 0.55 } else { 1 }
    if ((Test-Path $PidFile) -and -not $muted) {
        $border.BorderThickness = 2
        $border.BorderBrush = if ($border.BorderBrush -eq $glow) { $idle } else { $glow }
    } else {
        $border.BorderThickness = 1
        $border.BorderBrush = $idle
    }
}

function Switch-Mute {
    if (Test-Path $OffFile) { Invoke-Huss 'unmute' } else { Invoke-Huss 'mute' }
    Update-Icon
}

# Never take focus, and stay out of Alt+Tab.
$win.Add_SourceInitialized({
    $h = (New-Object System.Windows.Interop.WindowInteropHelper($win)).Handle
    $ex = [HussWin32]::GetWindowLong($h, -20)
    [void][HussWin32]::SetWindowLong($h, -20, $ex -bor 0x08000000 -bor 0x80)
})

# Click toggles; drag moves.
$border.Add_MouseLeftButtonDown({
    $x = $win.Left; $y = $win.Top
    $win.DragMove()
    if ([math]::Abs($win.Left - $x) + [math]::Abs($win.Top - $y) -gt 3) {
        Set-Content -Path $PosFile -Value ("{0},{1}" -f [int]$win.Left, [int]$win.Top)
    } else {
        Switch-Mute
    }
})

# Right-click menu.
$menu = New-Object System.Windows.Controls.ContextMenu
$miMute = New-Object System.Windows.Controls.MenuItem
$miMute.Add_Click({ Switch-Mute })
$miPlay = New-Object System.Windows.Controls.MenuItem
$miPlay.Header = 'Play it now'
$miPlay.Add_Click({ Invoke-Huss 'start' })
$miQuit = New-Object System.Windows.Controls.MenuItem
$miQuit.Header = 'Quit huss'
$miQuit.Add_Click({ $win.Close() })
[void]$menu.Items.Add($miMute); [void]$menu.Items.Add($miPlay)
[void]$menu.Items.Add((New-Object System.Windows.Controls.Separator)); [void]$menu.Items.Add($miQuit)
$menu.Add_Opened({ $miMute.Header = if (Test-Path $OffFile) { 'Unmute huss' } else { 'Mute huss' } })
$border.ContextMenu = $menu

# Show only while Claude (or this button's own menu) is in front.
$claudePids = @{}
$visTimer = New-Object System.Windows.Threading.DispatcherTimer
$visTimer.Interval = [TimeSpan]::FromMilliseconds(400)
$visTimer.Add_Tick({
    $fg = [int][HussWin32]::ForegroundPid()
    $name = (Get-Process -Id $fg -ErrorAction SilentlyContinue).ProcessName
    $show = ($ClaudeNames -contains "$name".ToLower()) -or ($fg -eq $PID) -or $menu.IsOpen
    $win.Visibility = if ($show) { 'Visible' } else { 'Hidden' }
})
$iconTimer = New-Object System.Windows.Threading.DispatcherTimer
$iconTimer.Interval = [TimeSpan]::FromMilliseconds(350)
$iconTimer.Add_Tick({ Update-Icon })

# ---- Chat tab watcher, on its own thread so the button never stutters ----
$watcher = [PowerShell]::Create()
[void]$watcher.AddScript({
    param($ClaudeNames, $Script, $LabelFile)
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $ae = [System.Windows.Automation.AutomationElement]
    $flags = [System.Windows.Automation.PropertyConditionFlags]::IgnoreCase
    $was = $false
    while ($true) {
        try {
            $labels = @()
            if (Test-Path $LabelFile) {
                $labels = Get-Content $LabelFile | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') }
            }
            if (-not $labels) { $labels = @('stop response', 'stop generating', 'stop streaming', 'stop') }
            $nameConds = @($labels | ForEach-Object { New-Object System.Windows.Automation.PropertyCondition($ae::NameProperty, $_, $flags) })
            $nameCond = if ($nameConds.Count -eq 1) { $nameConds[0] } else { New-Object System.Windows.Automation.OrCondition(,[System.Windows.Automation.Condition[]]$nameConds) }
            $btnCond = New-Object System.Windows.Automation.PropertyCondition($ae::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)
            $cond = New-Object System.Windows.Automation.AndCondition($btnCond, $nameCond)
            $now = $false
            foreach ($p in (Get-Process -Name $ClaudeNames -ErrorAction SilentlyContinue)) {
                $pc = New-Object System.Windows.Automation.PropertyCondition($ae::ProcessIdProperty, $p.Id)
                foreach ($w in $ae::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, $pc)) {
                    if ($w.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $cond)) { $now = $true; break }
                }
                if ($now) { break }
            }
            if ($now -and -not $was) {
                Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @(
                    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$Script`"", 'poke')
            }
            $was = $now
        } catch { }
        Start-Sleep -Milliseconds 1000
    }
}).AddArgument($ClaudeNames).AddArgument($Script).AddArgument((Join-Path $Dir 'chat-labels'))
$watchHandle = $watcher.BeginInvoke()

$app = New-Object System.Windows.Application
$app.ShutdownMode = "OnExplicitShutdown"
$win.Add_Closed({
    $watcher.Stop()
    $app.Shutdown()
    Remove-Item $SelfFile -Force -ErrorAction SilentlyContinue
})

Update-Icon
$visTimer.Start(); $iconTimer.Start()
$win.Show()
$win.Visibility = "Hidden"
[void]$app.Run()
