# Headless regression suite. Every harness runs on the TEST save and with no
# window, so a developer box can finish a full check in a few minutes.
#   powershell -File tests\run_suite.ps1                   # the quick set
#   powershell -File tests\run_suite.ps1 -Long yes         # + simlong / long playtests
#   powershell -File tests\run_suite.ps1 -Only "meta lobby"  # one or more by name
#
# Differences from run_v19.ps1 (which is kept as the browser/manual sweep):
#   * the start-wave regression (meta -> META_START_WAVE) runs here;
#   * BEFORE the first test it copies the test save aside and AFTER the last it
#     puts it back, so two runs of this suite see the same save and a
#     destructive harness (--meta runs a real rebirth) cannot poison the next
#     invocation. v19 relied on a hand-restored save; this does not.
param(
  # NOTE: no [switch] parameters. Some shells run this via
  # `powershell -Command "... -File tests\run_suite.ps1 ..."`, which turns a
  # named switch into a literal string ("-Only"), so strings are what survive
  # there - and `-Only meta` still binds `meta` correctly.
  #
  # Long-only flags are `-Long yes` / `-All yes`. Bare `-Long` is deliberately
  # NOT supported: it is parsed as the end of an n-ary parameter and the next
  # argument is swallowed, which silently changes what runs.
  [string]$Only = '',
  [string]$All = 'no',
  [string]$Long = 'no'
)
$ErrorActionPreference = 'Continue'
$exe = 'C:\Users\Conner\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$root = Split-Path -Parent $PSScriptRoot
# $PWD.Path rather than $root: some shells hand this folder to Godot with a
# doubled separator (C:\dir\\), which Godot treats as a network path.
$base = @('--headless', '--path', $PWD.Path, '--', '--test-save')
$saveDir = Join-Path $env:APPDATA 'Godot\app_userdata\RNG Zombie Survivors'
$saveFile = Join-Path $saveDir 'rng_zombie_survivors_test_save.json'
$saveBackup = Join-Path $saveDir 'rng_zombie_survivors_test_save.json.suitebak'

# Harness -> extra args. Each one prints <NAME>_OK / <NAME>_FAIL and exits on
# the same verdict.
#
# Order matters: the harnesses share ONE test save, exactly like run_v19.ps1.
# Two of them tear shared state down:
#   * --meta picks a pact, runs a rebirth (which wipes Souls, skill ranks and
#     this life's stats) and deletes its scratch keystones;
#   * --saveaudit zeroes Souls and lifetime play time.
# Checks that read those fields run before them; checks that only need a
# populated save (playtest) run after them, on the restored save. A wrong order
# here once produced a failure that was in the RUNNER, not the game.
$tests = [ordered]@{
  # Lobby, records and read-only surfaces.
  'lobby'        = @('--lobby')
  'codex'        = @('--codex')
  'achievements' = @('--achievements')
  'profile'      = @('--profile')
  'seedcheck'    = @('--seedcheck')
  'entityids'    = @('--entityids')
  # In-run systems.
  'smoke'        = @('--smoke')
  'tree'         = @('--tree')
  'smokedeath'   = @('--smokedeath')
  'boss'         = @('--boss')
  'combat'       = @('--combat')
  'weapons'      = @('--weapons')
  'arsenal'      = @('--arsenal')
  'sim'          = @('--sim')
  'gates'        = @('--gates')
  'gates_touch'  = @('--gates', '--touch')
  'endless'      = @('--endless')
  'descent'      = @('--descent')
  'threat'       = @('--threat')
  'contract'     = @('--contract')
  'boons'        = @('--boons')
  'downed'       = @('--downed')
  'daily'        = @('--daily')
  'online'       = @('--online')
  # v2.4 seasons: window matrix + leak checks, and Blood Moon content end to end.
  'season'       = @('--season')
  'eventmoon'    = @('--eventmoon')
  # Event hub: the ENTER button starts a run in the season's own biome.
  'eventmenu'    = @('--eventmenu')
  # Destructive: keep last.
  'migration'    = @('--migration')
  'dayclock'     = @('--dayclock')
  'audit'        = @('--saveaudit')
  'meta'         = @('--meta')
  # Every run starts on wave 1 here, and the bot fails if the first banner, the
  # quota or the kill tracker ever disagree with it.
  'playtest'     = @('--playtest', '--playtest-frames', '3000', '--playtest-seed', '7')
  'retryplaytest'= @('--playtest', '--playtest-frames', '3000', '--playtest-seed', '5', '--playtest-die-at-wave', '2')
  # Same bot, but its first run starts on wave 4 the way a Fast Forward save
  # does: banner "WAVE 4", a 25-kill goal, and the number moving from there.
  'startwave'    = @('--playtest', '--playtest-frames', '9000', '--playtest-seed', '3', '--playtest-start-wave', '4')
  # Pathological save: a run whose wave lands but whose quota did not. The HUD
  # must still draw "WAVE 4" over a 25-kill goal, never wave 1's goal.
  'hud_repair'   = @('--playtest', '--playtest-frames', '600', '--playtest-seed', '9', '--playtest-start-wave', '4', '--playtest-miss-quota')
  # Two-process online co-op over Supabase Realtime (special-cased: needs
  # network and two processes; runs tests\coop_gate.ps1).
  'coop'         = @('--coop-suite')
  # Same gate through the local relay (relay/server.js), the school-filter path.
  'coop_relay'   = @('--coop-suite')
  # v2.5: Endless Cursed Contract sync through the local relay.
  'coop_endless' = @('--coop-suite')
  # Two-process gate through a slow / stalling proxy (school-network lag profile).
  'coop_lag'     = @('--coop-suite')
}
if ($All -ne 'no' -or $Long -ne 'no') {
  $tests['simlong'] = @('--simlong', '--seed', '7')
  $tests['playtest_long'] = @('--playtest', '--playtest-frames', '12000', '--playtest-seed', '3')
  $tests['playtest_death'] = @('--playtest', '--playtest-frames', '9000', '--playtest-die-at-wave', '2', '--playtest-seed', '11')
}
$wanted = @()
foreach ($w in $Only.Split()) { if ($w -ne '') { $wanted += $w.Trim() } }
$selected = @()
foreach ($name in $tests.Keys) {
  if ($wanted.Count -eq 0 -or $wanted -contains $name) { $selected += $name }
}
if ($selected.Count -eq 0) { Write-Output "No test matched -Only '$Only'"; exit 2 }

