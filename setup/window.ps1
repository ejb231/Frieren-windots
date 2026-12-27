# The installer window. It only collects choices, install.ps1 does the work.
param([string]$HomeDir = $HOME, [string]$AppData = $env:APPDATA)
$Registry = 'HKCU:'
. "$PSScriptRoot\common.ps1"
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$xaml = Read-Text "$PSScriptRoot\window.xaml"
$window = [Windows.Markup.XamlReader]::Parse($xaml)
$window.Title = $ThemeName
$ui = @{}
foreach ($m in [regex]::Matches($xaml, 'x:Name="(\w+)"')) {
    $e = $window.FindName($m.Groups[1].Value)
    if ($e) { $ui[$m.Groups[1].Value] = $e }
}

$installed = [bool](Read-Setting 'theme')
$pick = @{ Mode = 'install'; Wallpaper = ''; Apps = $false }
$at = 0
$task = $null
$pages = @()

function New-Text($text, $style) {
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $text
    if ($style) { $t.Style = $window.FindResource($style) }
    $t
}

function New-Image($file, $width) {
    $b = New-Object Windows.Media.Imaging.BitmapImage
    $b.BeginInit()
    $b.CacheOption = 'OnLoad'
    $b.DecodePixelWidth = $width
    $b.UriSource = [Uri]$file
    $b.EndInit()
    $b.Freeze()
    $b
}

function New-Label($title, $about) {
    $s = New-Object Windows.Controls.StackPanel
    $h = New-Text $title
    $h.FontWeight = 'Bold'
    [void]$s.Children.Add($h)
    $a = New-Text $about 'Small'
    $a.Margin = '0,3,0,0'
    [void]$s.Children.Add($a)
    $s
}

function New-Card($group, $tag, $content) {
    $r = New-Object Windows.Controls.RadioButton
    $r.Style = $window.FindResource('Card')
    $r.GroupName = $group
    $r.Tag = $tag
    $r.Content = $content
    $r
}

function New-Button($text, $tag, $on) {
    $b = New-Object Windows.Controls.Button
    $b.Style = $window.FindResource('Ghost')
    $b.Content = $text
    $b.Tag = $tag
    $b.Add_Click($on)
    $b.HorizontalAlignment = 'Left'
    $b
}

function Add-Block($title, $lines) {
    $h = New-Text $title 'H2'
    $h.Margin = '0,0,0,6'
    [void]$ui.DoneList.Children.Add($h)
    foreach ($l in $lines) {
        $t = New-Text $l
        $t.Margin = '0,1,0,1'
        [void]$ui.DoneList.Children.Add($t)
    }
    $ui.DoneList.Children[$ui.DoneList.Children.Count - 1].Margin = '0,1,0,18'
}

# ---- colours from the bar's stylesheet, picture from the wallpaper
$css = [regex]::Replace((Read-Text "$Src\yasb\styles.css"), '(?s)/\*.*?\*/', '')
foreach ($p in @(
    @('Bg', 'background'),
    @('Panel', 'background2'),
    @('Line', 'border'),
    @('Text', 'text'),
    @('Muted', 'subtext'),
    @('Accent', 'accent'),
    @('OnAccent', 'accentText')
)) {
    $v = [regex]::Matches($css, "--$($p[1])\s*:\s*(#[0-9A-Fa-f]{6})")
    if ($v.Count) {
        $window.Resources[$p[0]] = [Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString($v[$v.Count - 1].Groups[1].Value))
    }
}

function Show-Art($file) {
    $ui.ArtBack.Source = $ui.ArtFront.Source
    $ui.ArtFront.Source = New-Image $file 1200
    $fade = New-Object Windows.Media.Animation.DoubleAnimation 0, 1, ([Windows.Duration][TimeSpan]::FromMilliseconds(350))
    $ui.ArtFront.BeginAnimation([Windows.UIElement]::OpacityProperty, $fade)
}

# ---- pages
$titles = @{
    Home   = "$ThemeName is installed", 'What would you like to do?'
    Walls  = $ThemeName, 'Pick a wallpaper to start with. It can be changed later from the bar.'
    Remove = "Remove $ThemeName", 'Puts Windows back to how it looked before.'
    Run    = 'Installing', 'This takes a few minutes. Say yes when Windows asks for permission.'
    Done   = 'Done', ''
}

$trail = @{ Home = 'Start'; Walls = 'Wallpaper'; Remove = 'Remove'; Run = 'Progress'; Done = 'Finish' }

