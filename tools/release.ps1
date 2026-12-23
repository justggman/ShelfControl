# Releases the version at the top of CHANGELOG.md in one run, so that a release is one command.
#   powershell -ExecutionPolicy Bypass -File tools\release.ps1               # deploy, tag, push, wait for Actions
#   powershell -ExecutionPolicy Bypass -File tools\release.ps1 -DryRun       # only the checks and a test package
#   powershell -ExecutionPolicy Bypass -File tools\release.ps1 -Status       # where the release of a version stands
#   powershell -ExecutionPolicy Bypass -File tools\release.ps1 -ManualUpload # hand upload, see below
#
# Default: checks first and changes nothing if one fails (game closed, clean main, not behind origin, version
# from the first "## X.Y.Z" of CHANGELOG.md, no tag vX.Y.Z here or on origin). Then tools\deploy.ps1 (tests,
# simulator, copy into the game), an annotated tag vX.Y.Z, push of main, push of the tag. GitHub Actions
# (.github\workflows\release.yml) builds and uploads the package; the script waits up to -WaitSeconds for that
# run and reports. It never uploads by itself when Actions is down: the tag stays on GitHub and the run starts
# when GitHub delivers the push.
#
# -ManualUpload is the fallback for when the maintainer wants the release now while Actions is down. It needs the
# tag on origin, cancels a run of it that waits, builds the package from the tag the way the packager does
# (tools\release_pack.py), creates or completes the GitHub release, uploads to CurseForge (token: user
# variable CF_API_KEY, never printed) and writes the CurseForge file id into the release notes. The workflow
# skips a tag whose release already holds the package, so a run that starts later adds no second file.
# Run it again after a failure: what is already done is skipped.
#
# The last line is "RESULT <word>: <details>"; the exit code goes with the word:
#   0 released / dry-run-ok / manual-done    1 refused (nothing changed)    2 deploy-failed (nothing tagged)
#   3 push-failed    4 actions-not-started    5 actions-running    6 actions-failed    7 release-missing
#   8 manual-failed
# Messages are in English on purpose: Windows PowerShell 5.1 garbles non-ASCII text in scripts saved without a BOM.
param(
  [switch]$ManualUpload,
  [switch]$Status,
  [switch]$DryRun,
  [string]$Version,
  [int]$WaitSeconds = 90,
  [string]$Repo = 'justggman/ShelfControl',
  [string]$Remote = 'origin',
  [string]$Game = 'C:\Program Files (x86)\World of Warcraft\_forever_',
  [string]$Python
)
$proj = Split-Path -Parent $PSScriptRoot
$venvRoot = Split-Path -Parent $proj
if ((Split-Path -Leaf $venvRoot) -eq 'addons') { $venvRoot = Split-Path -Parent $venvRoot }
if (-not $Python) { $Python = Join-Path $venvRoot '.venv\Scripts\python.exe' }
$pack = Join-Path $PSScriptRoot 'release_pack.py'
$addon = 'ShelfControl'
$guardText = 'released by hand'   # the name of the workflow step that skips a tag released by hand
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$codes = @{ 'released' = 0; 'dry-run-ok' = 0; 'manual-done' = 0; 'refused' = 1; 'deploy-failed' = 2;
  'push-failed' = 3; 'actions-not-started' = 4; 'actions-running' = 5; 'actions-failed' = 6;
  'release-missing' = 7; 'manual-failed' = 8 }
function Finish([string]$word, [string]$details) {
  Write-Output "RESULT ${word}: $details"
  exit $codes[$word]
}
function Invoke-Git { $out = & git -C $proj @args 2>$null; $script:gitCode = $LASTEXITCODE; return $out }

function Get-ChangelogVersion {
  $head = Select-String -Path (Join-Path $proj 'CHANGELOG.md') -Pattern '^## (\d+\.\d+\.\d+)\s*$' | Select-Object -First 1
  if ($head) { return $head.Matches[0].Groups[1].Value }
  return $null
}

function Test-RemoteTag([string]$tag) {
  # $true / $false, or $null when origin could not be asked.
  $out = Invoke-Git ls-remote --tags $Remote "refs/tags/$tag"
  if ($gitCode -ne 0) { return $null }
  return [bool]$out
}

