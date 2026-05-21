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

if (Test-Path -LiteralPath $py32) {
    if (Test-Path -LiteralPath $listener) {
        $running = Get-CimInstance Win32_Process -Filter "Name='python.exe'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -like '*be_listener.py*' }
        if ($running) {
            Write-Host '[play] be_listener already running (PID ' + $running[0].ProcessId + ').'
        } else {
            Write-Host '[play] Starting be_listener (32-bit log bridge)...'
            Start-Process -FilePath $py32 -ArgumentList @($listener) -WorkingDirectory $repo
            Start-Sleep -Seconds 1
            Write-Host '[play] Listener window must stay open. You should see: Bridge Active and standing by.'
        }
    } else {
        Write-Warning '[play] be_listener.py missing - no speech bridge.'
    }
} else {
    Write-Warning '[play] env32 not found - run: .\env32\Scripts\python.exe be_listener.py'
}

Write-Host ''
Write-Host '[play] Launch Civilization: Beyond Earth from Steam now.'
Write-Host '[play] Keep the be_listener window open while you play.'