function Show-Page {
    $script:pages = @(if ($installed) { 'Home' }) + $(switch ($pick.Mode) {
        'install' { 'Walls', 'Run', 'Done' }
        'repair' { 'Run', 'Done' }
        'remove' { 'Remove', 'Run', 'Done' }
    })
    $name = $pages[$at]
    foreach ($k in $titles.Keys) { $ui["Page$k"].Visibility = if ($k -eq $name) { 'Visible' } else { 'Collapsed' } }
    $ui.Head.Text = $titles[$name][0]
    $ui.Sub.Text = $titles[$name][1]
    $ui.Logo.Visibility = $ui.ArtDim.Visibility = if ($name -in 'Home', 'Done') { 'Visible' } else { 'Collapsed' }
    $ui.Trail.Children.Clear()
    for ($i = 0; $i -lt $pages.Count; $i++) {
        $t = New-Text $trail[$pages[$i]]
        $t.Margin = '0,2,0,2'
        if ($i -eq $at) {
            $t.FontWeight = 'Bold'
        } else {
            $t.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'Muted')
        }
        [void]$ui.Trail.Children.Add($t)
    }
    $ui.Back.Visibility = if ($at -eq 0 -or $name -in 'Run', 'Done') { 'Hidden' } else { 'Visible' }
    $ui.Next.Visibility = if ($name -in 'Home', 'Run') { 'Hidden' } else { 'Visible' }
    $ui.Next.Content = switch ($name) {
        'Walls' { 'Install' }
        'Remove' { 'Remove' }
        default { 'Close' }
    }
    if ($name -eq 'Run') { Start-Run } elseif ($name -eq 'Done') { Show-Done }
}

function Step-To($n) {
    $script:at = $n
    Show-Page
}

foreach ($x in @(
    @('repair', 'Repair', 'Installs it again and keeps the wallpaper'),
    @('install', 'Install again', 'With another wallpaper'),
    @('remove', 'Remove', 'Go back to how it was before')
)) {
    $b = New-Card 'home' $x[0] (New-Label $x[1] $x[2])
    $b.Add_Click({
        $pick.Mode = $this.Tag
        $this.IsChecked = $false
        Step-To 1
    })
    [void]$ui.PageHome.Children.Add($b)
}

foreach ($f in Get-ChildItem "$Src\wallpapers" -File | Sort-Object { $_.BaseName -ne 'default' }, Name) {
    $box = New-Object Windows.Controls.Border
    $box.Width = 292
    $box.Height = 164
    $box.CornerRadius = '6'
    $b = New-Object Windows.Media.ImageBrush (New-Image $f.FullName 400)
    $b.Stretch = 'UniformToFill'
    $box.Background = $b
    $r = New-Card 'wall' $(if ($f.BaseName -eq 'default') { '' } else { $f.Name }) $box
    $r.Padding = '4'
    $r.Margin = '0,0,8,8'
    $r.Add_Checked({
        $pick.Wallpaper = $this.Tag
        Show-Art (Get-Wall $this.Tag)
    })
    [void]$ui.WallList.Children.Add($r)
    if ($f.BaseName -eq 'default') { $r.IsChecked = $true }
}

foreach ($l in @(
    'The bar goes away and the Windows taskbar comes back.',
    'Colours, wallpaper and settings go back to what they were.',
    'The Start menu, notifications and windows look normal again.'
)) {
    $t = New-Text $l
    $t.Margin = '0,0,0,8'
    [void]$ui.PageRemove.Children.Add($t)
}

$box = New-Object Windows.Controls.CheckBox
$box.Style = $window.FindResource('Switch')
$box.Content = New-Label 'Uninstall the apps too' 'Only the ones this installer added'
$box.Margin = '0,12,0,0'
$box.Add_Click({ $pick.Apps = [bool]$this.IsChecked })
[void]$ui.PageRemove.Children.Add($box)

# ---- run install.ps1 and follow its output
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(250)
$log = "$env:TEMP\desktop-theme-install.log"
$lines = @{}
$current = ''
$failed = ''
$todo = @()
$read = 0
function Set-Line($name, $mark) { if ($lines[$name]) { $lines[$name].Text = "$mark  $name" } }