function Get-Runs([string]$tag) {
  # Runs of the Release workflow for this tag, newest first; $null when GitHub could not be asked.
  $json = & gh run list -R $Repo --workflow release.yml --branch $tag --event push -L 10 `
    --json databaseId,status,conclusion,url,createdAt 2>$null
  if ($LASTEXITCODE -ne 0 -or -not $json) { return $null }
  # PowerShell 5.1 emits a JSON array as one object; the comma keeps an empty list from turning into $null.
  $list = @(($json -join "`n") | ConvertFrom-Json | ForEach-Object { $_ })
  return , $list
}

function Get-Release([string]$tag) {
  # @{ exists; zip; notes } for the GitHub release of the tag; $null when GitHub could not be asked.
  $json = & gh release view $tag -R $Repo --json assets,body 2>&1
  if ($LASTEXITCODE -ne 0) {
    if (($json -join ' ') -match 'release not found') { return @{ exists = $false; zip = $false; notes = '' } }
    return $null
  }
  $r = ($json -join "`n") | ConvertFrom-Json
  $names = @($r.assets | ForEach-Object { $_.name })
  return @{ exists = $true; zip = ($names -contains "$addon-$tag-forever.zip"); notes = [string]$r.body }
}

function Get-ActionsHealth {
  try {
    $c = (Invoke-RestMethod 'https://www.githubstatus.com/api/v2/components.json' -TimeoutSec 15).components |
      Where-Object { $_.name -eq 'Actions' } | Select-Object -First 1
    if ($c) { return $c.status }
  } catch {}
  return 'unknown'
}

function Show-Run($run) { if ($run) { "run $($run.databaseId) $($run.status)/$($run.conclusion) $($run.url)" } else { 'no run' } }

# Where the release of $tag stands, as a RESULT word and details. Waits up to $seconds for the run to finish.
function Watch-Release([string]$tag, [int]$seconds) {
  $deadline = (Get-Date).AddSeconds($seconds)
  $run = $null
  while ($true) {
    $runs = Get-Runs $tag
    $run = if ($runs) { $runs[0] } else { $null }
    if ($run -and $run.status -eq 'completed') { break }
    if ((Get-Date) -ge $deadline) { break }
    Start-Sleep -Seconds 10
  }
  if (-not $run) {
    $rel = Get-Release $tag
    if ($rel -and $rel.zip) { return @('released', "$tag has its package on GitHub (no Actions run: released by hand?) https://github.com/$Repo/releases/tag/$tag") }
    return @('actions-not-started', "$tag is on GitHub; no Release run appeared in ${seconds}s. GitHub Actions status: $(Get-ActionsHealth). The run starts when GitHub delivers the push; nothing was uploaded by hand.")
  }
  if ($run.status -ne 'completed') {
    return @('actions-running', "$tag is on GitHub; $(Show-Run $run) did not finish in ${seconds}s. GitHub Actions status: $(Get-ActionsHealth).")
  }
  if ($run.conclusion -ne 'success') { return @('actions-failed', "$(Show-Run $run)") }
  $rel = Get-Release $tag
  if (-not $rel -or -not $rel.zip) { return @('release-missing', "$(Show-Run $run), but the GitHub release of $tag has no $addon-$tag-forever.zip") }
  return @('released', "$tag built by $(Show-Run $run); release https://github.com/$Repo/releases/tag/$tag")
}

# --- version -------------------------------------------------------------------------------------------
$ver = if ($Version) { $Version.TrimStart('v') } else { Get-ChangelogVersion }
if (-not $ver) { Finish 'refused' 'no "## X.Y.Z" heading in CHANGELOG.md' }
$tag = "v$ver"
Write-Output "Shelf Control $ver ($tag)"

# --- status --------------------------------------------------------------------------------------------
if ($Status) {
  $wait = if ($PSBoundParameters.ContainsKey('WaitSeconds')) { $WaitSeconds } else { 0 }
  $local = [bool](Invoke-Git tag -l $tag)
  $remoteTag = Test-RemoteTag $tag
  Write-Output "  tag here: $local, on origin: $remoteTag"
  if ($null -eq $remoteTag) { Finish 'refused' "could not ask $Remote whether $tag exists" }
  if (-not $remoteTag) { Finish 'refused' "$tag is not on ${Remote}: nothing to watch" }
  $r = Watch-Release $tag $wait
  Finish $r[0] $r[1]
}

