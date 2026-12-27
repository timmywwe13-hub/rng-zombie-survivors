# v2.5 Endless Cursed Contract co-op gate: starts the local relay
# (relay/server.js) and runs two headless Godot processes through it. The host
# opens a wave-50 Gate with a Cursed Contract on offer; the guest must show the
# read-only preview and then mirror the host's accepted choice locally.
#   powershell -File tests\coop_endless_gate.ps1
# Prints COOP_ENDLESS_OK / COOP_ENDLESS_SKIP / COOP_ENDLESS_FAIL.
$ErrorActionPreference = 'Continue'
$exe = 'C:\Users\Conner\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$root = Split-Path -Parent $PSScriptRoot
$relayDir = Join-Path $root 'relay'
if (-not (Test-Path (Join-Path $relayDir 'node_modules\ws'))) {
	Push-Location $relayDir
	$out = npm install --omit=dev 2>&1 | Out-String
	Pop-Location
	if (-not (Test-Path (Join-Path $relayDir 'node_modules\ws'))) {
		Write-Output 'COOP_ENDLESS_SKIP (no npm / no ws package)'
		exit 0
	}
}

$port = 8900 + (Get-Random -Maximum 190)
$relayOut = Join-Path $env:TEMP 'rng_coop_endless_relay.log'
Remove-Item $relayOut, ($relayOut + '.err') -ErrorAction SilentlyContinue
$env:PORT = "$port"
Remove-Item Env:BLOCK_WS -ErrorAction SilentlyContinue
$relay = Start-Process -FilePath 'node' -ArgumentList 'server.js' -WorkingDirectory $relayDir -PassThru -RedirectStandardOutput $relayOut -RedirectStandardError ($relayOut + '.err') -NoNewWindow
Start-Sleep -Milliseconds 900
$up = $true
try { $h = Invoke-WebRequest -Uri "http://127.0.0.1:$port/health" -UseBasicParsing -TimeoutSec 5; $up = ($h.StatusCode -eq 200) } catch { $up = $false }
if (-not $up) {
	if (-not $relay.HasExited) { $relay.Kill() }
	Write-Output 'COOP_ENDLESS_FAIL (relay did not start)'
	exit 1
}
$env:RNG_RELAY_URL = "ws://127.0.0.1:$port"

$hostOut = Join-Path $env:TEMP 'rng_coop_endless_host.log'
$guestOut = Join-Path $env:TEMP 'rng_coop_endless_guest.log'
$ok = $false
for ($attempt = 1; $attempt -le 3; $attempt++) {
	$code = -join ((1..5) | ForEach-Object { 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'[(Get-Random -Maximum 32)] })
	Write-Output ("[endless] ROOM={0} attempt={1}" -f $code, $attempt)
	Remove-Item $hostOut, $guestOut, ($hostOut + '.err'), ($guestOut + '.err') -ErrorAction SilentlyContinue
	$h = Start-Process -FilePath $exe -ArgumentList @('--headless', '--path', $root, '--', '--test-save', '--coop-host', '--coop-code', $code, '--coop-endless') -PassThru -RedirectStandardOutput $hostOut -RedirectStandardError ($hostOut + '.err') -NoNewWindow
	Start-Sleep -Milliseconds 1500
	$g = Start-Process -FilePath $exe -ArgumentList @('--headless', '--path', $root, '--', '--test-save', '--coop-join', '--coop-code', $code, '--coop-endless') -PassThru -RedirectStandardOutput $guestOut -RedirectStandardError ($guestOut + '.err') -NoNewWindow
	$h.WaitForExit(60000) | Out-Null
	if (-not $h.HasExited) { $h.Kill(); Write-Output 'HOST_TIMEOUT' }
	$g.WaitForExit(60000) | Out-Null
	if (-not $g.HasExited) { $g.Kill(); Write-Output 'GUEST_TIMEOUT' }
	$hLog = (Get-Content $hostOut -ErrorAction SilentlyContinue) -join "`n"
	$gLog = (Get-Content $guestOut -ErrorAction SilentlyContinue) -join "`n"
	$hErr = (Get-Content ($hostOut + '.err') -ErrorAction SilentlyContinue | Select-String -Pattern 'SCRIPT ERROR|Parse Error') -join "`n"
	$gErr = (Get-Content ($guestOut + '.err') -ErrorAction SilentlyContinue | Select-String -Pattern 'SCRIPT ERROR|Parse Error') -join "`n"
	Write-Output '=== HOST ==='
	Write-Output ($hLog -split "`n" | Select-String -Pattern 'COOP_ENDLESS' | Out-String).Trim()
	if ($hErr) { Write-Output "HOST_ERRORS: $hErr" }
	Write-Output '=== GUEST ==='
	Write-Output ($gLog -split "`n" | Select-String -Pattern 'COOP_ENDLESS' | Out-String).Trim()
	if ($gErr) { Write-Output "GUEST_ERRORS: $gErr" }
	if ($hLog -match 'COOP_GATE_HOST no_lobby' -or $gLog -match 'COOP_GATE_GUEST no_lobby') {
		continue
	}
	if (-not $hErr -and -not $gErr -and ($hLog -match 'COOP_ENDLESS_HOST_OK') -and ($gLog -match 'COOP_ENDLESS_GUEST_OK') -and ($gLog -match 'preview=true')) {
		$ok = $true
	}
	break
}
Remove-Item Env:RNG_RELAY_URL -ErrorAction SilentlyContinue
if (-not $relay.HasExited) { $relay.Kill() }
if ($ok) {
	Write-Output 'COOP_ENDLESS_OK'
	exit 0
}
Write-Output 'COOP_ENDLESS_FAIL'
exit 1
