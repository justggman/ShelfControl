# Shared by tools\sim.ps1, sim-lint.ps1 and sim-errors.ps1 (dot-sourced, not run by hand): one run of the
# simulator in a folder of its own under %TEMP% (so runs can go side by side), the add-on as the game would
# load it, the stand, the cases, and other add-ons copied read-only from the game.
# Messages are in English on purpose: Windows PowerShell 5.1 garbles non-ASCII text in scripts saved without a BOM.

$script:GameAddOns = 'C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns'

function Get-SimExe([string]$Sim) {
  if ($Sim) { return $Sim }
  return (Join-Path $env:LOCALAPPDATA 'Programs\WoW UI Simulator Forever\wow-sim.exe')
}

function Get-SimPython([string]$Python, [string]$proj) {
  if ($Python) { return $Python }
  $venvRoot = Split-Path -Parent $proj
  if ((Split-Path -Leaf $venvRoot) -eq 'addons') { $venvRoot = Split-Path -Parent $venvRoot }
  return (Join-Path $venvRoot '.venv\Scripts\python.exe')
}

function Test-GameRunning {
  return [bool](Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -like 'Wow*' })
}

# The names given and the add-ons they require (## Dependencies / ## RequiredDeps) found in $from.
function Resolve-WithAddOns([string[]]$names, [string]$from) {
  $todo = New-Object System.Collections.Queue
  foreach ($n in $names) { if ($n) { $todo.Enqueue($n.Trim()) } }
  $seen = [ordered]@{}
  while ($todo.Count -gt 0) {
    $n = $todo.Dequeue()
    if ($seen.Contains($n)) { continue }
    $dir = Join-Path $from $n
    if (-not (Test-Path $dir)) { throw "No add-on $n in $from" }
    $seen[$n] = $dir
    $toc = Join-Path $dir "$n.toc"
    if (-not (Test-Path $toc)) { continue }
    foreach ($line in (Get-Content $toc -Encoding UTF8)) {
      if ($line -match '^##\s*(Dependencies|RequiredDeps|Dep[^:]*)\s*:\s*(.*)$') {
        foreach ($d in ($Matches[2] -split ',')) {
          $d = $d.Trim()
          if ($d -and (Test-Path (Join-Path $from $d))) { $todo.Enqueue($d) }
        }
      }
    }
  }
  return $seen
}

