# Captures a FULL memory dump of CivBE at the moment of the access violation.
#
# Key points learned from earlier attempts:
#  * The in-game construction crash is caught by the game's OWN handler (it exits
#    with code 1 and shows its dialog), so an "unhandled only" trigger never sees
#    it. We therefore trigger on FIRST-CHANCE access violations (-e 1).
#  * We filter to C0000005 so the benign Miles audio thread-name exception
#    (0x406D1388) and benign C++ exceptions (E06D7363) do NOT cause false dumps.
#  * procdump exits when its monitored process exits, so we LOOP and re-arm after
#    each game launch until a real dump is captured. You can launch / crash /
#    relaunch freely; the first access violation in any instance is captured.
param(
    [string]$DumpDir = "C:\Users\SEBASTIAN\Documents\beyond earth\Logs\dumps"
)
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $DumpDir | Out-Null
$pd = Join-Path $PSScriptRoot "procdump\procdump.exe"

function Have-Dump { @(Get-ChildItem "$DumpDir\*.dmp" -ErrorAction SilentlyContinue).Count -gt 0 }

if (Have-Dump) { Write-Host "[catch_crash] A dump already exists in $DumpDir -- delete it first if you want a fresh capture."; return }

Write-Host "[catch_crash] Armed. Launch the game and reproduce the crash (relaunch as many times as you like)."
Write-Host "[catch_crash] Full dump on first access violation -> $DumpDir"

while (-not (Have-Dump)) {
    # -ma full dump | -e 1 first-chance+unhandled | -f C0000005 only access violations
    # -n 5 up to 5 | -w wait for the process to appear, then attach
    & $pd -accepteula -ma -e 1 -f C0000005 -n 5 -w "CivilizationBE_DX11.exe" $DumpDir 2>&1
    if (Have-Dump) { break }
    Write-Host "[catch_crash] Game instance ended with no access violation. Re-arming for next launch..."
    Start-Sleep -Seconds 1
}
Write-Host "[catch_crash] CAPTURED a dump. You can stop reproducing now."
Get-ChildItem "$DumpDir\*.dmp" | Select-Object Name,Length,LastWriteTime | Format-Table -AutoSize
