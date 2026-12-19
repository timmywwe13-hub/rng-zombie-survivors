# Co-op lobby gate: two real headless Godot processes meet in a Supabase
# Realtime room. Host creates the room, guest joins by code with the same
# code passed via --coop-code, both must reach "connected + member 2".
#   powershell -File tests\coop_lobby.ps1
$ErrorActionPreference = 'Continue'
$exe = 'C:\Users\Conner\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$root = Split-Path -Parent $PSScriptRoot
$code = -join ((1..5) | ForEach-Object { 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'[(Get-Random -Maximum 32)] })
Write-Output "ROOM=$code"
# Host: starts in a room, waits for the guest, prints LOBBY_HOST_OK.
$hostOut = Join-Path $env:TEMP 'rng_coop_host.log'
$guestOut = Join-Path $env:TEMP 'rng_coop_guest.log'
$h = Start-Process -FilePath $exe -ArgumentList '--headless', '--path', $root, '--', '--test-save', '--coop-host', '--coop-code', $code, '--coop-name', 'HostPilot', '--coop-lobby-gate', '--coop-trace' -PassThru -RedirectStandardOutput $hostOut -RedirectStandardError ($hostOut + '.err') -NoNewWindow
Start-Sleep -Milliseconds 1500
$g = Start-Process -FilePath $exe -ArgumentList '--headless', '--path', $root, '--', '--test-save', '--coop-join', '--coop-code', $code, '--coop-name', 'GuestPilot', '--coop-lobby-gate', '--coop-trace' -PassThru -RedirectStandardOutput $guestOut -RedirectStandardError ($guestOut + '.err') -NoNewWindow
if (-not $h.WaitForExit(30000)) { $h.Kill(); Write-Output 'HOST_TIMEOUT' }
if (-not $g.WaitForExit(30000)) { $g.Kill(); Write-Output 'GUEST_TIMEOUT' }
$hLog = (Get-Content $hostOut -ErrorAction SilentlyContinue) -join "`n"
$gLog = (Get-Content $guestOut -ErrorAction SilentlyContinue) -join "`n"
if ($hLog -match 'COOP_LOBBY_HOST_OK') { Write-Output 'HOST_OK' } else { Write-Output 'HOST_FAIL'; Write-Output $hLog; Write-Output (Get-Content ($hostOut + '.err') -ErrorAction SilentlyContinue) }
if ($gLog -match 'COOP_LOBBY_GUEST_OK') { Write-Output 'GUEST_OK' } else { Write-Output 'GUEST_FAIL'; Write-Output $gLog; Write-Output (Get-Content ($guestOut + '.err') -ErrorAction SilentlyContinue) }
if (($hLog -match 'COOP_LOBBY_HOST_OK') -and ($gLog -match 'COOP_LOBBY_GUEST_OK')) { Write-Output 'VERDICT PASS'; exit 0 }
Write-Output 'VERDICT FAIL'
exit 1