# Makes the run's folder: addons\<add-on> (the files its .toc lists, plus the cases that match $Case in its
# tests\), addons\!SC_Stand, wtf\, and extra\<add-on> for each of $With. Returns the run.
function New-SimRun {
  param(
    [string]$Proj,
    [string]$Python,
    [string]$Case = '*',
    [switch]$Demo,
    [string[]]$With,
    [string]$WithFrom
  )
  $toc = Get-ChildItem $Proj -Filter '*.toc' | Select-Object -First 1
  $name = $toc.BaseName
  $root = Join-Path $env:TEMP ('shelf-sim-' + [guid]::NewGuid().ToString('N').Substring(0, 10))
  $addons = Join-Path $root 'addons'
  $wtf = Join-Path $root 'wtf'
  $dst = Join-Path $addons $name
  $stand = Join-Path $addons '!SC_Stand'
  $tests = Join-Path $dst 'tests'
  New-Item -ItemType Directory -Force $tests, $stand, $wtf | Out-Null
  $run = [pscustomobject]@{ Root = $root; Name = $name; Addons = $addons; Wtf = $wtf; Tests = $tests; Cases = @(); With = @(); Paths = @($addons) }
  try {
    $files = @($toc.Name) + @(Get-Content $toc.FullName -Encoding UTF8 | Where-Object { $_ -match '^[^#].*\.lua\s*$' } | ForEach-Object { $_.Trim() })
    foreach ($f in $files) {
      $to = Join-Path $dst $f
      New-Item -ItemType Directory -Force (Split-Path -Parent $to) | Out-Null
      Copy-Item (Join-Path $Proj $f) $to -Force
    }
    Copy-Item (Join-Path $Proj 'tests\sim\stand\*') $stand -Force
    $pattern = $Case
    if ($pattern -notmatch '[\*\?]') { $pattern = "*$pattern*" }
    $cases = @(Get-ChildItem (Join-Path $Proj 'tests\sim\cases') -Filter '*.lua' | Where-Object { $_.Name -like $pattern })
    foreach ($c in $cases) { Copy-Item $c.FullName $tests -Force }
    $run.Cases = @($cases | ForEach-Object { $_.Name })
    # The stand loads first: the copy of the add-on names it as a dependency.
    $utf8 = New-Object Text.UTF8Encoding($false)
    $tocDst = Join-Path $dst $toc.Name
    $text = [IO.File]::ReadAllText($tocDst, [Text.Encoding]::UTF8) -replace '(?m)^(## Interface: [^\r\n]*)', ('$1' + "`r`n## Dependencies: !SC_Stand")
    [IO.File]::WriteAllText($tocDst, $text, $utf8)
    $env:PYTHONIOENCODING = 'utf-8'
    $bags = Join-Path $Proj 'tests\fixtures\bagdata.json'
    if ($Demo) { $bags = Join-Path $Proj 'tests\fixtures\demo_bagdata.json' }
    & $Python (Join-Path $Proj 'tests\sim\gen_bagdata.py') $bags (Join-Path $stand 'BagData.lua') | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "The bags' content was not written (tests\sim\gen_bagdata.py)." }
    if ($With) {
      if (-not $WithFrom) {
        $WithFrom = $script:GameAddOns
        if (Test-GameRunning) { throw "The game is running: its add-ons are not read now (close it, or pass -WithFrom <a copy>)." }
      }
      $extra = Join-Path $root 'extra'
      New-Item -ItemType Directory -Force $extra | Out-Null
      $found = Resolve-WithAddOns ($With | ForEach-Object { $_ -split ',' }) $WithFrom
      foreach ($n in $found.Keys) {
        Copy-Item $found[$n] (Join-Path $extra $n) -Recurse -Force
      }
      $run.With = @($found.Keys)
      $run.Paths += $extra
    }
  } catch {
    Remove-SimRun $run
    throw
  }
  return $run
}

function Remove-SimRun($run) {
  if ($run -and $run.Root -and (Test-Path $run.Root) -and ((Split-Path -Leaf $run.Root) -like 'shelf-sim-*')) {
    Remove-Item $run.Root -Recurse -Force -ErrorAction SilentlyContinue
  }
}

# The simulator's options for a run, before the subcommand.
function Get-SimArgs($run) {
  $a = @('--allow-ui-version-mismatch', '--no-saved-vars', '--session-wtf-path', $run.Wtf)
  foreach ($p in $run.Paths) { $a += @('--addons-path', $p) }
  return $a
}

function ConvertTo-Plain($lines) {
  return @($lines | ForEach-Object { "$_" -replace '\x1b\[[0-9;]*m', '' })
}

# Writes a .lua for --exec-lua: UTF-8 without a BOM. Returns its path.
function Write-SimLua($run, [string]$file, [string]$text) {
  $path = Join-Path $run.Root $file
  [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding($false)))
  return $path
}

# One error line as the tools show it: no "Lua Error: " copy prefix, no run folder in paths.
function Format-SimError([string]$line) {
  $t = $line.Trim() -replace '^Lua Error: ', ''
  $t = $t -replace '@?[A-Za-z]:[/\\][^\s:]*?shelf-sim-[0-9a-f]+[/\\](addons|extra)[/\\]', ''
  $t = $t -replace '\.\.\.[^\s:]*?[/\\](addons|extra)[/\\]', ''
  $t = $t -replace '^\[exec-lua\] error: Lua error: ', '[exec-lua] '
  return $t
}

