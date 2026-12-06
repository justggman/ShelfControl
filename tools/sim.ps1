# Runs the cases of tests\sim\cases in wow-ui-sim: the add-on on the game's own templates and Lua, with a
# stand that gives the bags' content (tests\sim\stand). No other add-on is loaded.
#   powershell -ExecutionPolicy Bypass -File tools\sim.ps1                failed cases and the totals
#   powershell -ExecutionPolicy Bypass -File tools\sim.ps1 -All           every file of cases too
#   powershell -ExecutionPolicy Bypass -File tools\sim.ps1 -Shot bag      a picture of tests\sim\scenes\bag.lua
#   ... -Shot bag -Out C:\some\file.png                                   (default: %TEMP%\shelf-sim\<scene>.png)
#   ... -Shot settings-bag -Wide                                          the whole screen, not its right half
#   ... -Shot bag -Demo                                                   the bags of tests\fixtures\demo_bagdata.json
#                                                                         (English, for the pictures of the page)
# The simulator is the Forever build of https://github.com/Osso/wow-ui-sim; without it the run is skipped.
# A picture is taken as the player's screen shows the game: 3440x1440 at UI scale 0.64 (without -Wide its
# right half, where the bag is).
# Needs the Python environment wow_addons\.venv (it writes the bags' content from tests\fixtures\bagdata.json).
# Messages are in English on purpose: Windows PowerShell 5.1 garbles non-ASCII text in scripts saved without a BOM.
param(
  [string]$Sim,
  [string]$Python,
  [string]$Shot,
  [string]$Out,
  [switch]$All,
  [switch]$Wide,
  [switch]$Demo
)
$proj = Split-Path -Parent $PSScriptRoot
if (-not $Sim) { $Sim = Join-Path $env:LOCALAPPDATA 'Programs\WoW UI Simulator Forever\wow-sim.exe' }
if (-not (Test-Path $Sim)) {
  Write-Output "skipped: no simulator at $Sim (pass -Sim <wow-sim.exe>)"
  exit 0
}
if (-not $Python) { $Python = Join-Path (Split-Path -Parent $proj) '.venv\Scripts\python.exe' }
if (-not (Test-Path $Python)) {
  Write-Output "No Python: $Python (pass -Python <python.exe>)"
  exit 2
}

# The add-on as the game would load it (the files its .toc lists), the stand and the cases.
$toc = Get-ChildItem $proj -Filter '*.toc' | Select-Object -First 1
$name = $toc.BaseName
$root = Join-Path $env:TEMP 'shelf-sim'
$addons = Join-Path $root 'addons'
$wtf = Join-Path $root 'wtf'
if (Test-Path $addons) { Remove-Item $addons -Recurse -Force }
$dst = Join-Path $addons $name
$stand = Join-Path $addons '!SC_Stand'
New-Item -ItemType Directory -Force (Join-Path $dst 'tests'), $stand, $wtf | Out-Null
$files = @($toc.Name) + @(Get-Content $toc.FullName -Encoding UTF8 | Where-Object { $_ -match '^[^#].*\.lua\s*$' } | ForEach-Object { $_.Trim() })
foreach ($f in $files) {
  $to = Join-Path $dst $f
  New-Item -ItemType Directory -Force (Split-Path -Parent $to) | Out-Null
  Copy-Item (Join-Path $proj $f) $to -Force
}
Copy-Item (Join-Path $proj 'tests\sim\stand\*') $stand -Force
Copy-Item (Join-Path $proj 'tests\sim\cases\*.lua') (Join-Path $dst 'tests') -Force
# The stand loads first: the copy of the add-on names it as a dependency.
$utf8 = New-Object Text.UTF8Encoding($false)
$tocDst = Join-Path $dst $toc.Name
$text = [IO.File]::ReadAllText($tocDst, [Text.Encoding]::UTF8) -replace '(?m)^(## Interface: [^\r\n]*)', ('$1' + "`r`n## Dependencies: !SC_Stand")
[IO.File]::WriteAllText($tocDst, $text, $utf8)
$env:PYTHONIOENCODING = 'utf-8'
$bags = Join-Path $proj 'tests\fixtures\bagdata.json'
if ($Demo) { $bags = Join-Path $proj 'tests\fixtures\demo_bagdata.json' }
& $Python (Join-Path $proj 'tests\sim\gen_bagdata.py') $bags (Join-Path $stand 'BagData.lua') | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Output "The bags' content was not written (tests\sim\gen_bagdata.py)."; exit 2 }

[Console]::OutputEncoding = [Text.Encoding]::UTF8
# Otherwise the simulator plays the game's sounds (a bag opens, a question pops up) through the speakers.
$env:WOW_SIM_NO_SOUND = '1'
$common =@('--allow-ui-version-mismatch', '--no-saved-vars', '--addons-path', $addons, '--session-wtf-path', $wtf)

if ($Shot) {
  $scene = Join-Path $proj "tests\sim\scenes\$Shot.lua"
  if (-not (Test-Path $scene)) { Write-Output "No scene: $scene"; exit 2 }
  if (-not $Out) { $Out = Join-Path $root "$Shot.png" }
  if (Test-Path $Out) { Remove-Item $Out -Force }
  $width = 1720
  if ($Wide) { $width = 3440 }
  & $Sim @common --exec-lua "@$scene" --delay 400 screenshot --allow-ui-version-mismatch --png -o $Out `
    --width $width --height 1440 --ui-scale 1.2 2>&1 | Out-Null
  if (-not (Test-Path $Out)) { Write-Output "No picture was made."; exit 1 }
  Write-Output "picture: $Out"
  exit 0
}

$raw = & $Sim @common run-tests --allow-ui-version-mismatch $name 2>&1
$lines = @($raw | ForEach-Object { "$_" -replace '\x1b\[[0-9;]*m', '' })
$total = $lines | Where-Object { $_ -match '^\s*\d+ tests, \d+ passed, \d+ failed' } | Select-Object -Last 1
if (-not $total) {
  $lines | Select-Object -Last 30
  Write-Output "The simulator gave no totals: the run broke."
  exit 2
}
$cross = [string][char]0x2717
$tick = [string][char]0x2713
for ($i = 0; $i -lt $lines.Count; $i++) {
  $line = $lines[$i]
  if ($line.Contains($cross)) {
    $line.Replace($cross, 'FAIL')
    # a failed case is followed by its reason
    if ($line -match '\.lua > ' -and $i + 1 -lt $lines.Count) { $lines[$i + 1] }
  } elseif ($All -and $line.Contains($tick)) {
    $line.Replace($tick, 'ok  ')
  }
}
Write-Output $total.Trim()
$null = $total -match '(\d+) failed'
if ([int]$Matches[1] -gt 0) { exit 1 }
exit 0
