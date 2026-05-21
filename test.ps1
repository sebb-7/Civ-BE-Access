[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot

# Locate lua.exe — prefer .venv, then PATH
$lua = $null
$candidates = @(
    (Join-Path $repo '.venv\Scripts\lua.exe'),
    (Join-Path $repo '.venv\Scripts\lua54.exe'),
    (Join-Path $repo '.venv\Scripts\lua51.exe'),
    (Join-Path $env:LOCALAPPDATA 'Programs\Lua\bin\lua.exe')
)
foreach ($c in $candidates) { if (Test-Path $c) { $lua = $c; break } }
if (-not $lua) {
    foreach ($name in 'lua', 'lua54', 'lua51', 'lua5.1', 'lua5.4') {
        try { $found = (Get-Command $name -ErrorAction Stop).Source; $lua = $found; break } catch {}
    }
}
if (-not $lua) {
    Write-Error @"
lua interpreter not found.
Install Lua 5.1 or 5.4 and ensure it is on PATH, or drop lua.exe into .venv\Scripts\.
"@
}

Write-Host "[test] Using Lua: $lua"
Write-Host "[test] Running tests/run.lua..."

$output = & $lua (Join-Path $repo 'tests\run.lua') 2>&1
$exit = $LASTEXITCODE
$output | Write-Host

if ($exit -ne 0) {
    Write-Error "Tests FAILED (exit $exit)."
} else {
    Write-Host "`n[test] All tests passed."
}