# Only tests that ENSURE the test save is relevant and can tear the save down;
# the bot checks above never change it. Copying/restoring on a bot-only run
# would copy the REAL save file when --test-save was not honoured.
$touchesSave = @($selected | Where-Object { $_ -notmatch '_?playtest$|^(startwave|hud_repair)$' }).Count -gt 0
if ($touchesSave -and (Test-Path $saveFile)) { Copy-Item $saveFile -Destination $saveBackup -Force }
$rows = @()
try {
  foreach ($name in $selected) {
    $out = Join-Path $root ("tests/suite_{0}.log" -f $name)
    $err = Join-Path $root ("tests/suite_{0}.err.txt" -f $name)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $exitCode = 0
    if ($name -eq 'coop' -or $name -eq 'coop_relay' -or $name -eq 'coop_lag' -or $name -eq 'coop_endless') {
      # Two-process online gate: run the ps1, capture its output as the log.
      $script = if ($name -eq 'coop_relay') { 'coop_relay_gate.ps1' } elseif ($name -eq 'coop_lag') { 'coop_lag_gate.ps1' } elseif ($name -eq 'coop_endless') { 'coop_endless_gate.ps1' } else { 'coop_gate.ps1' }
      $p = Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot $script)) -RedirectStandardOutput $out -RedirectStandardError $err -NoNewWindow -PassThru
      if (-not $p.WaitForExit(240000)) { $p.Kill(); $rows += [pscustomobject]@{ Test = $name; Verdict = 'TIMEOUT'; Exit = -1; Secs = 240; Last = 'killed after 4 min' }; continue }
      $exitCode = $p.ExitCode
    } else {
      $p = Start-Process -FilePath $exe -ArgumentList ($base + $tests[$name]) -RedirectStandardOutput $out -RedirectStandardError $err -NoNewWindow -PassThru
      if (-not $p.WaitForExit(600000)) { $p.Kill(); $rows += [pscustomobject]@{ Test = $name; Verdict = 'TIMEOUT'; Exit = -1; Secs = 600; Last = 'killed after 10 min' }; continue }
      $exitCode = $p.ExitCode
    }
    $sw.Stop()
    $log = [string](Get-Content $out -Raw -ErrorAction SilentlyContinue)
    $errText = [string](Get-Content $err -Raw -ErrorAction SilentlyContinue)
    $all = $log + $errText
    # Verdict from the harness's own last word, then from its error stream.
    # ($all is a plain string, so -match fills $matches instead of comparing.)
    $verdict = 'OK'
    if ($all -match 'SCRIPT ERROR|Parse Error') { $verdict = 'SCRIPT_ERROR' }
    # v2.4.3: a draw_colored_polygon() that Godot cannot triangulate logs this
    # and silently skips the shape (the v2.4 moon icon did). Fail the test.
    if ($all -match 'triangulation failed') { $verdict = 'POLYGON_ERROR' }
    if ($all -match '(?m)^\w+_FAIL|^SUITE_FAILED|RESULT.*fail=\[(?!\])|PLAYTEST_FAIL') { $verdict = 'FAIL' }
    elseif ($all -match 'Condition ".*" is true') { $verdict = 'ENGINE_ERROR' }
    $mark = @($all.Split([string[]]@("`r`n", "`n"), [System.StringSplitOptions]::None) | Where-Object { $_ -match '_OK|_FAIL|_RESULT|COMBAT_RESULT|WPN_' })
    $last = if ($mark.Count -gt 0) { $mark[-1].Trim() } else { '(no marker)' }
    $rows += [pscustomobject]@{ Test = $name; Verdict = $verdict; Exit = $p.ExitCode; Secs = [math]::Round($sw.Elapsed.TotalSeconds, 1); Last = $last }
    Write-Output ("{0,-14} {1,-13} exit={2,-4} {3,6}s  {4}" -f $name, $verdict, $p.ExitCode, [math]::Round($sw.Elapsed.TotalSeconds, 1), $last)
  }
} finally {
  if (Test-Path $saveBackup) {
    if ($touchesSave) {
      Copy-Item $saveBackup -Destination $saveFile -Force
    }
    Remove-Item $saveBackup -Force
  }
}
$bad = @($rows | Where-Object { $_.Verdict -ne 'OK' })
Write-Output ("SUITE: {0}/{1} OK" -f ($rows.Count - $bad.Count), $rows.Count)
if ($bad.Count -gt 0) {
  Write-Output ("SUITE_FAILED: " + (($bad | ForEach-Object { "{0} ({1})" -f $_.Test, $_.Verdict }) -join ', '))
  exit 1
}
exit 0
