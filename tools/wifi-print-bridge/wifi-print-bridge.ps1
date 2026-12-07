# SmartPOS Wi-Fi print bridge.
#
# A browser cannot open a raw TCP socket, so the web app posts the ESC/POS
# bytes to this tiny loopback-only HTTP service. The service forwards them to
# the thermal printer on port 9100. No printer driver and no admin rights are
# needed; the printer must be reachable over the LAN from this computer.
$ErrorActionPreference = 'Stop'

$bridgePort = 18080
$bridgeVersion = 1
$maxBodyBytes = 1048576
$logPath = Join-Path $env:TEMP 'smartpos-wifi-print-bridge.log'

function Write-Log {
    param([string]$Message)
    $line = '[{0}] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Add-Content -LiteralPath $logPath -Value $line -ErrorAction SilentlyContinue
}

function Add-CorsHeaders {
    param([System.Net.HttpListenerResponse]$Response)
    $Response.AddHeader('Access-Control-Allow-Origin', '*')
    $Response.AddHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
    $Response.AddHeader('Access-Control-Allow-Headers', 'Content-Type')
    $Response.AddHeader('Access-Control-Max-Age', '86400')
    $Response.AddHeader('Cache-Control', 'no-store')
}

function Write-JsonResponse {
    param(
        [System.Net.HttpListenerResponse]$Response,
        [int]$Status,
        [object]$Body
    )
    $json = $Body | ConvertTo-Json -Compress -Depth 5
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    Add-CorsHeaders $Response
    $Response.StatusCode = $Status
    $Response.ContentType = 'application/json; charset=utf-8'
    $Response.ContentLength64 = $bytes.Length
    $Response.OutputStream.Write($bytes, 0, $bytes.Length)
}

function Read-JsonBody {
    param([System.Net.HttpListenerRequest]$Request)
    $length = [int]$Request.ContentLength64
    if ($length -le 0) { throw 'Empty print request.' }
    if ($length -gt $maxBodyBytes) { throw 'Print request is too large.' }

    $buffer = New-Object byte[] $length
    $offset = 0
    while ($offset -lt $length) {
        $read = $Request.InputStream.Read($buffer, $offset, $length - $offset)
        if ($read -le 0) { break }
        $offset += $read
    }
    return [System.Text.Encoding]::UTF8.GetString($buffer, 0, $offset)
}

function Send-RawJob {
    param(
        [string]$PrinterHost,
        [int]$PrinterPort,
        [byte[]]$Bytes
    )
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $connect = $client.ConnectAsync($PrinterHost, $PrinterPort)
        if (-not $connect.Wait(5000)) {
            throw ("The printer at {0}:{1} did not respond." -f $PrinterHost, $PrinterPort)
        }
        $stream = $client.GetStream()
        $stream.Write($Bytes, 0, $Bytes.Length)
        $stream.Flush()
        try {
            $client.Client.Shutdown([System.Net.Sockets.SocketShutdown]::Send)
        } catch {
            # Some printers close first; the bytes are already on the wire.
        }
        Start-Sleep -Milliseconds 100
        return $Bytes.Length
    } catch {
        $message = $_.Exception.Message
        if ($_.Exception -is [System.AggregateException] -and $_.Exception.InnerException) {
            $message = $_.Exception.InnerException.Message
        }
        throw ("Could not reach the printer at {0}:{1}. {2}" -f $PrinterHost, $PrinterPort, $message)
    } finally {
        try { $client.Close() } catch { }
    }
}

$listener = New-Object System.Net.HttpListener
foreach ($prefix in @(
    ('http://127.0.0.1:{0}/' -f $bridgePort),
    ('http://localhost:{0}/' -f $bridgePort)
)) {
    try {
        $listener.Prefixes.Add($prefix)
    } catch {
        Write-Log ("Could not reserve {0}: {1}" -f $prefix, $_.Exception.Message)
    }
}

if ($listener.Prefixes.Count -eq 0) {
    throw ('Port {0} could not be bound on localhost. Another copy of the bridge may already be running.' -f $bridgePort)
}

Write-Log ('Starting SmartPOS Wi-Fi print bridge v{0} on port {1}.' -f $bridgeVersion, $bridgePort)
$listener.Start()

Write-Host ''
Write-Host 'SmartPOS Wi-Fi Print Bridge'
Write-Host '==========================='
Write-Host ''
Write-Host ('  Listening: http://127.0.0.1:{0}/' -f $bridgePort)
Write-Host ('  Log:       {0}' -f $logPath)
Write-Host ''
Write-Host 'Leave this window open. Close it to stop the bridge.'
Write-Host ''

try {
    while ($listener.IsListening) {
        $context = $listener.GetContext()
        $request = $context.Request
        $response = $context.Response

        try {
            if ($request.HttpMethod -eq 'OPTIONS') {
                Add-CorsHeaders $response
                $response.StatusCode = 204
                $response.ContentLength64 = 0
                continue
            }

            switch -Regex ($request.Url.AbsolutePath) {
                '^/ping$' {
                    Write-JsonResponse $response 200 @{
                        ok = $true
                        service = 'smartpos-wifi-print-bridge'
                        version = $bridgeVersion
                    }
                    Write-Log 'Ping.'
                    break
                }

                '^/print$' {
                    if ($request.HttpMethod -ne 'POST') {
                        Write-JsonResponse $response 405 @{
                            ok = $false
                            error = 'Use POST for /print.'
                        }
                        break
                    }

                    $payload = Read-JsonBody $request | ConvertFrom-Json
                    $printerHost = [string]$payload.host
                    $printerPort = [int]$payload.port
                    $encoded = [string]$payload.bytesBase64

                    if ([string]::IsNullOrWhiteSpace($printerHost)) {
                        throw 'No printer address was supplied.'
                    }
                    if ($printerPort -lt 1 -or $printerPort -gt 65535) {
                        throw 'The printer port is not valid.'
                    }
                    if ([string]::IsNullOrWhiteSpace($encoded)) {
                        throw 'No receipt bytes were supplied.'
                    }

                    $bytes = [System.Convert]::FromBase64String($encoded)
                    if ($bytes.Length -eq 0) {
                        throw 'The receipt is empty.'
                    }

                    $sent = Send-RawJob -PrinterHost $printerHost -PrinterPort $printerPort -Bytes $bytes
                    Write-JsonResponse $response 200 @{
                        ok = $true
                        bytes = $sent
                    }
                    Write-Log ('Printed {0} bytes to {1}:{2}.' -f $sent, $printerHost, $printerPort)
                    break
                }

                default {
                    Write-JsonResponse $response 404 @{
                        ok = $false
                        error = 'Unknown endpoint.'
                    }
                    break
                }
            }
        } catch {
            $message = $_.Exception.Message
            Write-Log ('ERROR: {0}' -f $message)
            try {
                Write-JsonResponse $response 500 @{
                    ok = $false
                    error = $message
                }
            } catch {
                Write-Log ('Could not write error response: {0}' -f $_.Exception.Message)
            }
        } finally {
            try { $request.InputStream.Close() } catch { }
            try { $response.OutputStream.Close() } catch { }
        }
    }
} finally {
    Write-Log 'Bridge stopped.'
    try { $listener.Stop() } catch { }
    try { $listener.Close() } catch { }
}
