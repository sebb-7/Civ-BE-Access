[CmdletBinding()]
param(
    [switch]$Regenerate   # re-run generate_stubs.py before compiling
)
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot

# ── Optionally regenerate stubs ───────────────────────────────────────────────
if ($Regenerate) {
    $py = Join-Path $repo '.venv\Scripts\python.exe'
    if (-not (Test-Path $py)) { $py = 'python' }
    Write-Host '[proxy] Regenerating stubs...'
    & $py (Join-Path $repo 'src\proxy\generate_stubs.py')
}

# ── Locate vcvarsall.bat x86 ─────────────────────────────────────────────────
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vcvars  = $null

if (Test-Path $vswhere) {
    $vsPath = & $vswhere -latest -products '*' -requires 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64' -property installationPath 2>$null
    if ($vsPath) {
        $candidate = Join-Path $vsPath 'VC\Auxiliary\Build\vcvarsall.bat'
        if (Test-Path $candidate) { $vcvars = $candidate }
    }
}

if (-not $vcvars) {
    # Fallback: common VS / Build Tools locations
    $candidates = @(
        "${env:ProgramFiles}\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvarsall.bat",
        "${env:ProgramFiles}\Microsoft Visual Studio\18\Professional\VC\Auxiliary\Build\vcvarsall.bat",
        "${env:ProgramFiles}\Microsoft Visual Studio\18\Enterprise\VC\Auxiliary\Build\vcvarsall.bat",
        "${env:ProgramFiles(x86)}\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvarsall.bat",
        "${env:ProgramFiles(x86)}\Microsoft Visual Studio\2019\BuildTools\VC\Auxiliary\Build\vcvarsall.bat",
        "${env:ProgramFiles}\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvarsall.bat",
        "${env:ProgramFiles}\Microsoft Visual Studio\2022\Professional\VC\Auxiliary\Build\vcvarsall.bat",
        "${env:ProgramFiles}\Microsoft Visual Studio\2022\Enterprise\VC\Auxiliary\Build\vcvarsall.bat"
    )
    foreach ($c in $candidates) { if (Test-Path $c) { $vcvars = $c; break } }
}

if (-not $vcvars) {
    Write-Error @"
Could not find vcvarsall.bat.
Install "Desktop development with C++" from Visual Studio Installer or
install Visual Studio Build Tools 2019/2022 and retry.
"@
}
Write-Host "[proxy] vcvarsall: $vcvars"

# ── Source and output paths ───────────────────────────────────────────────────
$srcDir  = Join-Path $repo 'src\proxy'
$outDir  = Join-Path $repo 'src\proxy\build'
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

$mainC    = Join-Path $srcDir 'proxy_main.c'
$libC     = Join-Path $srcDir 'civbeaccess_lib.c'
$stubsC   = Join-Path $srcDir 'proxy_stubs.c'
$stubsAsm = Join-Path $srcDir 'proxy_stubs.asm'
$outDll   = Join-Path $outDir 'HavokScript2013.2.0_Win32_FinalRelease.dll'

# ── Build via a cmd wrapper (vcvarsall needs cmd.exe environment) ─────────────
$buildCmd = @"
call "$vcvars" x86 > nul 2>&1
if errorlevel 1 exit /b 1

cl.exe /nologo /c /O2 /GS- /W3 /wd4100 /DWIN32 /Fo"$outDir\proxy_main.obj" "$mainC"
if errorlevel 1 exit /b 1

cl.exe /nologo /c /O2 /GS- /W3 /wd4100 /DWIN32 /Fo"$outDir\civbeaccess_lib.obj" "$libC"
if errorlevel 1 exit /b 1

cl.exe /nologo /c /O2 /GS- /W3 /wd4100 /DWIN32 /Fo"$outDir\proxy_stubs.obj" "$stubsC"
if errorlevel 1 exit /b 1

ml.exe /nologo /c /Fo"$outDir\proxy_stubs_asm.obj" "$stubsAsm"
if errorlevel 1 exit /b 1

link.exe /nologo /DLL ^
    /NODEFAULTLIB /ENTRY:DllMain@12 ^
    "$outDir\proxy_main.obj" "$outDir\civbeaccess_lib.obj" "$outDir\proxy_stubs.obj" "$outDir\proxy_stubs_asm.obj" ^
    kernel32.lib user32.lib /OUT:"$outDll" ^
    /SUBSYSTEM:WINDOWS /MACHINE:X86
if errorlevel 1 exit /b 1
"@

$tmpBat = [System.IO.Path]::GetTempFileName() + '.bat'
$buildCmd | Set-Content $tmpBat -Encoding ASCII

Write-Host '[proxy] Compiling (x86)...'
$result = & cmd.exe /c $tmpBat
$exit   = $LASTEXITCODE
Remove-Item $tmpBat -ErrorAction SilentlyContinue

if ($exit -ne 0) {
    $result | Write-Host
    Write-Error "Build failed (exit $exit)."
}

Write-Host "[proxy] Build succeeded: $outDll"

# ── Copy Tolk DLLs into build output (needed alongside the proxy DLL) ─────────
$tolkSrc = Join-Path $repo 'third_party\tolk'
if (Test-Path $tolkSrc) {
    Copy-Item "$tolkSrc\*.dll" $outDir -ErrorAction SilentlyContinue
    Write-Host '[proxy] Tolk DLLs copied to build output.'
} else {
    Write-Warning "third_party\tolk not found; copy Tolk x86 DLLs manually to $outDir."
}

Write-Host ''
Write-Host 'Next step: run deploy_dlc.py (or prep_game.ps1) to install the proxy.'
Write-Host 'The proxy DLL and Tolk DLLs must be in the game root directory.'
