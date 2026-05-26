# param() MUST be the first statement in the script
param([switch]$EnableListener)

$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot
if (-not $repo) { $repo = (Get-Location).Path }
Set-Location -LiteralPath $repo

$py = Join-Path $repo '.venv\Scripts\python.exe'
$py32 = Join-Path $repo 'env32\Scripts\python.exe'
$listener = Join-Path $repo 'be_listener.py'

Write-Host '[play] Deploying DLC...'
& $py (Join-Path $repo 'deploy_dlc.py')

Write-Host '[play] Installing proxy DLL (CivBEAccess APIs)...'
& $py (Join-Path $repo 'deploy_dlc.py') proxy

Write-Host '[play] Applying patches...'
& $py (Join-Path $repo 'be_injector.py')

# NOTE: be_listener is DISABLED by default to prevent speech duplication.
# The proxy DLL now provides in-process Tolk speech (Speech.say/speakInterrupt/speakQueued).
# The listener is a fallback for cases where the proxy fails to load.
#
# To enable the listener (for debugging or redundancy):
#   .\play_game.ps1 -EnableListener
#
# WARNING: Running both proxy Tolk and listener simultaneously causes double speech.

if ($EnableListener) {
    if (Test-Path -LiteralPath $py32) {
        if (Test-Path -LiteralPath $listener) {
            $running = Get-CimInstance Win32_Process -Filter "Name='python.exe'" -ErrorAction SilentlyContinue |
                Where-Object { $_.CommandLine -like '*be_listener.py*' }
            if ($running) {
                Write-Host '[play] be_listener already running (PID ' + $running[0].ProcessId + ').'
            } else {
                Write-Host '[play] Starting be_listener (32-bit log bridge, fallback mode)...'
                Start-Process -FilePath $py32 -ArgumentList @($listener) -WorkingDirectory $repo
                Start-Sleep -Seconds 1
                Write-Host '[play] Listener window must stay open. You should see: Bridge Active and standing by.'
            }
        } else {
            Write-Warning '[play] be_listener.py missing.'
        }
    } else {
        Write-Warning '[play] env32 not found - listener unavailable.'
    }
} else {
    Write-Host '[play] be_listener disabled (using proxy in-process speech). Pass -EnableListener to enable.'
}

Write-Host ''
Write-Host '[play] Launch Civilization: Beyond Earth from Steam now.'
if ($EnableListener) {
    Write-Host '[play] Keep the be_listener window open while you play.'
} else {
    Write-Host '[play] Speech comes from the proxy DLL (in-process, no listener needed).'
}
