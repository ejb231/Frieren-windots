# Puts a theme on a normal Windows 11 desktop: bar, launcher, Windhawk styles, colours, wallpaper.
#   install.ps1                              opens the window
#   install.ps1 -Run [-Wallpaper file]       no window
#   install.ps1 -Remove [-Apps]              take it out again, -Apps also uninstalls the apps it added
#   -FilesOnly                               files only: no apps, no admin, no Windows settings
param(
    [switch]$Run,
    [string]$Wallpaper,
    [switch]$FilesOnly,
    [switch]$Remove,
    [switch]$Apps,
    [switch]$FromWindow,
    [string]$HomeDir = $HOME,
    [string]$AppData = $env:APPDATA,
    [string]$Registry = 'HKCU:'
)
if (-not ($Run -or $Remove)) {
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\window.ps1`"",
        '-HomeDir', "`"$HomeDir`"", '-AppData', "`"$AppData`"")
    return
}

. "$PSScriptRoot\common.ps1"
$backup = "$Dir\backups\$(Get-Date -f 'yyyy-MM-dd-HHmmss')"
$todo = New-Object Collections.ArrayList
$system = $Real -and -not $FilesOnly
$Yasb = 'C:\Program Files\YASB\yasb.exe'
$Flow = "$env:LOCALAPPDATA\FlowLauncher\Flow.Launcher.exe"
$ThideUrl = 'https://github.com/amnweb/thide/releases/download/v0.1.3/thide-0.1.3-x64-portable.zip'
$Thide = "$Dir\thide\thide.exe"

# ---- messages

function Step($t) { if ($FromWindow) { Write-Host "::step $t" } else { Write-Host "`n$t" -ForegroundColor White } }
function Say($t) { Write-Host "  $t" }

function Todo($t) {
    [void]$todo.Add($t)
    if ($FromWindow) { Write-Host "::todo $t" } else { Write-Host "  $t" -ForegroundColor Yellow }
}

# ---- notes and backups

# Notes in settings, so Remove can undo everything. Only the first install writes down what was there before.
#   originals: file|backup    windows: path|name|kind|old value    wallpaper: the old one    apps: what winget installed
function Read-Notes($n) {
    $x = Read-Setting $n
    if ($x) { $x -split "`n" }
}

function Write-Notes($n, $lines) { Write-Text "$Dir\settings\$n.txt" (@($lines | Where-Object { $_ }) -join "`n") }
function Add-Note($n, $line) { Write-Notes $n (@(Read-Notes $n) + $line) }

function Backup($p) {
    if (-not (Test-Path -LiteralPath $p)) { return '' }
    $b = Join-Path $backup ($p -replace '^[A-Za-z]:\\', '')
    if (Test-Path -LiteralPath $b) { return $b }
    New-Item -ItemType Directory -Force (Split-Path $b) | Out-Null
    Copy-Item -LiteralPath $p $b
    $b
}

function Remember($file) {
    $b = Backup $file
    if (-not (@(Read-Notes 'originals') | Where-Object { $_.Split('|')[0] -eq $file })) {
        Add-Note 'originals' "$file|$b"
    }
}

function Put($from, $to) {
    Remember $to
    New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
    Copy-Item -LiteralPath $from $to -Force
    Say $to
}

function Set-Reg($path, $name, $value, $kind) {
    if ($kind -eq 'Binary' -and $value -is [string]) { $value = [byte[]]($value -split ',') }
    if (-not (Test-Path $path)) { New-Item $path -Force | Out-Null }
    Set-ItemProperty $path $name $value -Type $kind
}

# ---- Windows and other programs

