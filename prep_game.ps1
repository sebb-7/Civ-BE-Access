[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

function Require-File([string]$path, [string]$hint) {
  if (-not (Test-Path -LiteralPath $path)) {
    throw "Missing required file: $path`n$hint"
  }
}

# Repo root = folder containing this ps1 (robust across invocation styles)
$repo = $PSScriptRoot
if (-not $repo) {
  if ($PSCommandPath) {
    $repo = Split-Path -Parent $PSCommandPath
  }
}
if (-not $repo) {
  $repo = (Get-Location).Path
}
Set-Location -LiteralPath $repo

# Prefer .venv for tooling scripts (deploy/injector)
$pyVenv = Join-Path $repo '.venv\Scripts\python.exe'
Require-File $pyVenv "Create it with your usual Python env setup, or adjust prep_game.ps1 to point at the right interpreter."

Write-Host "[prep] Repo: $repo"
Write-Host "[prep] Using: $pyVenv"

Write-Host "[prep] Deploying DLC..."
& $pyVenv (Join-Path $repo 'deploy_dlc.py')

Write-Host "[prep] Applying injector patches..."
& $pyVenv (Join-Path $repo 'be_injector.py')

Write-Host "[prep] Verifying injector anchors (CIVBE_GAME_ROOT if non-default install)..."
& $pyVenv (Join-Path $repo 'tools\verify_injector_anchors.py')

Write-Host "[prep] Done. For speech: install proxy (deploy_dlc.py proxy) and start be_listener.py (32-bit)."
Write-Host "[prep] Easiest: .\play_game.ps1 - deploys, patches, starts listener, then launch the game."