# The errors in the text of a screenshot run ("Lua error: ..." and "[exec-lua] error: ..." lines; the
# stack under them, the scene's own report and the "suppressed" repeats left out), each once: { Text; Source }.
function Get-ShotErrors($lines) {
  $seen = @{}
  foreach ($l in $lines) {
    if ($l.Contains('SC| ')) { continue }
    if ($l -notmatch '^(Lua error: |\[exec-lua\] error: )') { continue }
    $t = Format-SimError ($l -replace '^Lua error: ', '')
    $t = Format-SimError $t
    if ($seen.ContainsKey($t)) { continue }
    $seen[$t] = $true
    [pscustomobject]@{ Text = $t; Source = (Get-ErrorSource $t) }
  }
}

# The add-on's errors that its ns.Safe caught and wrote to chat (the scene report's "adderr" lines).
function Get-CaughtErrors($report, [string]$addon) {
  foreach ($a in $report.AddErr) { [pscustomobject]@{ Text = (Format-SimError $a); Source = $addon } }
}

# Who an error belongs to: the add-on named in it, "scene" for the script a tool ran, else "unknown".
function Get-ErrorSource([string]$t) {
  if ($t -match 'addon=([^\s]+)') { return $Matches[1] }
  if ($t -match '^\[exec-lua\]') { return 'scene' }
  if ($t -match 'Interface/AddOns/([^/]+)/') { return $Matches[1] }
  if ($t -match '^([^/:\s\[]+)/[^:\s]*\.(lua|xml):') { return $Matches[1] }
  return 'unknown'
}

# tests\sim\errors-baseline.txt: "<add-on or *> | <regex>" per line; an error that matches a line whose
# add-on is loaded in the run (or *) is known and not the add-on's fault.
function Get-ErrorBaseline([string]$proj) {
  $list = @()
  $file = Join-Path $proj 'tests\sim\errors-baseline.txt'
  if (-not (Test-Path $file)) { return $list }
  foreach ($line in (Get-Content $file -Encoding UTF8)) {
    if ($line -match '^\s*#' -or -not $line.Trim()) { continue }
    $parts = $line -split '\s\|\s', 2
    if ($parts.Count -eq 2) { $list += [pscustomobject]@{ When = $parts[0].Trim(); Re = $parts[1].Trim() } }
  }
  return $list
}

function Test-KnownError([string]$t, $baseline, [string[]]$present) {
  foreach ($b in $baseline) {
    if (($b.When -eq '*' -or $present -contains $b.When) -and $t -match $b.Re) { return $true }
  }
  return $false
}

# A scene wrapped for --exec-lua: SC_KIT.SceneStart puts the bag where the player keeps it, the scene runs
# inside xpcall, then SC_KIT.SceneEnd reports (see Kit.lua).
function Write-SceneLua($run, [string]$scenePath, [string]$file, [switch]$Lint, [string[]]$AddOns) {
  $body = [IO.File]::ReadAllText($scenePath, [Text.Encoding]::UTF8)
  $names = ($AddOns | ForEach-Object { '"' + $_ + '"' }) -join ', '
  $lintLua = 'false'
  if ($Lint) { $lintLua = 'true' }
  $text = "SC_KIT.SceneStart()`nlocal __ok, __err = xpcall(function()`n" + $body + "`nend, function(e) return tostring(e) end)`n" +
    "SC_KIT.SceneEnd(__ok, __err, { lint = $lintLua, addons = { $names } })`n"
  return (Write-SimLua $run $file $text)
}

