# Runs the stand (tests\run_test.py) on the add-on in this folder or in -Addon <dir>.
#   powershell -ExecutionPolicy Bypass -File tools\test.ps1          failed checks and the totals
#   powershell -ExecutionPolicy Bypass -File tools\test.ps1 -All     every check
# Needs the Python environment wow\.venv with lupa (made by addons\VendorFlip\tools\setup.ps1);
# elsewhere set -Python to a python.exe that has lupa installed.
# Messages are in English on purpose: Windows PowerShell 5.1 garbles non-ASCII text in scripts saved without a BOM.
param(
  [string]$Addon,
  [string]$Python,
  [switch]$All
)
$proj = Split-Path -Parent $PSScriptRoot
$venvRoot = Split-Path -Parent $proj
if ((Split-Path -Leaf $venvRoot) -eq 'addons') { $venvRoot = Split-Path -Parent $venvRoot }
if (-not $Addon) { $Addon = $proj }
if (-not $Python) { $Python = Join-Path $venvRoot '.venv\Scripts\python.exe' }
if (-not (Test-Path $Python)) {
  Write-Output "No Python with lupa: $Python (pass -Python <python.exe>)"
  exit 2
}
$env:PYTHONIOENCODING = 'utf-8'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$out = & $Python (Join-Path $proj 'tests\run_test.py') (Join-Path $proj 'tests\harness.lua') $Addon 2>&1
$code = $LASTEXITCODE
$lines = $out | ForEach-Object { "$_" }
$passed = @($lines | Where-Object { $_ -like 'PASS  *' }).Count
$failed = @($lines | Where-Object { $_ -like 'FAIL  *' }).Count
if ($All) { $lines } else { $lines | Where-Object { $_ -notlike 'PASS  *' -and $_.Trim() -ne '' } }
Write-Output "checks: $($passed + $failed), passed: $passed, failed: $failed"
exit $code
