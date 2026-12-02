# Takes a headless Microsoft Edge screenshot of the Helm app at http://localhost:30080
param([string]$Name, [string]$Url = 'http://localhost:30080')
$root = Split-Path $PSScriptRoot -Parent
$out = Join-Path $root "screenshots\$Name.png"
Start-Sleep 4   # let the new Pods pass their readiness probe
$edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$profileDir = Join-Path $env:TEMP 'lab6-edge-profile'
& $edge --headless=new --disable-gpu --hide-scrollbars --no-first-run --user-data-dir="$profileDir" `
  --window-size=1200,700 --screenshot="$out" "$Url/?nocache=$(Get-Random)" 2>&1 | Out-Null
Start-Sleep 2
Write-Host "browser screenshot $Name"
