# Co-op relay (bypass for school / network filters)

Two-player co-op normally talks straight to Supabase Realtime at
`wss://wrnsgderoroqvommsskp.supabase.co`. Some networks (for example school
filters like **iboss**) block that host name, so the WebSocket never opens and
the PARTY CO-OP panel reports `CONNECTION FAILED`.

This tiny relay runs on a host name the filter allows and forwards the raw
WebSocket frames to Supabase Realtime. The game protocol is unchanged.

```
browser  ──wss──▶  relay (your host)  ──wss──▶  *.supabase.co /realtime/v1/websocket
```

- No game data is stored or inspected: it is a byte pipe, per connection.
- Only `*.supabase.co` Realtime WebSocket URLs are accepted (not an open proxy).
- Health check: `GET /health` → `{"ok":true}`.

## The URL the game connects to

```
wss://<relay-host>/ws?b=<base64url of the Supabase Realtime wss URL>
```

The upstream URL is base64url-encoded into the `b` token so URL-scanning
network filters cannot see `supabase.co` in the request; the old
`?upstream=<url-encoded URL>` form is still accepted by the relay.

The game builds this for you: enter the relay's base address (for example
`wss://rng-coop-relay.onrender.com`) in the **RELAY URL** field of the
PARTY CO-OP panel, or append it to the page address once:

```
https://littleguy22.surge.sh/?relay=wss://rng-coop-relay.onrender.com
```

Ways to set the relay (first one found wins):

| Where | Example |
| --- | --- |
| `?relay=` on the web page | `https://littleguy22.surge.sh/?relay=wss://relay.example.com` |
| `--relay` command-line flag (desktop) | `godot -- --relay=wss://relay.example.com` |
| `RNG_RELAY_URL` environment variable | `RNG_RELAY_URL=wss://relay.example.com` |
| RELAY URL field in the PARTY CO-OP panel (saved in the save file) | `wss://relay.example.com` |

`https://` and `http://` are accepted and turned into `wss://` / `ws://`.
Only **one** of the two players needs to use the relay if only one is behind
the filter; both players must be in the same room code. If both are behind
the filter, both use the same relay.

The lobby shows `CONNECTED VIA RELAY` when the relay path is active.

### When WebSockets are blocked entirely (HTTPS long-poll fallback)

Some filters refuse every WebSocket upgrade, even to allowed hosts (the game's
`wstest.html` shows every row ERROR in ~0.5 s). The game then automatically
switches to the same relay over plain HTTPS:

```
POST https://<relay-host>/poll/send?c=<client>&b=<token>            body: ["<frame>", ...]
     -> {"ok":true,"sent":N,"closed":false,"msgs":[...]}
POST https://<relay-host>/poll/send?c=<client>&b=<token>&wait=2500   body: []
     -> held until a frame arrives (or 2.5 s), returns {"msgs":[...]}
GET  https://<relay-host>/poll/recv?c=<client>&b=<token>&wait=<ms>   -> {"msgs":[...]} (legacy)
```

The frames are identical to the WebSocket ones (the relay opens the Supabase
WebSocket on the server side and queues messages per poll client). Every
`/poll/send` response piggybacks any frames waiting for this client, so during
active play both directions ride the same HTTP round trip; with an empty outbox
the game holds one `wait=` request as a classic long-poll. The game runs up to
six of these requests in parallel (it keeps the queue of frames small even
when each request takes ~300 ms through a school proxy).

**Local room shortcut (lowest ping):** the relay keeps the rooms it is carrying
in memory and broadcasts frames itself instead of round-tripping them through
Supabase. When the host and guest are both connected to the **same relay
instance** (for example both paste `wss://rng-coop-relay-production.up.railway.app`
in the RELAY URL field), every frame goes browser -> relay -> browser with no
Supabase hop, which cuts the link ping noticeably on the HTTPS poll transport.
If the two players are on different relays (or one is on Supabase directly) the
frames still cross through Supabase as before, so co-op keeps working; only the
shortcut is skipped. `/health` reports `localDelivered`, a running count of
frames delivered by the shortcut.

