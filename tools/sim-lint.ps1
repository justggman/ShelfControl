# Layout lint of the add-on's windows in wow-ui-sim: runs each scene of tests\sim\scenes (side by side, one
# simulator each) and SC_KIT.Lint on every window it leaves on screen: overlapping buttons, a frame out of
# its parent, cut or too wide text, something off screen, a mouse-catching frame over a button, a text
# under another frame.
#   powershell -ExecutionPolicy Bypass -File tools\sim-lint.ps1                 every scene: findings and totals
#   powershell -ExecutionPolicy Bypass -File tools\sim-lint.ps1 -Scene bank     scenes whose name matches
# What a layout does on purpose is in SC_KIT.LINT_ALLOW (tests\sim\stand\Kit.lua), each with its reason.
# The same lint runs in the case 15_layout.lua (tools\sim.ps1). Exit 1 on any finding or a broken scene.
# Messages are in English on purpose: Windows PowerShell 5.1 garbles non-ASCII text in scripts saved without a BOM.
param(
  [string]$Scene,
  [string]$Sim,
  [string]$Python,
  [int]$Max = 40,
  [int]$Throttle = 6
)
$proj = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'sim-common.ps1')
$Sim = Get-SimExe $Sim
if (-not (Test-Path $Sim)) { Write-Output "skipped: no simulator at $Sim (pass -Sim <wow-sim.exe>)"; exit 0 }
$Python = Get-SimPython $Python $proj
$scenes = @(Get-SimScenes $proj $Scene)
if (-not $scenes.Count) { Write-Output "No scene matches '$Scene' in tests\sim\scenes"; exit 2 }
try { $run = New-SimRun -Proj $proj -Python $Python -Case '-none-' } catch { Write-Output "$_"; exit 2 }
try {
  $results = @(Invoke-SimScenes $run $Sim $scenes -Lint -Throttle $Throttle)
} finally {
  Remove-SimRun $run
}
$broken = @(Get-BrokenLines $results)
$lint = Get-LintLines $results
Write-Capped ($broken + $lint.Lines) ($Max - 1)
Write-Output "lint: $($results.Count) scenes, $($lint.Count) findings, $($broken.Count) broken"
if ($lint.Count -or $broken.Count) { exit 1 }
exit 0
