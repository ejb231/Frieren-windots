# The parts that need administrator rights: the sign-in task and, on removal, switching the Windhawk mods off.
param([string]$Task, [string]$User, [switch]$Remove)
$ErrorActionPreference = 'Stop'
if ($Task) {
    $a = New-ScheduledTaskAction -Execute "$env:WINDIR\System32\conhost.exe" -Argument "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$Task`""
    $s = New-ScheduledTaskSettingsSet -Priority 4 -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 2) -MultipleInstances IgnoreNew
    $p = New-ScheduledTaskPrincipal -UserId $User -LogonType Interactive -RunLevel Limited
    Register-ScheduledTask -TaskName 'Desktop theme' -Action $a -Trigger (New-ScheduledTaskTrigger -AtLogOn -User $User) -Settings $s -Principal $p -Description 'Starts the bar at sign-in' -Force |
        Out-Null
}

if ($Remove) {
    if (Get-ScheduledTask 'Desktop theme' -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask 'Desktop theme' -Confirm:$false
    }
    & "$PSScriptRoot\windhawk.ps1" -Off
}