# The "SC| " lines of a scene's report, from the simulator's text (stdout of screenshot, or lua-errors JSON).
function Get-SceneReport($lines) {
  $r = [pscustomobject]@{ Ran = $false; Error = $null; Loaded = @{}; Rects = @(); Lint = @(); AddErr = @() }
  foreach ($l in $lines) {
    $i = $l.IndexOf('SC| ')
    if ($i -lt 0) { continue }
    $s = $l.Substring($i + 4)
    if ($s -eq 'scene ok') { $r.Ran = $true }
    elseif ($s.StartsWith('scene error ')) { $r.Ran = $true; $r.Error = $s.Substring(12) }
    elseif ($s.StartsWith('loaded')) {
      foreach ($p in ($s.Substring(6).Trim() -split ' ')) { if ($p -match '^(.+)=(true|false)$') { $r.Loaded[$Matches[1]] = ($Matches[2] -eq 'true') } }
    }
    elseif ($s.StartsWith('rect ')) {
      $p = $s.Substring(5) -split ' '
      $r.Rects += [pscustomobject]@{ Name = $p[0]; X0 = [double]$p[1]; Y0 = [double]$p[2]; X1 = [double]$p[3]; Y1 = [double]$p[4] }
    }
    elseif ($s.StartsWith('lint ')) { $r.Lint += $s.Substring(5) }
    elseif ($s.StartsWith('adderr ')) { $r.AddErr += $s.Substring(7) }
  }
  return $r
}

# Runs simulators side by side, at most $Throttle at a time. Each job has Args (a list); it gets Text and
# ErrText (stdout and stderr, read to their end: the simulator's output can outlive its process), ExitCode
# and Seconds. Sound is off.
function Invoke-SimBatch([string]$sim, $jobs, [int]$Throttle = 6) {
  $queue = [System.Collections.Queue]::new(@($jobs))
  $live = @()
  while ($queue.Count -gt 0 -or $live.Count -gt 0) {
    while ($queue.Count -gt 0 -and $live.Count -lt $Throttle) {
      $j = $queue.Dequeue()
      $psi = New-Object System.Diagnostics.ProcessStartInfo
      $psi.FileName = $sim
      if ($j.Exe) { $psi.FileName = $j.Exe }
      $psi.Arguments = ($j.Args | ForEach-Object { '"' + $_ + '"' }) -join ' '
      $psi.UseShellExecute = $false
      $psi.CreateNoWindow = $true
      $psi.RedirectStandardOutput = $true
      $psi.RedirectStandardError = $true
      $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
      $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
      $psi.EnvironmentVariables['WOW_SIM_NO_SOUND'] = '1'
      $p = [System.Diagnostics.Process]::Start($psi)
      $j | Add-Member -Force -NotePropertyMembers @{ Proc = $p; Start = (Get-Date); OutTask = $p.StandardOutput.ReadToEndAsync(); ErrTask = $p.StandardError.ReadToEndAsync() }
      $live += $j
    }
    Start-Sleep -Milliseconds 50
    $still = @()
    foreach ($j in $live) {
      if ($j.Proc.HasExited -and $j.OutTask.IsCompleted -and $j.ErrTask.IsCompleted) {
        $j | Add-Member -Force -NotePropertyMembers @{ Seconds = ((Get-Date) - $j.Start).TotalSeconds; Text = $j.OutTask.Result; ErrText = $j.ErrTask.Result; ExitCode = $j.Proc.ExitCode }
        $j.Proc.Dispose()
      } else { $still += $j }
    }
    $live = $still
  }
}

# Runs scenes side by side, each its own simulator in lua-errors mode with its own WTF folder. Returns per
# scene: Name, Report (Get-SceneReport), Errors (each { Text; Source }, the report itself left out), Seconds.
function Invoke-SimScenes($run, [string]$sim, $scenes, [switch]$Lint, [int]$Throttle = 6) {
  $jobs = @(New-SceneJobs $run $scenes -Lint:$Lint)
  Invoke-SimBatch $sim $jobs $Throttle
  return @(Read-SceneJobs $jobs)
}

