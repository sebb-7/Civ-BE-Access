[CmdletBinding()]
param(
    [switch]$Recover   # restore the clean (real) DLL instead of deploying the proxy
)
# proxy_iterate.ps1 — tight loop for proxy hook reverse-engineering.
#
#   ./proxy_iterate.ps1            build is already done; deploy proxy, wait for
#                                  game exit, then print the fresh diagnostic dump.
#   ./proxy_iterate.ps1 -Recover   restore the original HavokScript DLL so the
#                                  game launches unhooked (use after a bad patch).
#
# Workflow per cycle:
#   1. (you) edit C, run ./build-proxy.ps1
#   2. (you) ./proxy_iterate.ps1   → deploys, waits for you to launch+exit/crash
#   3. script prints the new [proxy] DUMP / hook lines from proxy_console.log
#
# The DLL is locked while the game runs, so this script waits for the process
# to be absent before copying.

$ErrorActionPreference = 'Stop'
$game = "C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization Beyond Earth"
$proxyName = "HavokScript2013.2.0_Win32_FinalRelease.dll"
$realName  = "HavokScript2013.2.0_Win32_FinalRelease_real.dll"
$built     = Join-Path $PSScriptRoot "src\proxy\build\$proxyName"
$installed = Join-Path $game $proxyName
$real      = Join-Path $game $realName
$console   = Join-Path $env:USERPROFILE "Documents\My Games\Sid Meier's Civilization Beyond Earth\CivBEAccess_debug\proxy_console.log"

function Wait-GameClosed {
    $proc = Get-Process -Name "CivilizationBE_DX11" -ErrorAction SilentlyContinue
    if ($proc) {
        Write-Host "[iterate] Game is running — close it (or dismiss the crash dialog) to continue..."
        while (Get-Process -Name "CivilizationBE_DX11" -ErrorAction SilentlyContinue) {
            Start-Sleep -Milliseconds 500
        }
        Start-Sleep -Milliseconds 800   # let the file lock release
    }
}

Wait-GameClosed

if ($Recover) {
    Copy-Item $real $installed -Force
    Write-Host "[iterate] Restored CLEAN DLL. Game will launch unhooked."
    exit 0
}

if (-not (Test-Path $built)) {
    Write-Error "[iterate] No built proxy at $built — run ./build-proxy.ps1 first."
}
Copy-Item $built $installed -Force
Write-Host "[iterate] Deployed freshly-built proxy."
Write-Host "[iterate] LAUNCH the game now. When it exits or crashes, come back here."
Write-Host "[iterate] (Press Enter once the game has fully closed to see the dump.)"
[void](Read-Host)

Wait-GameClosed

if (Test-Path $console) {
    Write-Host "`n===== proxy_console.log: hooks + DUMP lines =====`n"
    Select-String -Path $console -Pattern 'DUMP|inline hook|call#|undecodable|NOT installed' |
        ForEach-Object { $_.Line }
} else {
    Write-Host "[iterate] No proxy_console.log found at $console"
}
