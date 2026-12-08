# Lua errors in wow-ui-sim: runs each scene of tests\sim\scenes (side by side, one simulator each) and
# prints the errors that are not in tests\sim\errors-baseline.txt (the game's own, other add-ons' known
# ones), by add-on, and checks that the add-on, the stand and each -With add-on loaded.
#   powershell -ExecutionPolicy Bypass -File tools\sim-errors.ps1                         every scene
#   ... -Scene bank                                     scenes whose name matches
#   ... -With EllesmereUI,ForeverPlusPlus               with the player's add-ons beside it (copied
#       read-only from the game's AddOns with what they require, not while the game runs; -WithFrom <folder>)
# Exit 1 on a new error, an add-on not loaded or a broken scene.
# Messages are in English on purpose: Windows PowerShell 5.1 garbles non-ASCII text in scripts saved without a BOM.
param(
  [string]$Scene,
  [string[]]$With,
  [string]$WithFrom,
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
try { $run = New-SimRun -Proj $proj -Python $Python -Case '-none-' -With $With -WithFrom $WithFrom } catch { Write-Output "$_"; exit 2 }
try {
  $results = @(Invoke-SimScenes $run $Sim $scenes -Throttle $Throttle)
  $present = @($run.Name, '!SC_Stand') + $run.With
} finally {
  Remove-SimRun $run
}
$broken = @(Get-BrokenLines $results)
$err = Get-ErrorLines $results $proj $present
Write-Capped ($broken + $err.Lines) ($Max - 1)
$parts = @($err.BySource.Keys | ForEach-Object { "$_ $($err.BySource[$_])" })
$by = ''
if ($parts.Count) { $by = " (" + ($parts -join ', ') + ")" }
Write-Output "errors: $($results.Count) scenes, add-ons $($present -join ' '); $($err.New) new$by, $($err.Known) known, $($broken.Count) broken"
if ($err.Lines.Count -or $broken.Count) { exit 1 }
exit 0
