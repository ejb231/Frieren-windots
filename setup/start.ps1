# Starts the bar at sign-in, as soon as the Windows desktop exists. Run by the scheduled task "Desktop theme".
$log = "$PSScriptRoot\startup.log"
"$(Get-Date -f 'yyyy-MM-dd HH:mm:ss.f') started" | Out-File $log -Encoding utf8
Add-Type -Path "$PSScriptRoot\ShellWait.dll"
for ($n = 0; $n -lt 600 -and -not [ShellWait]::Ready(); $n++) { Start-Sleep -Milliseconds 50 }
$yasb = 'C:\Program Files\YASB\yasb.exe'
if (-not (Test-Path $yasb)) {
    'no bar installed, taskbar left alone' | Out-File $log -Append -Encoding utf8
    return
}

if (-not (Get-Process yasb -ErrorAction SilentlyContinue)) { Start-Process $yasb }
if (-not (Get-Process thide -ErrorAction SilentlyContinue)) { Start-Process "$PSScriptRoot\thide\thide.exe" }
"$(Get-Date -f 'yyyy-MM-dd HH:mm:ss.f') bar and taskbar done" | Out-File $log -Append -Encoding utf8
