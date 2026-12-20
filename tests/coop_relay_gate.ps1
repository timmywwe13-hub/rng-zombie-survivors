# Relay gate: starts the local co-op relay (relay/server.js) and runs the
# two-process co-op gate through it (RNG_RELAY_URL), proving the relay path
# works end to end. Two phases:
#   1. normal relay (WebSocket transport)
#   2. relay with BLOCK_WS=1 (WebSocket upgrades refused, like a filter that
#      blocks WebSockets) - the game must fall back to the HTTPS long-poll
#      transport and still complete the gate.
# Prints COOP_RELAY_OK / COOP_RELAY_SKIP / COOP_RELAY_FAIL.
#   powershell -File tests\coop_relay_gate.ps1
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
$relayDir = Join-Path $root 'relay'
if (-not (Test-Path (Join-Path $relayDir 'node_modules\ws'))) {
	Push-Location $relayDir
	$out = npm install --omit=dev 2>&1 | Out-String
	Pop-Location
	if (-not (Test-Path (Join-Path $relayDir 'node_modules\ws'))) {
		Write-Output 'COOP_RELAY_SKIP (no npm / no ws package)'
		exit 0
	}
}

function Run-RelayPhase([string]$label, [bool]$blockWs) {
	$port = 8700 + (Get-Random -Maximum 190)
	$relayOut = Join-Path $env:TEMP ("rng_coop_relay_{0}.log" -f $label)
	Remove-Item $relayOut, ($relayOut + '.err') -ErrorAction SilentlyContinue
	$env:PORT = "$port"
	if ($blockWs) { $env:BLOCK_WS = '1' } else { Remove-Item Env:BLOCK_WS -ErrorAction SilentlyContinue }
	$relay = Start-Process -FilePath 'node' -ArgumentList 'server.js' -WorkingDirectory $relayDir -PassThru -RedirectStandardOutput $relayOut -RedirectStandardError ($relayOut + '.err') -NoNewWindow
	Start-Sleep -Milliseconds 900
	$up = $true
	try { $h = Invoke-WebRequest -Uri "http://127.0.0.1:$port/health" -UseBasicParsing -TimeoutSec 5; $up = ($h.StatusCode -eq 200) } catch { $up = $false }
	if (-not $up) {
		if (-not $relay.HasExited) { $relay.Kill() }
		Remove-Item Env:BLOCK_WS -ErrorAction SilentlyContinue
		return @{ ok = $false; out = 'relay did not start' }
	}
	$env:RNG_RELAY_URL = "ws://127.0.0.1:$port"
	$gateOut = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'coop_gate.ps1') 2>&1 | Out-String
	Remove-Item Env:RNG_RELAY_URL
	Remove-Item Env:BLOCK_WS -ErrorAction SilentlyContinue
	# The local room shortcut must have carried the gameplay frames directly
	# between the two players (no Supabase round trip) in both phases.
	$local = 0
	try { $health = Invoke-RestMethod -Uri "http://127.0.0.1:$port/health" -TimeoutSec 5; $local = [int]$health.localDelivered } catch {}
	if (-not $relay.HasExited) { $relay.Kill() }
	if ($local -lt 20) {
		return @{ ok = $false; out = ($gateOut + "`nLOCAL_SHORTCUT_UNUSED localDelivered=$local") }
	}
	return @{ ok = ($gateOut -match 'COOP_OK'); out = $gateOut }
}

$ws = Run-RelayPhase 'ws' $false
if (-not $ws.ok) {
	Write-Output 'COOP_RELAY_FAIL (websocket phase)'
	Write-Output ($ws.out.Substring([Math]::Max(0, $ws.out.Length - 1200)))
	exit 1
}
$poll = Run-RelayPhase 'poll' $true
if (-not $poll.ok) {
	Write-Output 'COOP_RELAY_FAIL (poll fallback phase)'
	Write-Output ($poll.out.Substring([Math]::Max(0, $poll.out.Length - 1200)))
	exit 1
}
Write-Output 'COOP_RELAY_OK ws+poll'
Write-Output (($ws.out -split "`n" | Select-String -Pattern 'COOP_GATE_HOST ' | Out-String).Trim())
exit 0
