# Full co-op gates: two headless Godot processes meet in a Supabase Realtime
# room and play a run.
#   Phase 1 (--coop-gate): host + guest start, load the arena, host plays with
#     the guest mirroring it; snapshots flow, entities render on the guest,
#     shared level and the guest's level-up drafts round-trip.
#   Phase 2 (--coop-gate --coop-quit): host walks out (quit to menu) mid-run
#     and the guest must be told the run is over (death screen, banked run).
#   powershell -File tests\coop_gate.ps1
# Prints COOP_OK / COOP_FAIL and exits with the verdict (suite-compatible).
# A public WebSocket occasionally drops the very first join, so each phase
# retries with a fresh room code (up to 3 attempts).
$ErrorActionPreference = 'Continue'
$exe = 'C:\Users\Conner\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$root = Split-Path -Parent $PSScriptRoot

function Invoke-CoopPhase([string]$phase, [string[]]$extra, [scriptblock]$check) {
	$hostOut = Join-Path $env:TEMP ("rng_coop_{0}_host.log" -f $phase)
	$guestOut = Join-Path $env:TEMP ("rng_coop_{0}_guest.log" -f $phase)
	for ($attempt = 1; $attempt -le 3; $attempt++) {
		$code = -join ((1..5) | ForEach-Object { 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'[(Get-Random -Maximum 32)] })
		Write-Output ("[{0}] ROOM={1} attempt={2}" -f $phase, $code, $attempt)
		Remove-Item $hostOut, $guestOut, ($hostOut + '.err'), ($guestOut + '.err') -ErrorAction SilentlyContinue
		$h = Start-Process -FilePath $exe -ArgumentList (@('--headless', '--path', $root, '--', '--test-save', '--coop-host', '--coop-code', $code, '--coop-gate') + $extra) -PassThru -RedirectStandardOutput $hostOut -RedirectStandardError ($hostOut + '.err') -NoNewWindow
		Start-Sleep -Milliseconds 1500
		$g = Start-Process -FilePath $exe -ArgumentList (@('--headless', '--path', $root, '--', '--test-save', '--coop-join', '--coop-code', $code, '--coop-gate') + $extra) -PassThru -RedirectStandardOutput $guestOut -RedirectStandardError ($guestOut + '.err') -NoNewWindow
		$h.WaitForExit(60000) | Out-Null
		if (-not $h.HasExited) { $h.Kill(); Write-Output 'HOST_TIMEOUT' }
		$g.WaitForExit(60000) | Out-Null
		if (-not $g.HasExited) { $g.Kill(); Write-Output 'GUEST_TIMEOUT' }
		$hLog = (Get-Content $hostOut -ErrorAction SilentlyContinue) -join "`n"
		$gLog = (Get-Content $guestOut -ErrorAction SilentlyContinue) -join "`n"
		$hErr = (Get-Content ($hostOut + '.err') -ErrorAction SilentlyContinue | Select-String -Pattern 'SCRIPT ERROR|Parse Error') -join "`n"
		$gErr = (Get-Content ($guestOut + '.err') -ErrorAction SilentlyContinue | Select-String -Pattern 'SCRIPT ERROR|Parse Error') -join "`n"
		Write-Output '=== HOST ==='
		Write-Output ($hLog -split "`n" | Select-String -Pattern 'COOP_GATE|COOP_QUIT' | Out-String).Trim()
		if ($hErr) { Write-Output "HOST_ERRORS: $hErr" }
		Write-Output '=== GUEST ==='
		Write-Output ($gLog -split "`n" | Select-String -Pattern 'COOP_GATE|COOP_QUIT' | Out-String).Trim()
		if ($gErr) { Write-Output "GUEST_ERRORS: $gErr" }
		if ($hLog -match 'COOP_GATE_HOST no_lobby' -or $gLog -match 'COOP_GATE_GUEST no_lobby') {
			# Transient join failure: fresh code and try again.
			continue
		}
		if (-not $hErr -and -not $gErr -and (& $check $hLog $gLog)) { return $true }
		return $false
	}
	return $false
}

$phase1 = {
	param($hLog, $gLog)
	($hLog -match 'COOP_GATE_HOST_OK') -and ($gLog -match 'COOP_GATE_GUEST_OK') `
		-and ($hLog -match 'players=2') -and ($gLog -match 'mirror_max=[1-9]') `
		-and ($gLog -match 'drafts=[1-9]') -and ($gLog -match 'upgrades=[1-9]') `
		-and ($hLog -match 'host_picks=[1-9]') -and ($hLog -match 'guest_upgrades=[1-9]') `
		-and ($hLog -match 'speed=3\.0') -and ($gLog -match 'speed=3\.0')
}
$phase2 = {
	param($hLog, $gLog)
	($hLog -match 'COOP_QUIT_HOST_OK') -and ($gLog -match 'COOP_QUIT_GUEST_OK')
}

$ok1 = Invoke-CoopPhase 'run' @() $phase1
$ok2 = $false
if ($ok1) { $ok2 = Invoke-CoopPhase 'quit' @('--coop-quit') $phase2 }
if ($ok1 -and $ok2) {
	$hLog = (Get-Content (Join-Path $env:TEMP 'rng_coop_run_host.log') -ErrorAction SilentlyContinue) -join "`n"
	Write-Output 'COOP_OK'
	Write-Output (($hLog -split "`n" | Select-String -Pattern 'COOP_GATE_HOST ' | Out-String).Trim())
	exit 0
}
Write-Output 'COOP_FAIL'
exit 1
