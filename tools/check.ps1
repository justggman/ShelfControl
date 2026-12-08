# Every check in one go, side by side: the rules and texts in real Lua (tools\test.ps1), the cases in
# wow-ui-sim (tools\sim.ps1), the layout lint (tools\sim-lint.ps1) and the Lua errors (tools\sim-errors.ps1)
# of every scene of tests\sim\scenes. Prints only what failed (at most -Max lines) and one line of totals.
#   powershell -ExecutionPolicy Bypass -File tools\check.ps1
#   ... -With EllesmereUI,ForeverPlusPlus        the cases and scenes with the player's add-ons beside it
#       (copied read-only from the game's AddOns, not while the game runs; -WithFrom <folder> for a copy)
# Exit: 0 all fine, 1 a failure, 2 a run could not start.
# Messages are in English on purpose: Windows PowerShell 5.1 garbles non-ASCII text in scripts saved without a BOM.
param(
  [string[]]$With,
  [string]$WithFrom,
  [string]$Sim,
  [string]$Python,
  [int]$Max = 40,
  [int]$Throttle = 8
)
$proj = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'sim-common.ps1')
$start = Get-Date
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$Sim = Get-SimExe $Sim
$Python = Get-SimPython $Python $proj
if (-not (Test-Path $Python)) { Write-Output "No Python: $Python (pass -Python <python.exe>)"; exit 2 }
$hasSim = Test-Path $Sim

$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$rules = [pscustomobject]@{ Name = 'rules'; Exe = $ps
  Args = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot 'test.ps1'), '-Python', $Python) }
$jobs = @($rules)
$run = $null
if ($hasSim) {
  try { $run = New-SimRun -Proj $proj -Python $Python -Case '*' -With $With -WithFrom $WithFrom } catch { Write-Output "$_"; exit 2 }
}
try {
  if ($run) {
    $cases = [pscustomobject]@{ Name = 'cases'; Args = (Get-SimArgs $run) + @('run-tests', '--allow-ui-version-mismatch', $run.Name) }
    $sceneJobs = @(New-SceneJobs $run @(Get-SimScenes $proj '') -Lint)
    $jobs = @($cases, $rules) + $sceneJobs
    $present = @($run.Name, '!SC_Stand') + $run.With
  }
  Invoke-SimBatch $Sim $jobs $Throttle
} finally {
  if ($run) { Remove-SimRun $run }
}

$fail = @()
$sum = @()
$bad = $false

# the rules: test.ps1 prints the failed checks and its totals line
$rl = @(([string]$rules.Text) -split "`r?`n" | Where-Object { $_.Trim() })
$rt = $rl | Where-Object { $_ -match '^checks: ' } | Select-Object -Last 1
if (-not $rt -or $rules.ExitCode -ne 0) {
  $bad = $true
  $fail += @($rl | Where-Object { $_ -notmatch '^checks: ' } | ForEach-Object { "[rules] $_" })
  if (-not $rt) { $fail += "[rules] test.ps1 gave no totals (exit $($rules.ExitCode)): $(([string]$rules.ErrText).Trim())" }
}
if ($rt -match 'checks: (\d+), passed: \d+, failed: (\d+)') { $sum += "rules $($Matches[1])/$($Matches[2]) failed" } else { $sum += 'rules broke' }

if ($run) {
  $cl = ConvertTo-Plain ((([string]$cases.Text) + "`n" + ([string]$cases.ErrText)) -split "`r?`n")
  $cr = Read-CaseRun $cl
  if (-not $cr.Total) {
    $bad = $true
    $fail += @($cl | Where-Object { $_.Trim() } | Select-Object -Last 5 | ForEach-Object { "[cases] $_" })
    $fail += '[cases] the simulator gave no totals: the run broke'
    $sum += 'cases broke'
  } else {
    if ($cr.Failed) { $bad = $true }
    $fail += @($cr.Lines | ForEach-Object { "[cases] $($_.Trim())" })
    $null = $cr.Total -match '(\d+) tests'
    $sum += "cases $($Matches[1])/$($cr.Failed) failed"
  }

  $results = @(Read-SceneJobs $sceneJobs)
  $broken = @(Get-BrokenLines $results)
  $lint = Get-LintLines $results
  $err = Get-ErrorLines $results $proj $present
  if ($broken.Count -or $lint.Count -or $err.Lines.Count) { $bad = $true }
  $fail += @($broken | ForEach-Object { "[scene] $_" })
  $fail += @($err.Lines | ForEach-Object { "[errors] $_" })
  $fail += @($lint.Lines | ForEach-Object { "[lint] $_" })
  $sum += "scenes $($results.Count): lint $($lint.Count), errors $($err.New) new/$($err.Known) known, broken $($broken.Count)"
  if ($run.With.Count) { $sum += "with $($run.With -join ' ')" }
} else {
  $sum += "sim skipped: no simulator at $Sim"
}

$fail = @($fail | ForEach-Object { if ($_.Length -gt 220) { $_.Substring(0, 217) + '...' } else { $_ } })
Write-Capped $fail ($Max - 1)
$word = 'ok'
if ($bad) { $word = 'FAILED' }
Write-Output ("check {0}: {1}; {2:0} s" -f $word, ($sum -join ', '), ((Get-Date) - $start).TotalSeconds)
if ($bad) { exit 1 }
exit 0
