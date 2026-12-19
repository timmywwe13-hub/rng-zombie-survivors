# Regression sweep. Usage, from the project root:
#
#   powershell -File tests\run_v19.ps1                       # every test
#   powershell -File tests\run_v19.ps1 -Only smoke           # one test
#   powershell -File tests\run_v19.ps1 -Only "smoke boons"   # several
#
# Names are separated by spaces, not commas: some shells split a comma (and a
# plus, and a repeated -Only) into separate arguments before PowerShell ever
# sees them, so `-Only a,b` arrives as a list the runner cannot match. A
# space-separated string survives everywhere.
#
# Every result line is also appended to tests/v19_results.txt, because a child
# shell's stdout is not always visible to whatever started it. Each test's full
# output goes to tests/v19_<name>.log (and .err.txt).
#
# -Trace turns on a line-by-line transcript of the runner itself, for when the
# runner misbehaves rather than a test.
[CmdletBinding()]
param([string]$Only = '', [switch]$Trace)
$ErrorActionPreference = 'Continue'
if ($Trace) { Set-PSDebug -Trace 1 }
$exe = 'C:\Users\Conner\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$root = Split-Path -Parent $PSScriptRoot
$resultsPath = Join-Path $PSScriptRoot 'v19_results.txt'
Add-Content -Path $resultsPath -Value ("# " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + " only=[" + ($Only -join ' ') + "]")
$tests = @(
  @{ n = 'smoke'; a = @('--smoke') },
  @{ n = 'smokedeath'; a = @('--smokedeath') },
  @{ n = 'boss'; a = @('--boss') },
  @{ n = 'descent'; a = @('--descent') },
  @{ n = 'gates'; a = @('--gates') },
  @{ n = 'gates_touch'; a = @('--gates', '--touch') },
  @{ n = 'threat'; a = @('--threat') },
  @{ n = 'contract'; a = @('--contract') },
  @{ n = 'daily'; a = @('--daily') },
  @{ n = 'saveaudit'; a = @('--saveaudit') },
  @{ n = 'dayclock'; a = @('--dayclock') },
  @{ n = 'boons'; a = @('--boons') },
  @{ n = 'seedcheck'; a = @('--seedcheck') },
  @{ n = 'downed'; a = @('--downed') },
  @{ n = 'living'; a = @('--living') },
  @{ n = 'bench40'; a = @('--bench40') },
  @{ n = 'migration'; a = @('--migration') },
  @{ n = 'codex'; a = @('--codex') },
  @{ n = 'lobby'; a = @('--lobby') },
  @{ n = 'meta'; a = @('--meta') },
  @{ n = 'profile'; a = @('--profile') },
  @{ n = 'gallery'; a = @('--gallery') },
  @{ n = 'weapons'; a = @('--weapons') },
  @{ n = 'sim'; a = @('--sim') },
  @{ n = 'simlong7'; a = @('--simlong', '--seed', '7') },
  @{ n = 'stress'; a = @('--stress') },
  @{ n = 'bench30'; a = @('--bench30') },
  @{ n = 'entityids'; a = @('--entityids') },
  @{ n = 'combat'; a = @('--combat') },
  # AI playtest: a real run driven through real input (walking, drafting, Gates,
  # Last Stand) plus the HUD-wave / kill-quota consistency check.
  @{ n = 'waveplaytest'; a = @('--playtest', '--playtest-frames', '4000', '--playtest-seed', '7') },
  # Same bot in stress mode: every run is ended by a real death and RETRY is
  # pressed on the results screen, so three lives in a row must each start
  # clean (starting wave, full quota, full HP, a Last Stand still available).
  @{ n = 'retryplaytest'; a = @('--playtest', '--playtest-frames', '3000', '--playtest-seed', '5', '--playtest-die-at-wave', '3') }
)
$wanted = @()
foreach ($w in $Only.Split()) {
  if ($w -ne '') { $wanted = $wanted + $w.Trim() }
}
foreach ($t in $tests) {
  $testName = [string]$t.n
  if ($wanted.Count -gt 0 -and -not ($wanted -contains $testName)) { continue }
  $testArgs = @($t.a) + @('--test-save')
  $logPath = Join-Path $PSScriptRoot "v19_$testName.log"
  $errPath = Join-Path $PSScriptRoot "v19_$testName.err.txt"
  # Output goes through files: a long playtest can outrun a captured pipe.
  $proc = Start-Process -FilePath $exe -ArgumentList (@('--headless', '--path', $root, '--') + $testArgs) `
    -RedirectStandardOutput $logPath -RedirectStandardError $errPath -NoNewWindow -PassThru
  if (-not $proc.WaitForExit(900000)) {
    $proc.Kill()
    Add-Content -Path $resultsPath -Value "$testName TIMEOUT"
    continue
  }
  # Windows PowerShell 5.1 does not always stamp ExitCode on a Start-Process
  # handle after WaitForExit, so the verdict is also read from the output: a
  # failing harness prints <NAME>_FAIL / FAIL after its result line.
  $text = ''
  if (Test-Path $logPath) { $text = [string](Get-Content $logPath -Raw) }
  if (Test-Path $errPath) { $text = $text + [string](Get-Content $errPath -Raw) }
  $status = 'pass'
  $isFail = $text -match '(?m)^\w+_FAIL|PLAYTEST_FAIL|^\w+ RESULT.*fail=\[[^\]]'
  $isScriptError = $text -match 'SCRIPT ERROR'
  if ($isFail) {
    $status = 'FAIL'
  } elseif ($isScriptError) {
    $status = 'SCRIPT_ERROR'
  }
  $marks = @($text -split "`r?`n" | Where-Object { $_ -match '_OK|_FAIL|_RESULT|_ERROR' })
  $tail = '(no marker)'
  if ($marks.Count -gt 0) { $tail = $marks[-1].Trim() }
  $line = "$testName $status :: $tail"
  Add-Content -Path $resultsPath -Value $line
  Write-Host $line
}
if ($Trace) { Set-PSDebug -Off }
