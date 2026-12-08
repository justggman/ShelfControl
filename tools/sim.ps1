# Runs the cases of tests\sim\cases in wow-ui-sim: the add-on on the game's own templates and Lua, with a
# stand that gives the bags' content (tests\sim\stand). Each run has its own folder under %TEMP%.
#   powershell -ExecutionPolicy Bypass -File tools\sim.ps1                failed cases and the totals
#   ... -Case 07                                                          only the case files whose name has 07
#   ... -All                                                              every file of cases too
#   ... -With EllesmereUI,ForeverPlusPlus                                 with the player's add-ons beside it
#       (copied read-only from the game's AddOns, not while the game runs; -WithFrom <folder> for a copy)
#   ... -Shot bag                    a picture of tests\sim\scenes\bag.lua, cut to the windows on screen
#   ... -Shot bag -Out C:\x\bag.webp (default %TEMP%\shelf-shots\<scene>.png; .webp/.jpg are smaller)
#   ... -Shot bag -NoCrop / -Wide / -Demo   the whole half screen / the whole screen / demo bags (English)
# -Shot is strict: an error of the scene, of the add-on or of another add-on (not in
# tests\sim\errors-baseline.txt) is printed and the exit code is 1, the picture is still made.
# A picture is taken as the player's screen shows the game: 3440x1440 at UI scale 0.64 (without -Wide its
# right half, where the bag is).
# Needs the Python environment wow_addons\.venv. Exit: 0 all fine, 1 a failure, 2 the run could not start.
# Messages are in English on purpose: Windows PowerShell 5.1 garbles non-ASCII text in scripts saved without a BOM.
param(
  [string]$Sim,
  [string]$Python,
  [string]$Case = '*',
  [string]$Shot,
  [string]$Out,
  [switch]$All,
  [switch]$Wide,
  [switch]$Demo,
  [switch]$NoCrop,
  [int]$Quality = 30,
  [string[]]$With,
  [string]$WithFrom
)
$proj = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'sim-common.ps1')
$Sim = Get-SimExe $Sim
if (-not (Test-Path $Sim)) { Write-Output "skipped: no simulator at $Sim (pass -Sim <wow-sim.exe>)"; exit 0 }
$Python = Get-SimPython $Python $proj
if (-not (Test-Path $Python)) { Write-Output "No Python: $Python (pass -Python <python.exe>)"; exit 2 }
[Console]::OutputEncoding = [Text.Encoding]::UTF8

if ($Shot) {
  $scenes = @(Get-SimScenes $proj $Shot)
  if ($scenes.Count -ne 1) {
    Write-Output "'$Shot' matches $($scenes.Count) scenes of tests\sim\scenes: $(($scenes | ForEach-Object { $_.Name }) -join ', ')"
    exit 2
  }
  $sc = $scenes[0]
  try { $run = New-SimRun -Proj $proj -Python $Python -Case '-none-' -Demo:$Demo -With $With -WithFrom $WithFrom } catch { Write-Output "$_"; exit 2 }
  try {
    $present = @($run.Name, '!SC_Stand') + $run.With
    $lua = Write-SceneLua $run $sc.Path 'scene.lua' -AddOns $present
    $raw = Join-Path $run.Root 'shot.png'
    $width = 1720
    if ($Wide) { $width = 3440 }
    $job = [pscustomobject]@{ Name = $sc.Name; Args = (Get-SimArgs $run) + @('--exec-lua', "@$lua", '--delay', '400', 'screenshot',
      '--allow-ui-version-mismatch', '--png', '-o', $raw, '--width', "$width", '--height', '1440', '--ui-scale', '1.2') }
    Invoke-SimBatch $Sim @($job) 1
    $lines = ConvertTo-Plain ((([string]$job.Text) + "`n" + ([string]$job.ErrText)) -split "`r?`n")
    $report = Get-SceneReport $lines
    $errors = @(Get-ShotErrors $lines) + @(Get-CaughtErrors $report $run.Name)
    $baseline = Get-ErrorBaseline $proj
    $bad = @($errors | Where-Object { -not (Test-KnownError $_.Text $baseline $present) })
    $fail = @()
    if (-not $report.Ran) { $fail += "BROKEN $($sc.Name): the scene did not run to its end" }
    elseif ($report.Error) { $fail += "BROKEN $($sc.Name): $($report.Error)" }
    foreach ($n in $present) { if ($report.Ran -and -not $report.Loaded[$n]) { $fail += "not loaded: $n (wrong ## Interface or an error while loading?)" } }
    foreach ($e in ($bad | Select-Object -First 20)) { $fail += "$($e.Source): $($e.Text)" }
    if ($bad.Count -gt 20) { $fail += "... and $($bad.Count - 20) more errors" }
    if (-not (Test-Path $raw)) {
      $fail += 'No picture was made.'
      $fail
      exit 1
    }
    if (-not $Out) {
      $dir = Join-Path $env:TEMP 'shelf-shots'
      New-Item -ItemType Directory -Force $dir | Out-Null
      $Out = Join-Path $dir (($sc.Name -replace '/', '-') + '.png')
    }
    $box = @(0, 0, 1, 1)
    $rects = @($report.Rects)
    if (-not $NoCrop -and $rects.Count) {
      $m = 0.01
      $box = @((($rects | Measure-Object X0 -Minimum).Minimum - $m), (($rects | Measure-Object Y0 -Minimum).Minimum - $m),
               (($rects | Measure-Object X1 -Maximum).Maximum + $m), (($rects | Measure-Object Y1 -Maximum).Maximum + $m))
    }
    $env:PYTHONIOENCODING = 'utf-8'
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $size = & $Python -I (Join-Path $PSScriptRoot 'sim_crop.py') $raw $Out ($box | ForEach-Object { ([double]$_).ToString('0.####', $inv) }) $Quality
    if ($LASTEXITCODE -ne 0) { $fail += "The picture was not cut: $size" }
    $fail
    Write-Output "picture: $Out ($size)"
    if ($fail.Count) { exit 1 }
    exit 0
  } finally {
    Remove-SimRun $run
  }
}

try { $run = New-SimRun -Proj $proj -Python $Python -Case $Case -With $With -WithFrom $WithFrom } catch { Write-Output "$_"; exit 2 }
try {
  if (-not $run.Cases.Count) { Write-Output "No case file matches '$Case' in tests\sim\cases"; exit 2 }
  $job = [pscustomobject]@{ Name = 'cases'; Args = (Get-SimArgs $run) + @('run-tests', '--allow-ui-version-mismatch', $run.Name) }
  Invoke-SimBatch $Sim @($job) 1
  $lines = ConvertTo-Plain ((([string]$job.Text) + "`n" + ([string]$job.ErrText)) -split "`r?`n")
} finally {
  Remove-SimRun $run
}
$res = Read-CaseRun $lines -All:$All
if (-not $res.Total) {
  $lines | Where-Object { $_.Trim() } | Select-Object -Last 30
  Write-Output "The simulator gave no totals: the run broke."
  exit 2
}
$res.Lines
Write-Output $res.Total
if ($res.Failed -gt 0) { exit 1 }
exit 0
