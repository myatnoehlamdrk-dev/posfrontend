$ErrorActionPreference = 'Stop'

$bridgeScript = Join-Path $PSScriptRoot 'wifi-print-bridge.ps1'
if (-not (Test-Path -LiteralPath $bridgeScript)) {
    throw "Bridge script not found next to this file: $bridgeScript"
}

# Install a permanent copy so the startup shortcut does not break when the
# downloaded zip is deleted or the web build folder is moved.
$installDir = Join-Path $env:LOCALAPPDATA 'SmartPOS\WifiPrintBridge'
New-Item -ItemType Directory -Force -Path $installDir | Out-Null
foreach ($name in @(
    'wifi-print-bridge.ps1',
    'README.txt',
    'start-wifi-print-bridge.bat',
    'stop-wifi-print-bridge.bat',
    'stop-wifi-print-bridge.ps1'
)) {
    $source = Join-Path $PSScriptRoot $name
    if (Test-Path -LiteralPath $source) {
        Copy-Item -LiteralPath $source -Destination (Join-Path $installDir $name) -Force
    }
}
$installedScript = Join-Path $installDir 'wifi-print-bridge.ps1'

$startup = [Environment]::GetFolderPath('Startup')
$shortcutPath = Join-Path $startup 'SmartPOS WiFi Print Bridge.lnk'
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($shortcutPath)
$shortcut.TargetPath = (Get-Command powershell.exe).Source
$shortcut.Arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"' -f $installedScript
$shortcut.WorkingDirectory = $installDir
$shortcut.Description = 'Smart POS Wi-Fi print bridge (localhost:18080)'
$shortcut.Save()

Write-Host ''
Write-Host 'Smart POS Wi-Fi Print Bridge installed.'
Write-Host ('  Installed files: {0}' -f $installDir)
Write-Host ('  Startup shortcut: {0}' -f $shortcutPath)
Write-Host '  It will start silently whenever this Windows user signs in.'
Write-Host ''

# Restart any older copy so the running bridge always matches the installed
# files (including after an upgrade from a previous build).
$running = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object {
        $_.ProcessId -ne $PID -and
        $_.CommandLine -like '*wifi-print-bridge.ps1*'
    }
foreach ($process in $running) {
    Stop-Process -Id $process.ProcessId -Force
    Write-Host ('Stopped old bridge process {0}.' -f $process.ProcessId)
}
Start-Sleep -Milliseconds 500

Start-Process -FilePath $shortcut.TargetPath `
    -ArgumentList $shortcut.Arguments `
    -WindowStyle Hidden
Write-Host 'The bridge has been started now.'

Write-Host ''
Write-Host 'Open Print Settings in the POS web app to confirm it says'
Write-Host '"Wi-Fi print bridge: running".'
Write-Host ''
