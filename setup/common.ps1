# Shared by install.ps1 and window.ps1. Everything about the look comes from the theme folder.
$ErrorActionPreference = 'Stop'
$Real = $HomeDir -eq $HOME
$Dir = "$HomeDir\.config\desktop-theme"
$Src = "$PSScriptRoot\theme"
$NoBom = New-Object Text.UTF8Encoding $false
function Read-Text($p) { [IO.File]::ReadAllText($p).Replace("`r`n", "`n") }

function Write-Text($p, $t) {
    New-Item -ItemType Directory -Force (Split-Path $p) | Out-Null
    [IO.File]::WriteAllText($p, $t, $NoBom)
}

function Read-Setting($n) {
    $f = "$Dir\settings\$n.txt"
    if (Test-Path -LiteralPath $f) { (Read-Text $f).Trim() }
}

$ThemeName = (Read-Text "$Src\name.txt").Trim()
$Light = Test-Path "$Src\light"

function Get-Wall($file) {
    if ($file) {
        "$Src\wallpapers\$file"
    } else {
        (Get-ChildItem "$Src\wallpapers\default.*" | Select-Object -First 1).FullName
    }
}

# The accent file has seven colours, light to dark, the accent in the middle.
function Get-Accent {
    if (-not (Test-Path "$Src\accent")) { return }
    $c = @(Get-Content "$Src\accent" | Where-Object { $_ -match '^#[0-9A-Fa-f]{6}$' } | ForEach-Object {
        $x = $_
        , [byte[]](1, 3, 5 | ForEach-Object { [Convert]::ToByte($x.Substring($_, 2), 16) })
    })
    if ($c.Count -ne 7) { throw 'The accent file needs seven colours.' }
    # Windows stores some of them back to front
    $n = {
        param($a, $b, $c, $d)
        [BitConverter]::ToInt32([byte[]]($a, $b, $c, $d), 0)
    }
    $base = & $n $c[3][0] $c[3][1] $c[3][2] 255
    $glass = & $n $c[3][2] $c[3][1] $c[3][0] 196
    $dwm = "$Registry\Software\Microsoft\Windows\DWM"
    $menu = "$Registry\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent"
    # or Windows picks one from the wallpaper
    @{ Path = "$Registry\Control Panel\Desktop"; Name = 'AutoColorization'; Value = 0; Kind = 'DWord' }
    $palette = [byte[]](@($c | ForEach-Object { $_[0], $_[1], $_[2], 0 }) + 136, 23, 152, 0)
    @{ Path = $menu; Name = 'AccentPalette'; Value = $palette; Kind = 'Binary' }
    @{ Path = $menu; Name = 'AccentColorMenu'; Value = $base; Kind = 'DWord' }
    @{ Path = $menu; Name = 'StartColorMenu'; Value = (& $n $c[4][0] $c[4][1] $c[4][2] 255); Kind = 'DWord' }
    @{ Path = $dwm; Name = 'AccentColor'; Value = $base; Kind = 'DWord' }
    @{ Path = $dwm; Name = 'ColorizationColor'; Value = $glass; Kind = 'DWord' }
    @{ Path = $dwm; Name = 'ColorizationAfterglow'; Value = $glass; Kind = 'DWord' }
    @{ Path = $dwm; Name = 'ColorPrevalence'; Value = 1; Kind = 'DWord' } # on title bars and borders
}

function Get-WindowsSettings {
    $look = "$Registry\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
    @{ Path = $look; Name = 'AppsUseLightTheme'; Value = [int]$Light; Kind = 'DWord' }
    @{ Path = $look; Name = 'SystemUsesLightTheme'; Value = [int]$Light; Kind = 'DWord' }
    @{ Path = "$Registry\Software\Microsoft\Clipboard"; Name = 'EnableClipboardHistory'; Value = 1; Kind = 'DWord' }
    @{ Path = "$Registry\Control Panel\Desktop"; Name = 'WallpaperStyle'; Value = '10'; Kind = 'String' } # fill
    @{ Path = "$Registry\Control Panel\Desktop"; Name = 'TileWallpaper'; Value = '0'; Kind = 'String' }
    Get-Accent
}
