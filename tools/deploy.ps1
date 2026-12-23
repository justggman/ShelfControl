# Copies the add-on into the game (WoW Forever) for a local test, after the stand (tools\test.ps1)
# and the simulator cases (tools\sim.ps1) pass.
# Refuses while the game is running: files changed under a running client are not picked up
# reliably, and the saved variables are rewritten when the game exits.
#   powershell -ExecutionPolicy Bypass -File tools\deploy.ps1
#   powershell -ExecutionPolicy Bypass -File tools\deploy.ps1 -Game "<path to _forever_>"
# Only the files the .toc lists (and the .toc itself) are copied, into the same folders; any other file
# of the add-on's folder in the game is removed. The version line gets
# "<last version in CHANGELOG.md>-dev-<git hash>" instead of the packager's @project-version@.
# Messages are in English on purpose: Windows PowerShell 5.1 garbles non-ASCII text in scripts saved without a BOM.
param(
  [string]$Game = 'C:\Program Files (x86)\World of Warcraft\_forever_',
  [switch]$NoTests
)
$proj = Split-Path -Parent $PSScriptRoot

$running = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '^Wow' -and $_.ProcessName -notmatch '^(wow-sim|wowlua)' })
if ($running.Count -gt 0) {
  Write-Output "The game is running ($($running[0].ProcessName)): close it first. Nothing was copied."
  exit 3
}
if (-not $NoTests) {
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'test.ps1')
  if ($LASTEXITCODE -ne 0) { Write-Output "Tests failed: nothing was copied."; exit 1 }
  # The same add-on on the game's own templates (skipped where the simulator is not installed).
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'sim.ps1')
  if ($LASTEXITCODE -ne 0) { Write-Output "Simulator cases failed: nothing was copied."; exit 1 }
}
$addons = Join-Path $Game 'Interface\AddOns'
if (-not (Test-Path $addons)) { Write-Output "Game folder not found: $addons"; exit 2 }

$toc = Get-ChildItem $proj -Filter '*.toc' | Select-Object -First 1
$name = $toc.BaseName
$dst = Join-Path $addons $name
$files = @($toc.Name) + @(Get-Content $toc.FullName -Encoding UTF8 | Where-Object { $_ -match '^[^#].*\.lua\s*$' } | ForEach-Object { $_.Trim() })

New-Item -ItemType Directory -Force $dst | Out-Null
# Files that are no longer part of the add-on must not linger in the game folder.
Get-ChildItem $dst -File -Recurse | Where-Object { $files -notcontains $_.FullName.Substring($dst.Length + 1) } | Remove-Item -Force
foreach ($f in $files) {
  $to = Join-Path $dst $f
  New-Item -ItemType Directory -Force (Split-Path -Parent $to) | Out-Null
  Copy-Item (Join-Path $proj $f) $to -Force
}

$hash = (& git -C $proj rev-parse --short HEAD 2>$null)
if (-not $hash) { $hash = 'local' }
$ver = 'dev'
$head = Select-String -Path (Join-Path $proj 'CHANGELOG.md') -Pattern '^## (\S+)' | Select-Object -First 1
if ($head) { $ver = $head.Matches[0].Groups[1].Value }
$version = "$ver-dev-$hash"
$tocDst = Join-Path $dst $toc.Name
$text = [IO.File]::ReadAllText($tocDst, [Text.Encoding]::UTF8).Replace('@project-version@', $version)
[IO.File]::WriteAllText($tocDst, $text, (New-Object Text.UTF8Encoding($false)))

$bad = 0
foreach ($f in $files) {
  if ($f -eq $toc.Name) { continue }
  if ((Get-FileHash (Join-Path $proj $f)).Hash -ne (Get-FileHash (Join-Path $dst $f)).Hash) { $bad++; Write-Output "MISMATCH $f" }
}
Write-Output "deployed $name ($version) to $dst ($($files.Count) files, mismatches: $bad). A new add-on needs a full game start."
exit $bad
