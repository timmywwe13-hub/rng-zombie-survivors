# Lag gate: runs the two-process co-op gate through a slow / stalling proxy
# (tests\_lag_proxy.js) in front of the local relay with WebSockets refused,
# i.e. the school-network profile: HTTPS long-poll only, ~150-300 ms per
# request each way, and periodic windows where every request hangs for a few
# seconds.
#
#   Phase 1 "delay": 150 ms each way, no stalls. The full gate must pass
#            (room join, run, drafts, shared speed, relay local shortcut).
#   Phase 2 "stall": adds 1200 ms each way for 3 s in every 7 s. The link may
#            go silent and reconnect, but the guest's run must survive it:
#            no death screen, still in_run when the run loop ends, and the
#            link must come back (COOP_TRACE run link lost/restored).
# Prints COOP_LAG_OK / COOP_LAG_FAIL.
#   powershell -File tests\coop_lag_gate.ps1
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
$relayDir = Join-Path $root 'relay'
if (-not (Test-Path (Join-Path $relayDir 'node_modules\ws'))) {
	Push-Location $relayDir
	$out = npm install --omit=dev 2>&1 | Out-String
	Pop-Location
	if (-not (Test-Path (Join-Path $relayDir 'node_modules\ws'))) {
		Write-Output 'COOP_LAG_SKIP (no npm / no ws package)'
		exit 0
	}
}

function Run-LagPhase([string]$label, [int]$delayMs, [int]$stallEvery, [int]$stallFor, [int]$stallExtra) {
	$relayPort = 8800 + (Get-Random -Maximum 90)
	$proxyPort = $relayPort + 100
	$relayOut = Join-Path $env:TEMP ("rng_lag_relay_{0}.log" -f $label)
	$proxyOut = Join-Path $env:TEMP ("rng_lag_proxy_{0}.log" -f $label)
	Remove-Item $relayOut, ($relayOut + '.err'), $proxyOut, ($proxyOut + '.err') -ErrorAction SilentlyContinue
	$env:PORT = "$relayPort"
	$env:BLOCK_WS = '1'
	$relay = Start-Process -FilePath 'node' -ArgumentList 'server.js' -WorkingDirectory $relayDir -PassThru -RedirectStandardOutput $relayOut -RedirectStandardError ($relayOut + '.err') -NoNewWindow
	Start-Sleep -Milliseconds 800
	$env:PORT = "$proxyPort"
	$env:TARGET = "http://127.0.0.1:$relayPort"
	$env:DELAY_MS = "$delayMs"
	$env:STALL_EVERY_MS = "$stallEvery"
	$env:STALL_FOR_MS = "$stallFor"
	$env:STALL_EXTRA_MS = "$stallExtra"
	$proxy = Start-Process -FilePath 'node' -ArgumentList (Join-Path $PSScriptRoot '_lag_proxy.js') -WorkingDirectory $root -PassThru -RedirectStandardOutput $proxyOut -RedirectStandardError ($proxyOut + '.err') -NoNewWindow
	Start-Sleep -Milliseconds 800
	$env:RNG_RELAY_URL = "ws://127.0.0.1:$proxyPort"
	$env:RNG_COOP_TRACE = '1'
	$gateOut = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'coop_gate.ps1') 2>&1 | Out-String
	Remove-Item Env:RNG_RELAY_URL
	Remove-Item Env:RNG_COOP_TRACE
	foreach ($v in 'PORT', 'BLOCK_WS', 'TARGET', 'DELAY_MS', 'STALL_EVERY_MS', 'STALL_FOR_MS', 'STALL_EXTRA_MS') {
		Remove-Item ("Env:" + $v) -ErrorAction SilentlyContinue
	}
	$local = 0
	try { $health = Invoke-RestMethod -Uri "http://127.0.0.1:$relayPort/health" -TimeoutSec 5; $local = [int]$health.localDelivered } catch {}
	if (-not $relay.HasExited) { $relay.Kill() }
	if (-not $proxy.HasExited) { $proxy.Kill() }
	$guestLog = (Get-Content (Join-Path $env:TEMP 'rng_coop_run_guest.log') -ErrorAction SilentlyContinue) -join "`n"
	$hostLog = (Get-Content (Join-Path $env:TEMP 'rng_coop_run_host.log') -ErrorAction SilentlyContinue) -join "`n"
	return @{ ok = $true; gate = $gateOut; local = $local; guest = $guestLog; host = $hostLog; proxy = (Get-Content $proxyOut -ErrorAction SilentlyContinue) -join "`n" }
}

$delay = Run-LagPhase 'delay' 150 0 0 0
$delayOk = ($delay.gate -match 'COOP_OK') -and ($delay.local -ge 20)
if (-not $delayOk) {
	Write-Output 'COOP_LAG_FAIL (delay phase)'
	Write-Output ('localDelivered=' + $delay.local)
	Write-Output ($delay.gate.Substring([Math]::Max(0, $delay.gate.Length - 1600)))
	exit 1
}

$stall = Run-LagPhase 'stall' 150 7000 3000 1200
$guestLine = (($stall.guest -split "`n") | Select-String -Pattern 'COOP_GATE_GUEST snaps=' | Select-Object -Last 1 | Out-String).Trim()
$guestAlive = ($guestLine -match 'in_run=true') -and ($guestLine -match 'death=false')
$lostSeen = ($stall.guest + $stall.host) -match 'COOP_TRACE run link lost'
$restoredSeen = ($stall.guest + $stall.host) -match 'COOP_TRACE run link restored'
Write-Output ("stall guest: " + $guestLine)
Write-Output ("stall link lost=" + $lostSeen + " restored=" + $restoredSeen + " localDelivered=" + $stall.local)
if (-not $guestAlive -or -not $restoredSeen) {
	Write-Output 'COOP_LAG_FAIL (stall phase)'
	Write-Output ($stall.gate.Substring([Math]::Max(0, $stall.gate.Length - 1600)))
	exit 1
}
Write-Output 'COOP_LAG_OK delay+stall'
exit 0
