# Puts the settings in windhawk\*.json into Windhawk. The mods must be installed in Windhawk first, it has no command for that.
#   -Check   only list what is missing or different      -Off   switch them off again
# include: a program the mod says must be on Windhawk's process inclusion list.
param([switch]$Check, [switch]$Off, [string]$Root = 'HKLM:\SOFTWARE\Windhawk\Engine')
$mods = @(Get-ChildItem "$PSScriptRoot\windhawk" -Filter *.json | ForEach-Object {
    Get-Content $_.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
})
$here = @($mods | Where-Object { Test-Path "$Root\Mods\$($_.mod)" })

function Get-Include {
    if (Test-Path "$Root\Settings") {
        @("$((Get-Item "$Root\Settings").GetValue('Include'))" -split '\|' | Where-Object { $_ })
    }
}

if ($Off) {
    foreach ($m in $here) {
        $k = "$Root\Mods\$($m.mod)"
        Set-ItemProperty $k 'Disabled' 1 -Type DWord
        $p = (Get-Item $k).GetValue('IncludeAdded')
        if ($p) {
            Set-ItemProperty "$Root\Settings" 'Include' (@(Get-Include | Where-Object { $_ -ne $p }) -join '|')
            Remove-ItemProperty $k 'IncludeAdded'
        }
    }
    return
}

$state = @(foreach ($m in $here) {
    $k = "$Root\Mods\$($m.mod)"
    $set = Get-Item "$k\Settings" -ErrorAction SilentlyContinue
    $bad = @($m.settings | Where-Object { -not $set -or "$($set.GetValue($_.name))" -cne "$($_.value)" }).Count
    if ($bad -or (Get-Item $k).GetValue('Disabled') -or ($m.include -and @(Get-Include) -notcontains $m.include)) {
        "not loaded: $($m.label)"
    }
})
$missing = @($mods | Where-Object {
    $here -notcontains $_
} | ForEach-Object { "not installed in Windhawk: $($_.label)" })
# nothing to change, so no permission needed
if ($Check -or -not $state) {
    $missing + $state
    return
}

$me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if ($Root -like 'HKLM:*' -and -not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    try {
        Start-Process powershell -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    } catch { }
    & $PSCommandPath -Check
    return
}

$time = [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
foreach ($m in $here) {
    $k = "$Root\Mods\$($m.mod)"
    if (Test-Path "$k\Settings") { Remove-Item "$k\Settings" -Recurse }
    New-Item "$k\Settings" | Out-Null
    foreach ($s in $m.settings) {
        New-ItemProperty "$k\Settings" -Name $s.name -Value $s.value -PropertyType $s.kind | Out-Null
    }
    if ($m.include -and @(Get-Include) -notcontains $m.include) {
        Set-ItemProperty "$Root\Settings" 'Include' ((@(Get-Include) + $m.include) -join '|') -Type String
        Set-ItemProperty $k 'IncludeAdded' $m.include -Type String
    }
    # makes Windhawk read them again
    Set-ItemProperty $k 'Disabled' 0 -Type DWord
    Set-ItemProperty $k 'SettingsChangeTime' $time -Type DWord
}

$missing
