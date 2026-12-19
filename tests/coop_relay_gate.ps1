# Relay gate: starts the local co-op relay (relay/server.js) and runs the
# two-process co-op gate through it (RNG_RELAY_URL), proving the relay path
# works end to end. Prints COOP_RELAY_OK / COOP_RELAY_SKIP / COOP_RELAY_FAIL.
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
$port = 8700 + (Get-Random -Maximum 90)
$relayOut = Join-Path $env:TEMP 'rng_coop_relay.log'
Remove-Item $relayOut, ($relayOut + '.err') -ErrorAction SilentlyContinue
$env:PORT = "$port"
$relay = Start-Process -FilePath 'node' -ArgumentList 'server.js' -WorkingDirectory $relayDir -PassThru -RedirectStandardOutput $relayOut -RedirectStandardError ($relayOut + '.err') -NoNewWindow
Start-Sleep -Milliseconds 900
$up = $true
try { $h = Invoke-WebRequest -Uri "http://127.0.0.1:$port/health" -UseBasicParsing -TimeoutSec 5; $up = ($h.StatusCode -eq 200) } catch { $up = $false }
if (-not $up) {
	if (-not $relay.HasExited) { $relay.Kill() }
	Write-Output 'COOP_RELAY_FAIL (relay did not start)'
	exit 1
}
$env:RNG_RELAY_URL = "ws://127.0.0.1:$port"
$gateOut = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'coop_gate.ps1') 2>&1 | Out-String
Remove-Item Env:RNG_RELAY_URL
if (-not $relay.HasExited) { $relay.Kill() }
if ($gateOut -match 'COOP_OK') {
	Write-Output 'COOP_RELAY_OK'
	Write-Output (($gateOut -split "`n" | Select-String -Pattern 'COOP_GATE_HOST ' | Out-String).Trim())
	exit 0
}
Write-Output 'COOP_RELAY_FAIL'
Write-Output ($gateOut.Substring([Math]::Max(0, $gateOut.Length - 1200)))
exit 1
