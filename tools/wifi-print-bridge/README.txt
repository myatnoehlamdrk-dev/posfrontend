SMARTPOS WI-FI PRINT BRIDGE
===========================

Why this exists
---------------
A browser cannot open a raw TCP connection to a Wi-Fi thermal printer. The POS
web app sends the ESC/POS receipt to this tiny local service on
http://127.0.0.1:18080, and the service forwards it to the printer on port
9100. No printer driver is needed.

Quick setup (recommended)
-------------------------
1. Right-click the extracted folder and run install-wifi-print-bridge.bat.
2. It copies the bridge to %LOCALAPPDATA%\SmartPOS\WifiPrintBridge, creates a
   startup shortcut there, and starts the bridge immediately.
3. In the POS web app, open Print Settings. Wi-Fi should say
   "Wi-Fi print bridge: running".

You can delete the extracted zip/folder after installation. The installed copy
in %LOCALAPPDATA%\SmartPOS\WifiPrintBridge is the one that runs at sign-in.

Just testing / troubleshooting
------------------------------
Run start-wifi-print-bridge.bat. Keep the black window open while printing.
Close the window (or run stop-wifi-print-bridge.bat) to stop it.

Requirements
------------
- Windows 10 or 11 with PowerShell 5.1 or newer (built in).
- The PC and the printer must be on the same network.
- The printer's IP address and port must be saved in POS:
  Settings > Printers. Port is usually 9100.
- Open the POS web app at http://localhost/... (not https://...). Browsers
  block an https page from calling the http bridge.

What each file does
-------------------
start-wifi-print-bridge.bat      Starts the bridge in a visible window.
install-wifi-print-bridge.bat    Starts it now and at every Windows sign-in.
stop-wifi-print-bridge.bat       Stops any running bridge.
wifi-print-bridge.ps1            The bridge service itself.
install-wifi-print-bridge.ps1    Creates the startup shortcut.
stop-wifi-print-bridge.ps1       Finds and stops the bridge process.

Logs
----
%TEMP%\smartpos-wifi-print-bridge.log

Security
--------
The service listens only on 127.0.0.1 / localhost. It cannot be reached from
another computer.
