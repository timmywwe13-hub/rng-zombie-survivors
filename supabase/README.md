# Online backend (Supabase)

RNG Zombie Survivors uses a small Supabase project for the optional global
ladder and cloud save backup.

| | |
| --- | --- |
| Project URL | `https://wrnsgderoroqvommsskp.supabase.co` |
| Client key | `sb_publishable_I8IzmI1anP_A8c1jqjeFVQ_Q9rO5VYA` (publishable / anon — safe to ship) |
| Schema | [`schema.sql`](schema.sql) — idempotent, paste into SQL Editor and Run |

The publishable key cannot create schema, so `schema.sql` must be applied once in
**Supabase Dashboard → SQL Editor → New query → Run**. Re-running it is safe.

## What gets created

Tables (all private: RLS enabled, no anon policies, table privileges revoked):

- `rng_players` — one row per device key; `name` is the public display name.
- `rng_scores` — one best row per player/board/day (`daily` or `descent`).
- `rng_cloud_saves` — one `rz-save` export document per player.

RPC functions (the only surface the client can call):

| RPC | Purpose |
| --- | --- |
| `rng_player(device_key, name)` | Register/rename a device and stamp presence. |
| `rng_submit_score(device_key, name, board, day, cleared, act, wave, threat, kills, souls, duration_s, build)` | Validate, rate and store a run. Keeps only the best score per board/day. Daily accepts today's UTC date only. |
| `rng_leaderboard(board, day, limit)` | Top entries (default 25, max 100). Daily with an empty day resolves to today's UTC Daily. |
| `rng_my_rank(device_key, board, day)` | This device's best row and rank on a board. |
| `rng_cloud_put(device_key, name, save, checksum)` | Upload an `rz-save` JSON document (max 256 KB, shape checked). |
| `rng_cloud_get(device_key)` | Download this device's cloud save. |
| `rng_stats()` | Lobby readout: players, active in 10 min, runs, today's Daily entries/clears. |

## Rating

`cleared*1000000 + act*100000 + wave*1000 + threat*50000 + kills*5 + souls`

Furthest progress dominates; a clear is worth a full extra Act, Threat is worth
half an Act, kills and Souls break ties. Daily runs use the same formula (Threat
is fixed at 2). For a second Daily attempt that did not bank Souls, the client
submits the attempt's `unbanked_souls` so the ladder still reflects the run.

## Security model

- No accounts or emails. The first time the game goes online it mints a random
  48-character device key and stores it in the save (`online.device_key`). That
  key is the bearer credential for that device's submissions and cloud save; it
  is never returned by any leaderboard RPC.
- The publishable key can only execute the RPCs above. Direct `select` on any
  table returns `42501 permission denied`.
- Server-side checks: device key shape, display-name sanitising (ASCII/Unicode,
  control characters/`<`/`>` stripped, max 20 chars), score input ranges, Daily
  date must equal the server's UTC today, cloud documents must be `rz-save`
  objects under 256 KB, and a weaker retry never replaces a best score.
- Casual-game trust model: the client reports the run's numbers and the server
  clamps and rates them. There is no server-authoritative simulation.

## Live verification

From the project root:

```powershell
powershell -File tests\run_suite.ps1 -Only "online"
```

or directly:

```powershell
& 'C:\Users\Conner\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe' `
  --headless --path . -- --test-save --online
```

The gate prints `ONLINE_OK` / `ONLINE_FAIL` and covers: identity persistence,
name sanitising, bad-key rejection, descent + daily scoring, best-only
replacement, past-Daily rejection (client and server), leaderboard and rank
reads, cloud backup/restore round-trip, and the lobby panel rendering live rows,
switching tabs, renaming, backing up, confirm-restoring and closing.

The gate uses a fixed test device (`rng_online_gate_test_key_0123456789`, name
`TestPilot`). Remove its rows (and the initial API probe) after testing:

```sql
delete from public.rng_players where device_key in (
  'rng_online_gate_test_key_0123456789',
  'probe_device_key_0123456789abcdef'
);
-- Browser-test rows (default "Survivor-XXXX" names, later renamed "BrowserTester"):
delete from public.rng_players where name = 'BrowserTester' or name like 'Survivor-%';
```

Cascade deletes remove that player's scores and cloud save.

## Party Co-op uses Realtime, not SQL

Two-player co-op (v2.2) uses Supabase **Realtime broadcast** channels on the
same project and publishable key — no extra tables, RPCs or policies:

- WebSocket: `wss://wrnsgderoroqvommsskp.supabase.co/realtime/v1/websocket?apikey=<publishable>&vsn=1.0.0`
- One channel per room: `realtime:room:rngcoop_<CODE>` (5-char code, broadcast `self:false`, `private:false`).
- Events: `join_req` / `join_ok` / `join_fail` / `leave` / `lobby` / `ready` / `start_cmd` /
  `start_ack` / `snap` / `input` / `draft` / `draft_pick` / `over` / `ping` / `pong`.
  Room traffic is ephemeral and nothing is stored. The host is authoritative; the
  guest only sends its movement input.

Live co-op gates (two processes, network required):

```powershell
powershell -File tests\coop_gate.ps1     # prints COOP_OK / COOP_FAIL
powershell -File tests\coop_lobby.ps1    # lobby handshake only
powershell -File tests\run_suite.ps1 -Only "coop"
```

Browser-test runs and the gates only touch the Realtime channel, so they leave
no database rows behind. The ladder/cloud-save test rows created by the
`--online` gate and the browser tests are the ones removed by the SQL above.

## Web build note

On the Web export the client uses the browser's `fetch()` through
`JavaScriptBridge` rather than Godot's `HTTPRequest`: Supabase gzips its JSON
responses and Godot's web HTTP client failed to decode them, surfacing as
network errors even though CORS was fine. Native builds keep `HTTPRequest`.

## Manual API check

```powershell
$base = 'https://wrnsgderoroqvommsskp.supabase.co'
$key  = 'sb_publishable_I8IzmI1anP_A8c1jqjeFVQ_Q9rO5VYA'
curl.exe -sS -X POST "$base/rest/v1/rpc/rng_stats" `
  -H "apikey: $key" -H "Authorization: Bearer $key" `
  -H "Content-Type: application/json" -d '{}'
```