function Start-Run {
    if ($pick.Mode -eq 'remove') {
        $ui.Head.Text = 'Removing'
        $ui.Sub.Text = 'Say yes when Windows asks for permission.'
    }
    $a = @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\install.ps1`"", '-FromWindow',
        '-HomeDir', "`"$HomeDir`"", '-AppData', "`"$AppData`"")
    if ($pick.Mode -eq 'remove') {
        $a += '-Remove'
        if ($pick.Apps) { $a += '-Apps' }
    } else {
        $a += '-Run'
        if ($pick.Mode -eq 'install') { $a += '-Wallpaper', "`"$(Split-Path (Get-Wall $pick.Wallpaper) -Leaf)`"" }
    }
    $ui.Shut.IsEnabled = $false
    [IO.File]::WriteAllText($log, '')
    $script:task = Start-Process powershell.exe -ArgumentList $a -WindowStyle Hidden -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    $null = $task.Handle
    $timer.Start()
}

function Read-Run {
    $s = New-Object IO.FileStream $log, 'Open', 'Read', 'ReadWrite'
    try {
        [void]$s.Seek($script:read, 'Begin')
        $r = New-Object IO.StreamReader $s, ([Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage))
        $t = $r.ReadToEnd()
    } finally {
        $s.Dispose()
    }
    $n = $t.LastIndexOf("`n") + 1
    if (-not $n) { return }
    $script:read += $r.CurrentEncoding.GetByteCount($t.Substring(0, $n))
    foreach ($l in $t.Substring(0, $n) -split "`r?`n") {
        if ($l -match '^::step (.+)$') {
            Set-Line $current ([char]0x2713)
            $script:current = $Matches[1]
            $x = New-Text ''
            $x.Margin = '0,3,0,3'
            $x.FontSize = 14
            $lines[$current] = $x
            [void]$ui.RunSteps.Children.Add($x)
            Set-Line $current ([char]0x2192)
        } elseif ($l -match '^::todo (.+)$') {
            $script:todo += $Matches[1]
        } elseif ($l -match '^::failed (.+)$') {
            $script:failed = $Matches[1]
        } elseif ($l.Trim() -and $l -notmatch '^\s*[-\\|/]\s*$' -and $l -notmatch '[\u2588\u2592]') {
            $ui.Log.AppendText($l.Trim() + "`n")
            $ui.Log.ScrollToEnd()
        }
    }
}

$timer.Add_Tick({
    try {
        $over = $task.HasExited
        Read-Run
        if (-not $over) { return }
        $timer.Stop()
        $ui.Shut.IsEnabled = $true
        if ($task.ExitCode -ne 0 -and -not $failed) { $script:failed = "$(Get-Content "$log.err" -TotalCount 3)" }
    } catch {
        $timer.Stop()
        $ui.Shut.IsEnabled = $true
        $script:failed = "$_"
    }
    Step-To ($pages.Count - 1)
})
$ui.LogButton.Add_Click({
    $show = $ui.LogBox.Visibility -ne 'Visible'
    $ui.LogBox.Visibility = if ($show) { 'Visible' } else { 'Collapsed' }
    $this.Content = if ($show) { 'Hide log' } else { 'Show log' }
})

function Show-Done {
    $d = $ui.DoneList
    $d.Children.Clear()
    if ($failed) {
        $ui.Head.Text = 'It stopped'
        Add-Block 'What went wrong' $failed
        [void]$d.Children.Add((New-Button 'Open the log' $log { Start-Process notepad.exe "`"$($this.Tag)`"" }))
        return
    }
    if ($todo) { Add-Block 'Left to do' $todo }
    if ($pick.Mode -eq 'remove') {
        $ui.Head.Text = 'Removed'
    } else {
        $labels = @(Get-ChildItem "$PSScriptRoot\windhawk" -Filter *.json | ForEach-Object {
            (Read-Text $_.FullName | ConvertFrom-Json).label
        })
        $steps = @('1. Open Windhawk.', '2. Find each of these under Explore and install it:')
        $steps += $labels | ForEach-Object { "      $_" }
        $steps += '3. Come back here and press Load settings.'
        Add-Block 'Last step: Windhawk' $steps
        $row = New-Object Windows.Controls.StackPanel
        $row.Orientation = 'Horizontal'
        $b = New-Button 'Open Windhawk' '' {
            if (Test-Path 'C:\Program Files\Windhawk\windhawk.exe') {
                Start-Process 'C:\Program Files\Windhawk\windhawk.exe'
            } else {
                $note.Text = 'Windhawk is not installed.'
            }
        }
        $b.Margin = '0,0,8,0'
        [void]$row.Children.Add($b)
        $script:note = New-Text '' 'Small'
        $note.Margin = '0,8,0,18'
        [void]$row.Children.Add((New-Button 'Load settings' '' {
            $x = @(powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\windhawk.ps1")
            $note.Text = if ($x -match '^not loaded') {
                'Windows did not get permission. Press it again and say yes.'
            } elseif ($x) {
                "Still to install: $(($x -replace '^.*?: ', '') -join ', ')"
            } else {
                'All loaded. Now restart.'
            }
        }))
        [void]$d.Children.Add($row)
        [void]$d.Children.Add($note)
    }
    Add-Block 'Restart' 'Everything is in place after a restart.'
    [void]$d.Children.Add((New-Button 'Restart now' '' { Restart-Computer }))
}

$ui.Name.Text = $ThemeName
if (Test-Path "$Src\icon.png") { $ui.Logo.Source = New-Image "$Src\icon.png" 500 }
$ui.Shut.Add_Click({ $window.Close() })
$ui.Back.Add_Click({ Step-To ($at - 1) })
$ui.Next.Add_Click({ if ($pages[$at] -eq 'Done') { $window.Close() } else { Step-To ($at + 1) } })
$ui.Art.Add_MouseLeftButtonDown({ $window.DragMove() })
$window.Add_Closing({ if ($task -and -not $task.HasExited) { $_.Cancel = $true } })
Add-Type 'using System; using System.Runtime.InteropServices; public class Corner { [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int s); }'
# round corners
$window.Add_SourceInitialized({
    $v = 2
    [void][Corner]::DwmSetWindowAttribute((New-Object Windows.Interop.WindowInteropHelper $window).Handle, 33, [ref]$v, 4)
})
Show-Page
[void]$window.ShowDialog()