# --- manual upload -------------------------------------------------------------------------------------
if ($ManualUpload) {
  if (-not (Test-Path $Python)) { Finish 'refused' "Python not found: $Python" }
  $remoteTag = Test-RemoteTag $tag
  if ($null -eq $remoteTag) { Finish 'refused' "could not ask $Remote whether $tag exists" }
  if (-not $remoteTag) { Finish 'refused' "$tag is not on ${Remote}: run the default mode first" }
  if (-not (Invoke-Git tag -l $tag)) { Invoke-Git fetch $Remote "refs/tags/${tag}:refs/tags/$tag" | Out-Null }
  if (-not (Invoke-Git tag -l $tag)) { Finish 'refused' "could not fetch $tag" }
  $wf = (Invoke-Git show "${tag}:.github/workflows/release.yml") -join "`n"
  if ($wf -notmatch [regex]::Escape($guardText)) {
    Finish 'refused' "the workflow of $tag has no step that skips a tag released by hand: a later run would upload a second file to CurseForge"
  }

  $runs = Get-Runs $tag
  if ($null -eq $runs) { Write-Output "  Actions runs: could not ask GitHub (the workflow skip still protects)" }
  $done = @($runs | Where-Object { $_ -and $_.status -eq 'completed' -and $_.conclusion -eq 'success' })
  if ($done.Count -gt 0) { Finish 'refused' "Actions already released $tag ($(Show-Run $done[0])): nothing to upload" }
  foreach ($r in @($runs | Where-Object { $_ -and $_.status -ne 'completed' })) {
    if ($r.status -eq 'in_progress') { Finish 'refused' "$(Show-Run $r) is running: let it finish (tools\release.ps1 -Status -WaitSeconds 120)" }
    if ($DryRun) { Write-Output "  would cancel $(Show-Run $r)"; continue }
    & gh run cancel $r.databaseId -R $Repo 2>$null | Out-Null
    Write-Output "  cancel $(Show-Run $r): exit $LASTEXITCODE"
  }

  $rel = Get-Release $tag
  if ($null -eq $rel) { Finish 'manual-failed' "could not read the GitHub release of $tag" }
  $cfDone = $rel.notes -match 'CurseForge file: (\d+)'
  if ($rel.zip -and $cfDone) { Finish 'manual-done' "$tag is already on GitHub and CurseForge (file $($Matches[1]))" }

  $out = Join-Path $env:TEMP "ShelfControl-release\$tag"
  if (Test-Path $out) { Remove-Item -Recurse -Force $out }
  $p = & $Python $pack pack --proj $proj --tag $tag --out $out | ConvertFrom-Json
  if (-not $p -or -not $p.ok) { Finish 'manual-failed' "package build failed: $($p.error)" }
  Write-Output "  package: $($p.zip) ($($p.files) files)"
  $notes = [IO.File]::ReadAllText($p.changelog, [Text.Encoding]::UTF8)

  if ($DryRun) {
    $u = & $Python $pack upload --zip $p.zip --changelog $p.changelog --display-name "$tag-forever" --dry-run | ConvertFrom-Json
    if ($rel.zip) { Write-Output "  GitHub release: has the package already" }
    elseif ($rel.exists) { Write-Output "  would run: gh release upload $tag <zip> <release.json> --clobber" }
    else { Write-Output "  would run: gh release create $tag <zip> <release.json> --verify-tag --title $tag --notes-file <changelog>" }
    Write-Output "  would upload to $($u.url): $($u.metadata | ConvertTo-Json -Compress), $($u.zip_bytes) bytes, token present: $($u.token_present)"
    Finish 'dry-run-ok' "manual upload of $tag checked; nothing was sent"
  }

  if (-not $rel.zip) {
    if ($rel.exists) { & gh release upload $tag $p.zip $p.json -R $Repo --clobber 2>&1 | ForEach-Object { "$_" } }
    else { & gh release create $tag $p.zip $p.json -R $Repo --verify-tag --title $tag --notes-file $p.changelog 2>&1 | ForEach-Object { "$_" } }
    if ($LASTEXITCODE -ne 0) { Finish 'manual-failed' "GitHub release of $tag failed; CurseForge not touched" }
    Write-Output "  GitHub release: done"
  }
  $u = & $Python $pack upload --zip $p.zip --changelog $p.changelog --display-name "$tag-forever" | ConvertFrom-Json
  if (-not $u -or -not $u.ok) {
    Finish 'manual-failed' "GitHub release has the package; CurseForge upload failed ($($u.status) $($u.error)). Run -ManualUpload again to retry CurseForge only."
  }
  $notesFile = Join-Path $out 'notes.md'
  [IO.File]::WriteAllText($notesFile, $notes.TrimEnd() + "`n`nCurseForge file: $($u.file_id)`n", (New-Object Text.UTF8Encoding($false)))
  & gh release edit $tag -R $Repo --notes-file $notesFile 2>$null | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Output "  warning: the CurseForge file id was not written into the release notes; do not run -ManualUpload again for $tag" }
  Finish 'manual-done' "$tag on GitHub (https://github.com/$Repo/releases/tag/$tag) and CurseForge (file $($u.file_id))"
}