# The jobs of Invoke-SimBatch for scenes (one simulator each); Read-SceneJobs reads them when done.
function New-SceneJobs($run, $scenes, [switch]$Lint) {
  $addons = @($run.Name, '!SC_Stand') + $run.With
  $jobs = @()
  $i = 0
  foreach ($sc in $scenes) {
    $i++
    $lua = Write-SceneLua $run $sc.Path "scene-$i.lua" -Lint:$Lint -AddOns $addons
    $wtf = Join-Path $run.Root "wtf-$i"
    New-Item -ItemType Directory -Force $wtf | Out-Null
    $sa = @('--allow-ui-version-mismatch', '--no-saved-vars', '--session-wtf-path', $wtf)
    foreach ($p in $run.Paths) { $sa += @('--addons-path', $p) }
    $sa += @('--exec-lua', "@$lua", 'lua-errors', '--allow-ui-version-mismatch', '--session-wtf-path', $wtf)
    $jobs += [pscustomobject]@{ Name = $sc.Name; Args = $sa; AddOn = $run.Name }
  }
  return $jobs
}

function Read-SceneJobs($jobs) {
  $results = @()
  foreach ($j in $jobs) {
    $text = [string]$j.Text
    $msgs = @()
    $k = $text.IndexOf("`n[")
    if ($text.TrimStart([char]0xFEFF).StartsWith('[')) { $k = 0 }
    if ($k -ge 0) {
      try { $arr = ConvertFrom-Json ($text.Substring($k).Trim().TrimStart([char]0xFEFF)); $msgs = @(foreach ($e in $arr) { [string]$e.message }) } catch { $msgs = @() }
    }
    $reportLines = @()
    $errors = @()
    $seen = @{}
    foreach ($m in $msgs) {
      if ($m.Contains('SC| scene')) { if (-not $reportLines.Count) { $reportLines = @($m -split "`n") }; continue }
      $t = Format-SimError (($m -split "`n")[0])
      if ($seen.ContainsKey($t)) { continue }
      $seen[$t] = $true
      $errors += [pscustomobject]@{ Text = $t; Source = (Get-ErrorSource $t) }
    }
    $report = Get-SceneReport $reportLines
    $errors += @(Get-CaughtErrors $report $j.AddOn)
    $results += [pscustomobject]@{ Name = $j.Name; Report = $report; Errors = $errors; Seconds = $j.Seconds; Raw = $text }
  }
  return $results
}

# The scenes of tests\sim\scenes (and page\ as page/<name>): all, or the ones whose name matches $pattern.
function Get-SimScenes([string]$proj, [string]$pattern) {
  $dir = Join-Path $proj 'tests\sim\scenes'
  $list = @(Get-ChildItem $dir -Filter '*.lua' -Recurse | ForEach-Object {
    $rel = $_.FullName.Substring($dir.Length + 1) -replace '\\', '/'
    [pscustomobject]@{ Name = ($rel -replace '\.lua$', ''); Path = $_.FullName }
  })
  if ($pattern) {
    $exact = @($list | Where-Object { $_.Name -eq $pattern })
    if ($exact.Count) { return $exact }
    $p = $pattern
    if ($p -notmatch '[\*\?]') { $p = "*$p*" }
    $list = @($list | Where-Object { $_.Name -like $p })
  }
  return $list
}

# "<line>  [<scene>]" or "<line>  [<n> scenes: a, b, c ...]" for a line found in several scenes.
function Format-ByScene($by) {
  foreach ($l in $by.Keys) {
    $names = @($by[$l])
    $where = $names[0]
    if ($names.Count -gt 1) {
      $where = "$($names.Count) scenes: " + (($names | Select-Object -First 3) -join ', ')
      if ($names.Count -gt 3) { $where += ' ...' }
    }
    "$l  [$where]"
  }
}

