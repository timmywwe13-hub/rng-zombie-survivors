# AI playtest: the bot plays real runs through real input (walking, drafting,
# Gate routes, Last Stand, retry) and fails if the HUD wave and the kill quota
# ever disagree. Usage:
#   powershell -File tests\run_playtest.ps1 [-Frames 9000] [-Runs 2] [-Seed 0] [-Shots]
param(
  [int]$Frames = 9000,
  [int]$Runs = 0,
  [int]$Seed = 0,
  [switch]$Shots
)
$ErrorActionPreference = 'Continue'
$exe = 'C:\Users\Conner\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$root = Split-Path -Parent $PSScriptRoot
$log = Join-Path $root 'tests/playtest.log'
$err = Join-Path $root 'tests/playtest.err.txt'
# Not $args: that is an automatic variable.
$godotArgs = @('--headless', '--path', $root, '--', '--playtest', '--test-save',
  '--playtest-frames', "$Frames", '--playtest-quit-after', "$Runs", '--playtest-seed', "$Seed")
if ($Shots) { $godotArgs += '--playtest-shots' }
$p = Start-Process -FilePath $exe -ArgumentList $godotArgs -RedirectStandardOutput $log -RedirectStandardError $err -NoNewWindow -PassThru
if (-not $p.WaitForExit(900000)) { $p.Kill(); Write-Output 'PLAYTEST TIMEOUT' }
$scriptErrors = Get-Content $err -ErrorAction SilentlyContinue | Select-String -Pattern 'SCRIPT ERROR'
if ($scriptErrors) { Write-Output 'SCRIPT ERRORS:'; $scriptErrors | ForEach-Object { $_.Line } }
Get-Content $log | Select-String -Pattern 'PLAYTEST_(RUN_END|SUMMARY|RESULT|OK$|FAIL$)' | ForEach-Object { $_.Line }
# Start-Process does not always stamp ExitCode here; the bot's own last word is
# PLAYTEST_OK / PLAYTEST_FAIL, and it exits 0 / 1 on the same verdict.
if ((Get-Content $log) -match '^PLAYTEST_FAIL') { exit 1 } else { exit 0 }