function Invoke-Admin($file, $arguments) {
    $p = try {
        Start-Process powershell -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$file`" $arguments"
    } catch {
        throw 'Windows did not get permission. Run this again and say yes when it asks.'
    }
    if ($p.ExitCode -ne 0) { throw 'The part that needs permission did not work. Restart the PC and run this again.' }
}

function Stop-Flow { # it writes its settings when it closes, so it has to be closed while they change
    $p = if ($Real) { Get-Process Flow.Launcher -ErrorAction SilentlyContinue | Select-Object -First 1 }
    if ($p) {
        $p.Path
        Stop-Process -Id $p.Id -Force
        Start-Sleep 1
    }
}

function Stop-Thide { # asked nicely, because it only gives the taskbar back when it closes by itself
    $p = if ($Real) { Get-Process thide -ErrorAction SilentlyContinue | Select-Object -First 1 }
    if ($p) {
        & $p.Path stop | Out-Null
        [void]$p.WaitForExit(5000)
    }
}

function Send-Change { # open programs change along
    if (-not $Real) { return }
    if (-not ('ThemeApi' -as [type])) {
        Add-Type 'using System; using System.Runtime.InteropServices; public class ThemeApi { [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr SendMessageTimeout(IntPtr h, uint m, IntPtr w, string l, uint f, uint t, out IntPtr r); [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int SystemParametersInfo(int a, int b, string c, int d); }'
    }
    $r = [IntPtr]::Zero
    [void][ThemeApi]::SendMessageTimeout([IntPtr]0xffff, 0x1A, [IntPtr]::Zero, 'ImmersiveColorSet', 2, 1000, [ref]$r)
}

function Set-Wallpaper($file) {
    if ($Real -and $file -and (Test-Path -LiteralPath $file)) {
        [void][ThemeApi]::SystemParametersInfo(0x14, 0, $file, 3)
    }
}

# ---- the steps, in the order they run (see the end of this file)

function Install-Apps {
    Step 'Apps'
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw 'winget is missing. Open the Microsoft Store, update App Installer, then run this again.'
    }
    $json = "$env:TEMP\desktop-theme-apps.json"
    winget export -o $json --accept-source-agreements --disable-interactivity *> $null
    $have = if (Test-Path $json) {
        (Get-Content $json -Raw | ConvertFrom-Json).Sources.Packages.PackageIdentifier
    } else {
        @()
    }
    foreach ($line in Get-Content "$PSScriptRoot\packages.txt") {
        $id, $version = $line.Trim() -split ' '
        if (-not $id -or $id -like '#*' -or $have -contains $id) { continue }
        Say $id
        $pin = if ($version) { '--version', $version } else { @() }
        winget install --id $id -e @pin --source winget --accept-source-agreements --accept-package-agreements --disable-interactivity |
            Out-Host
        # those two mean: already installed
        if ($LASTEXITCODE -eq 0) {
            Add-Note 'apps' $id
        } elseif ($LASTEXITCODE -notin -1978335189, -1978335135) {
            Todo "$id did not install. Run this again to retry."
        }
    }
    # never hide the taskbar without it
    if (-not (Test-Path $Yasb)) {
        throw 'The bar (YASB) did not install. Check the internet connection and run this again.'
    }
    if (-not (Test-Path $Thide)) {
        [Net.ServicePointManager]::SecurityProtocol = 'Tls12'
        Invoke-WebRequest $ThideUrl -OutFile "$env:TEMP\thide.zip" -UseBasicParsing
        Expand-Archive "$env:TEMP\thide.zip" (Split-Path $Thide) -Force
        Say 'thide'
    }
}

function Install-Files {
    Step 'Files'
    $old = Read-Setting 'theme'
    if ($old -and $old -ne $ThemeName -and (Test-Path "$Dir\theme")) {
        New-Item -ItemType Directory -Force $backup | Out-Null
        Move-Item "$Dir\theme" "$backup\old-theme"
    }
    New-Item -ItemType Directory -Force "$Dir\theme" | Out-Null
    Copy-Item "$Src\*" "$Dir\theme" -Recurse -Force
    Copy-Item "$PSScriptRoot\start.ps1" $Dir -Force
    if (-not (Test-Path "$Dir\ShellWait.dll")) {
        Add-Type -TypeDefinition (Read-Text "$PSScriptRoot\ShellWait.cs") -OutputAssembly "$Dir\ShellWait.dll" -OutputType Library
    }
    # The bar. It needs full paths for pictures.
    Put "$Src\yasb\styles.css" "$HomeDir\.config\yasb\styles.css"
    $to = "$HomeDir\.config\yasb\config.yaml"
    Remember $to
    Write-Text $to (Read-Text "$Src\yasb\config.yaml").Replace('~/.config/desktop-theme', "$($HomeDir.Replace('\', '/'))/.config/desktop-theme")
    Say $to
    # Flow Launcher. Its own settings stay, ours go on top.
    $was = Stop-Flow
    $data = "$AppData\FlowLauncher"
    foreach ($f in Get-ChildItem "$PSScriptRoot\flow\Plugins" -Recurse -File) {
        Put $f.FullName "$data\Settings\Plugins$($f.FullName.Substring("$PSScriptRoot\flow\Plugins".Length))"
    }
    if (Test-Path "$Src\flow.xaml") { Put "$Src\flow.xaml" "$data\Themes\$ThemeName.xaml" }
    $to = "$data\Settings\Settings.json"
    Remember $to
    $live = if (Test-Path $to) { Read-Text $to | ConvertFrom-Json } else { New-Object PSObject }
    $new = Read-Text "$PSScriptRoot\flow\Settings.json" | ConvertFrom-Json
    $new | Add-Member ColorScheme $(if ($Light) { 'Light' } else { 'Dark' }) -Force
    if (Test-Path "$Src\flow.xaml") { $new | Add-Member Theme $ThemeName -Force }
    foreach ($p in $new.PSObject.Properties) { $live | Add-Member $p.Name $p.Value -Force }
    Write-Text $to ($live | ConvertTo-Json -Depth 30)
    if ($was) { Start-Process $was }
}

function Install-Windows {
    Step 'Colours and wallpaper'
    if (-not (Test-Path "$Dir\settings\wallpaper.txt")) {
        Write-Text "$Dir\settings\wallpaper.txt" "$((Get-ItemProperty "$Registry\Control Panel\Desktop" -ErrorAction SilentlyContinue).WallPaper)"
    }
    foreach ($s in Get-WindowsSettings) {
        if (-not (@(Read-Notes 'windows') | Where-Object {
            $x = $_.Split('|')
            $x[0] -eq $s.Path -and $x[1] -eq $s.Name
        })) {
            $old = if (Test-Path $s.Path) { (Get-Item $s.Path).GetValue($s.Name, $null) }
            if ($null -eq $old) { $old = '<none>' } elseif ($old -is [array]) { $old = $old -join ',' }
            Add-Note 'windows' "$($s.Path)|$($s.Name)|$($s.Kind)|$old"
        }
        Set-Reg $s.Path $s.Name $s.Value $s.Kind
    }
    Send-Change
    if ($Wallpaper -or (Read-Setting 'theme') -ne $ThemeName) {
        Set-Wallpaper ((Get-Wall $Wallpaper).Replace($Src, "$Dir\theme"))
    }
}

function Install-Startup {
    Step 'Startup'
    if ("$((Get-ScheduledTask 'Desktop theme' -ErrorAction SilentlyContinue).Actions.Arguments)" -notlike "*$Dir\start.ps1*") {
        Invoke-Admin "$PSScriptRoot\admin.ps1" "-Task `"$Dir\start.ps1`" -User `"$([Security.Principal.WindowsIdentity]::GetCurrent().Name)`""
    }
    # the task starts them earlier
    $list = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    foreach ($n in 'YASB', 'THide') { if ((Get-Item $list).GetValue($n)) { Remove-ItemProperty $list $n } }
    # the window has its own list for this
    foreach ($m in & "$PSScriptRoot\windhawk.ps1") { if (-not $FromWindow) { Todo $m } }
    # once by hand, it starts with Windows after that
    Start-ScheduledTask 'Desktop theme'
    if ((Test-Path $Flow) -and -not (Get-Process Flow.Launcher -ErrorAction SilentlyContinue)) { Start-Process $Flow }
}