# --- default: checks -----------------------------------------------------------------------------------
$fail = @()
$running = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '^Wow' -and $_.ProcessName -notmatch '^(wow-sim|wowlua)' })
if ($running.Count -gt 0) { $fail += "the game is running ($($running[0].ProcessName))" }
$branch = Invoke-Git rev-parse --abbrev-ref HEAD
if ($branch -ne 'main') { $fail += "on branch '$branch', not main" }
if (Invoke-Git status --porcelain) { $fail += 'the working tree has uncommitted changes' }
if (Invoke-Git tag -l $tag) { $fail += "tag $tag already exists here" }
$remoteTag = Test-RemoteTag $tag
if ($null -eq $remoteTag) { $fail += "could not ask $Remote for tags" } elseif ($remoteTag) { $fail += "tag $tag already exists on $Remote" }
Invoke-Git fetch $Remote main | Out-Null
if ($gitCode -ne 0) { $fail += "could not fetch $Remote/main" }
else {
  $behind = [int](Invoke-Git rev-list --count "HEAD..$Remote/main")
  if ($behind -gt 0) { $fail += "main is $behind commit(s) behind $Remote/main" }
}
& gh auth status -h github.com 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) { $fail += 'gh is not signed in (run gh auth login)' }
$wf = Get-Content (Join-Path $proj '.github\workflows\release.yml') -Raw
if ($wf -notmatch [regex]::Escape($guardText)) { $fail += 'release.yml has no step that skips a tag released by hand' }
if ($fail.Count -gt 0) { Finish 'refused' ($fail -join '; ') }
$commit = Invoke-Git rev-parse --short HEAD
Write-Output "  checks passed: main at $commit, clean, $tag is new"

if ($DryRun) {
  if (Test-Path $Python) {
    $out = Join-Path $env:TEMP "ShelfControl-release\dry-$tag"
    if (Test-Path $out) { Remove-Item -Recurse -Force $out }
    $p = & $Python $pack pack --proj $proj --tag $tag --ref HEAD --out $out | ConvertFrom-Json
    if (-not $p -or -not $p.ok) { Finish 'refused' "test package failed: $($p.error)" }
    Write-Output "  test package of HEAD: $($p.zip) ($($p.files) files)"
  }
  Write-Output "  would run: tools\deploy.ps1; git tag -a $tag -m `"Shelf Control $ver`"; git push $Remote main; git push $Remote $tag; wait ${WaitSeconds}s for the Release run"
  Finish 'dry-run-ok' "$tag can be released from $commit; nothing was changed"
}

# --- default: deploy, tag, push, wait ------------------------------------------------------------------
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'deploy.ps1') -Game $Game
if ($LASTEXITCODE -ne 0) { Finish 'deploy-failed' "tools\deploy.ps1 exit $LASTEXITCODE; nothing was tagged or pushed" }

Invoke-Git tag -a $tag -m "Shelf Control $ver" | Out-Null
if ($gitCode -ne 0) { Finish 'push-failed' "git tag $tag failed; nothing was pushed" }
& git -C $proj push $Remote main 2>&1 | ForEach-Object { "$_" }
if ($LASTEXITCODE -ne 0) {
  Invoke-Git tag -d $tag | Out-Null
  Finish 'push-failed' "push of main failed; the local tag $tag was removed, nothing is on GitHub"
}
& git -C $proj push $Remote $tag 2>&1 | ForEach-Object { "$_" }
if ($LASTEXITCODE -ne 0) { Finish 'push-failed' "main is pushed, the tag $tag is only here: push it again with git push $Remote $tag" }
Write-Output "  pushed main and $tag; waiting up to ${WaitSeconds}s for the Release run"

$r = Watch-Release $tag $WaitSeconds
Finish $r[0] $r[1]