No setting is needed -
a failed relay WebSocket triggers the fallback; the status stays
`CONNECTING VIA RELAY...` then `CONNECTED VIA RELAY`. `tests/coop_relay_gate.ps1`
and the `coop_relay` suite entry run the gate through both transports
(`BLOCK_WS=1` makes the local relay refuse WebSocket upgrades so the fallback
is exercised).

## Run it locally (testing)

```powershell
cd relay
npm install --omit=dev
npm start                 # listens on http://127.0.0.1:8787
```

Then in the game use `ws://127.0.0.1:8787` as the RELAY URL (only works on
the same machine; for two machines use a public deployment below).

## Deploy it so both players can reach it

Any host that runs a small Node process over HTTPS/WSS works.

### Render (free, no server to manage)

The game's GitHub repo is <https://github.com/timmywwe13-hub/rng-zombie-survivors>
(contains this `relay/` folder and a root `render.yaml`).

1. Sign in at <https://dashboard.render.com> (GitHub login works) and connect
   the `rng-zombie-survivors` repo when asked.
2. **New → Blueprint** → pick the repo. Render reads the root `render.yaml`
   and creates the service `rng-coop-relay` (root dir `relay`,
   `npm install --omit=dev`, `node server.js`, health check `/health`).
3. Copy the service URL, e.g. `https://rng-coop-relay.onrender.com`.
   Put `wss://rng-coop-relay.onrender.com` in the RELAY URL field (or `?relay=`).
   (Free instances sleep when idle; the first connection can take ~30 s to wake.)

### Railway (free plan, no credit card - gives a `*.up.railway.app` host)

Use this when `onrender.com` is blocked by the network filter too.

1. Sign in at <https://railway.com> with GitHub, choose the **Free** plan.
2. **New Project → Deploy from GitHub repo → `timmywwe13-hub/rng-zombie-survivors`** → Deploy Now.
   Railway finds the `Dockerfile` at the repo root (builds `relay/server.js` on
   `node:20-alpine`) and starts it with `node server.js`. No settings needed.
3. **Settings → Networking → Generate Domain** → you get e.g. `rng-coop-relay-production.up.railway.app`.
4. Use `wss://<that host>` as the RELAY URL in the game (or `?relay=wss://<that host>`).

(Alternative: set **Settings → Source → Root Directory** to `relay`; that
directory has its own `Dockerfile` and `railway.toml`.)

### Deno Deploy (`*.deno.dev` host, no npm)

`relay/deno.ts` is the same relay as a single Deno file (uses only the
built-in `Deno.serve` + `WebSocket`). At <https://dash.deno.com> create a
Playground, paste `relay/deno.ts`, click **Deploy** - its URL
`https://<name>.deno.dev` becomes the RELAY URL (`wss://<name>.deno.dev`).
Note: the Deno port is kept in sync by hand with `server.js` and was not
exercised by the local test suite (no Deno runtime on the dev machine).

### Any Docker host (a VPS, a Raspberry Pi behind a tunnel)

```powershell
docker build -t rng-coop-relay relay
docker run -p 8787:8787 -e PORT=8787 rng-coop-relay
```

Put it behind HTTPS (the platform's TLS or a tunnel). For a tunnel from a home
PC, e.g. `cloudflared tunnel --url http://127.0.0.1:8787` gives a
`https://...trycloudflare.com` address — use `wss://...trycloudflare.com`.

### Verify a deployment

```powershell
curl.exe https://<relay-host>/health          # {"ok":true,...}
node tests\_relay_probe.js wss://<relay-host>  # prints RELAY_OK when forwarding works
```

(The probe needs the `ws` package from `relay/node_modules`; it opens two
clients through the relay, joins a room and checks a broadcast each way.)

## If you cannot run a relay

The filter works at the DNS level. A browser that uses **Secure DNS (DoH)** —
Chrome/Edge: *Settings → Privacy and security → Security → Use secure DNS →
Cloudflare (1.1.1.1)* — resolves names over HTTPS instead of the school's DNS
and can reach `wrnsgderoroqvommsskp.supabase.co` directly. Managed school
devices may lock that setting; the relay is the alternative.