function Invoke-Remove {
    if (-not (Read-Setting 'theme')) { throw 'It is not installed here.' }
    if ($system) {
        Step 'Startup'
        Invoke-Admin "$PSScriptRoot\admin.ps1" '-Remove'
        Stop-Thide
        Get-Process yasb -ErrorAction SilentlyContinue | Stop-Process -Force
    }
    Step 'Files'
    $was = Stop-Flow
    foreach ($o in Read-Notes 'originals') {
        $file, $old = $o.Split('|')
        if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }
        if ($old -and (Test-Path -LiteralPath $old)) {
            Copy-Item -LiteralPath $old $file
            Say "restored $file"
        }
    }
    if ($was -and -not $Apps) { Start-Process $was }
    if ($system -or $Registry -ne 'HKCU:') {
        Step 'Colours and wallpaper'
        foreach ($n in Read-Notes 'windows') {
            $path, $name, $kind, $value = $n.Split('|')
            if ($value -ne '<none>') {
                Set-Reg $path $name $value $kind
            } else {
                Remove-ItemProperty $path $name -ErrorAction SilentlyContinue
            }
        }
        Send-Change
        $w = Read-Setting 'wallpaper'
        if (-not $w -or -not (Test-Path -LiteralPath $w)) { $w = "$env:WINDIR\Web\Wallpaper\Windows\img0.jpg" }
        Set-Wallpaper $w
    }
    $added = @(Read-Notes 'apps')
    foreach ($x in 'theme', 'thide', 'settings', 'start.ps1', 'ShellWait.dll', 'startup.log') {
        if (Test-Path "$Dir\$x") { Remove-Item "$Dir\$x" -Recurse -Force }
    }
    if ($system -and $Apps) {
        Step 'Apps'
        foreach ($id in $added) {
            Say $id
            winget uninstall --id $id -e --disable-interactivity | Out-Host
            if ($LASTEXITCODE -ne 0) { Todo "$id is still installed. It can be removed in Windows Settings, Apps." }
        }
    }
}

# ---- start here

try {
    if ($system -and [Environment]::OSVersion.Version.Build -lt 22000) { throw 'This needs Windows 11.' }
    if ($Remove) {
        Invoke-Remove
    } else {
        if ($Wallpaper -and -not (Test-Path -LiteralPath (Get-Wall $Wallpaper))) {
            throw "No wallpaper called '$Wallpaper'."
        }
        if ($system) { Install-Apps }
        Install-Files
        if ($system -or $Registry -ne 'HKCU:') { Install-Windows }
        Write-Text "$Dir\settings\theme.txt" $ThemeName
        if ($system) { Install-Startup }
    }
} catch {
    if (-not $FromWindow) { throw }
    Write-Host "::failed $_"
    exit 1
}

if ($FromWindow) { exit 0 }
Step 'Done'
$todo | ForEach-Object { "Still to do: $_" }
if ($system) { 'Restart to finish.' }