# Scenes that did not run to their end or stopped on an error: one line each.
function Get-BrokenLines($results) {
  foreach ($r in $results) {
    if (-not $r.Report.Ran) { "BROKEN $($r.Name): the scene did not run to its end (sim-errors.ps1 -Scene $($r.Name) shows why)" }
    elseif ($r.Report.Error) { "BROKEN $($r.Name): $($r.Report.Error)" }
  }
}

# What SC_KIT.Lint found, the same finding of many scenes as one line. Returns { Lines; Count }.
function Get-LintLines($results) {
  $by = [ordered]@{}
  foreach ($r in $results) {
    foreach ($l in $r.Report.Lint) {
      if (-not $by.Contains($l)) { $by[$l] = @() }
      $by[$l] += $r.Name
    }
  }
  return [pscustomobject]@{ Lines = @(Format-ByScene $by); Count = $by.Count }
}

# Errors not in tests\sim\errors-baseline.txt, by add-on ("<add-on>: <error>  [scenes]"), and the add-ons
# of the run the game did not load. Returns { Lines; New; Known; BySource }.
function Get-ErrorLines($results, [string]$proj, [string[]]$present) {
  $baseline = Get-ErrorBaseline $proj
  $by = [ordered]@{}
  $known = @{}
  $sources = [ordered]@{}
  $lines = @()
  foreach ($n in $present) {
    $missing = @($results | Where-Object { $_.Report.Ran -and -not $_.Report.Loaded[$n] })
    if ($missing.Count) { $lines += "not loaded: $n in $($missing.Count) scenes (wrong ## Interface, a missing dependency or an error while loading?)" }
  }
  foreach ($r in $results) {
    foreach ($e in $r.Errors) {
      if (Test-KnownError $e.Text $baseline $present) { $known[$e.Text] = $true; continue }
      $key = "$($e.Source): $($e.Text)"
      if (-not $by.Contains($key)) { $by[$key] = @(); $sources[$e.Source] = 1 + [int]$sources[$e.Source] }
      $by[$key] += $r.Name
    }
  }
  # the add-on's own errors first, then the others by name
  $order = @($by.Keys | Sort-Object { if ($_ -like "$($present[0]):*") { 0 } elseif ($_ -like 'scene:*') { 1 } else { 2 } }, { $_ })
  $sorted = [ordered]@{}
  foreach ($k in $order) { $sorted[$k] = $by[$k] }
  $lines += @(Format-ByScene $sorted)
  return [pscustomobject]@{ Lines = $lines; New = $by.Count; Known = $known.Count; BySource = $sources }
}

# Prints at most $Max lines: the first ones and how many more there are.
function Write-Capped($lines, [int]$Max) {
  $lines = @($lines)
  if ($lines.Count -gt $Max) { $lines[0..($Max - 2)]; "... and $($lines.Count - $Max + 1) more lines" } else { $lines }
}

# The output of run-tests: the failed cases with their reasons (every case too with -All) and the totals
# line. Returns { Lines; Total (empty when the run broke); Failed }.
function Read-CaseRun($lines, [switch]$All) {
  $lines = @($lines)
  $out = @()
  $total = $lines | Where-Object { $_ -match '^\s*\d+ tests, \d+ passed, \d+ failed' } | Select-Object -Last 1
  $cross = [string][char]0x2717
  $tick = [string][char]0x2713
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $line = $lines[$i]
    if ($line.Contains($cross)) {
      $out += $line.Replace($cross, 'FAIL')
      # a failed case is followed by its reason
      if ($line -match '\.lua > ' -and $i + 1 -lt $lines.Count) { $out += $lines[$i + 1] }
    } elseif ($All -and $line.Contains($tick)) {
      $out += $line.Replace($tick, 'ok  ')
    }
  }
  $failed = 0
  if ($total -and $total -match '(\d+) failed') { $failed = [int]$Matches[1] }
  if ($total) { $total = $total.Trim() }
  return [pscustomobject]@{ Lines = $out; Total = $total; Failed = $failed }
}
