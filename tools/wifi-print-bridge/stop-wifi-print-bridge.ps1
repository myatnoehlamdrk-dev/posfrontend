$ErrorActionPreference = 'Stop'

$processes = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object {
        $_.ProcessId -ne $PID -and
        $_.CommandLine -like '*wifi-print-bridge.ps1*'
    }

if (-not $processes) {
    Write-Host 'The Wi-Fi print bridge is not running.'
    return
}

foreach ($process in $processes) {
    Stop-Process -Id $process.ProcessId -Force
    Write-Host ('Stopped bridge process {0}.' -f $process.ProcessId)
}
