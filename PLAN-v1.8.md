# v1.8 - Party Co-op

> **ARCHIVED. The party layer was removed in v1.8.0.**
>
> Everything in this document up to §8b describes work that shipped and was then
> taken back out. Party co-op needed a WebSocket relay, and managed/school
> networks (iBoss among them) routinely block that class of connection, so the
> feature could not be relied on for the people most likely to play it. The
> decision was to cut it rather than ship something that fails behind a filter.
>
> **Removed:** `scripts/net/` (party link, service, signaling, snapshot codec,
> interest culling, config, spike), `scripts/ui/party_overlay.gd`,
> `scripts/ui/party_widget.gd`, `scripts/game/net_runner.gd`,
> `scripts/game/net_verdict.gd`, `scripts/game/remote_avatar.gd`,
> `server/signaling/`, `scenes/net_spike.tscn`, the `PartyService` autoload, every
> `_net_*` path in `game.gd`, the party draft and resume-slot machinery in
> `game_state.gd`, the `--party` / `--coop` / `--coopin` / `--net*` harnesses and
> the `tests/net_*.ps1` gates.
>
> **Kept from this work:** the downed / bleed-out / revive rules, which stand on
> their own with Second Wind and are what make a death less abrupt in v1.8.0.
>
> **Still true if co-op is ever revisited:** the protocol in §3 and the slice
> breakdown in §8 were sound; what failed was reachability on filtered networks,
> not the design.

**Status:** archived. Shipped as slices S0-S6, then retired in v1.8.0.
**Builds on:** v1.7.0 - Lobby & Access
**Roadmap:** [ROADMAP.md](ROADMAP.md) revision 7 (adds v1.8 ahead of v2.0 - Living Game)
**Theme:** four survivors, one horde, one code, no accounts and no server bill.
**Player promise:** press PLAY WITH FRIENDS, send a five-letter code, and your friends are in the same arena in under thirty seconds - on any browser, on a laptop or a phone.

---

---

## 0. The decision in one page

Three decisions carry this whole feature. Everything below follows from them.

| # | Decision | Consequence |
| --- | --- | --- |
| 1 | **Co-op for 2-4 in one shared arena, host-authoritative.** One browser simulates the run; the others send input and render. | The 1,400 lines of simulation stay exactly where they are. No rewrite of waves, bosses, drops or damage. |
| 2 | **WebRTC data channels, with a stateless signaling worker that only relays connection blobs.** | Zero server cost, no gameplay traffic through a server, and the web build keeps its current surge hosting. |
| 3 | **Saves stay local; each player brings their own meta.** | No accounts, no cloud saves, no backend database. Souls still land in the player's own save file. |

### Alternatives considered

| Option | Verdict | Why |
| --- | --- | --- |
| Deterministic lockstep (ship inputs only) | Rejected | The sim is not deterministic and cannot be made so cheaply: global `randf()` everywhere, variable-delta `_process`, float32 `Vector2`, the adaptive quality ladder changing `crowd_stride` mid-run, and `Engine.time_scale` fast-forward. Lockstep would mean rewriting every timer, drop table and boss script in fixed point. |
| Dedicated Godot headless server | Deferred, not rejected | The correct end state for competitive or >4 player co-op, but it costs a VPS, TLS, deploys and monitoring, and the protocol in this plan is unchanged if it ever moves. |
| Photon / Nakama / Colyseus / Steam | Rejected | Accounts, hosting dependency or cost, and none of them fit a static web build with local saves. |
| ENet | Rejected | Browsers cannot open raw UDP sockets. Godot web exports support only HTTP, WebSocket client and WebRTC. |
| WebSocket relay to a stateful server | Kept as a second transport | Needs a real server to ship, but it is the fastest thing to test headless. It ships as the desktop/test transport behind the same interface. |

---

## 1. Goals and success criteria

### Goals

1. **Same game, more survivors.** The wave counter, the horde, the boss and the draft are shared. Nothing is instanced per player except the player.
2. **Every player drafts their own build.** Shared party levels, personal cards. Two players at the same level can be running completely different weapons.
3. **A code, not an account.** No signup, no friends list, no matchmaking. Host, copy the code, paste it in a chat.
4. **Only one machine simulates.** The host is the truth for damage, spawns, drops and waves. Clients cannot drift, and cannot cheat on behalf of the party.
5. **Single-player does not change.** Same numbers, same feel, same save. The `--smoke`, `--combat`, `--boss`, `--stress`, `--bench30` harnesses must stay green at every slice boundary.
6. **No new content.** No cards, enemies, bosses or biomes. v1.8 is a system, and its balance work is limited to party-size scaling.

### Success criteria

- Four players complete wave 20 with the host holding 60 fps (16.7 ms frame budget) at the 200-entity cap.
- Each client receives at most **16 KB/s** at wave 20 (target **12 KB/s**), measured by the debug panel counter.
- After two seconds of steady state, every client's zombie positions agree with host truth within **1.5 world units**.
- The local avatar responds to input on the next frame, with no visible rubber-banding below 120 ms RTT.
- A run can be started from a URL: `...?room=ABCDE` opens the lobby with the code already filled.
- Losing the host does not lose progress: every client banks Souls for the wave reached.
- Single-player `--smoke` output is unchanged apart from the version string.

### Out of scope

- Accounts, matchmaking, friend lists, cloud saves, leaderboards (leaderboards are v2.0).
- PvP, teams, spectators beyond downed teammates, voice chat.
- Host migration. If the host leaves, the run ends for everyone with rewards kept.
- Anti-cheat. The host is authoritative for the run; every player's own save is trusted, and this is documented as a friends-only mode.
- More than 4 players. The protocol reserves ids; the party size constant is what limits it.

---

## 2. Architecture

```
                host browser (the authority)
                +-----------------------------+
                | simulation        60 Hz     |
                | snapshots        10-12 Hz   |
                | events           on change  |
                +----+---------+---------+----+
                     |         |         |
                  WebRTC    WebRTC    WebRTC        (data channels, direct P2P)
                     |         |         |
                +----+--+  +---+---+  +--+----+
                | P2    |  | P3    |  | P4    |
                | predict| | interp|  | interp|
                +-------+  +-------+  +-------+

  signaling worker (Cloudflare) - sees only SDP/ICE blobs, never gameplay
  +--------------------------------------------------------------+
  | POST /room -> code      WS /signal?code=ABCDE                |
  | relays offers/answers between host and joiners, then idles   |
  +--------------------------------------------------------------+
```

### Role table

| Concern | Host | Client |
| --- | --- | --- |
| Zombie AI, collisions, contact damage | authoritative | none - interpolated view |
| Bullets, pierce, ricochet, evolutions | authoritative | visual replay from fire events |
| Spawning, waves, bosses, hazards, chests | authoritative | display only |
| Drops and pickups | authoritative | display only |
| Own position | authoritative, broadcast | predicted locally, reconciled |
| Other players' positions | authoritative | interpolated |
| Draft rolls | authoritative | renders the three cards it is told |
| Camera, FX, audio, quality ladder | local | local |
| Save, meta, Souls | own save | own save |

### One scene, two roles

`game.tscn` loads on every peer. `Net.is_host` decides behaviour; there is no second arena scene and no fork of the run loop. Entities gain one flag:

- **Host:** everything runs exactly as today, plus a snapshot encoder at the end of `Game._process`.
- **Client:** `Zombie`, `Bullet`, `XpGem`, `SoulDrop` and `HazardField` have `_physics_process` disabled and are driven by `apply_snapshot()`. `Game._process` keeps only the parts that are presentation: quality ladder, FX timers, banners, camera.

This is the single most important structural rule in the plan: **a client never runs gameplay code that writes state.** Anything that writes must be either host-only or local-player-only.

---

## 3. Netcode design

### 3.1 Tick model

- Simulation stays at 60 Hz physics on the host. Nothing about the run loop changes.
- Snapshots are produced at **12 Hz** (every 5 physics ticks) from the end of the physics frame, after all damage and movement has settled.
- Events are queued during the tick and flushed with the snapshot packet, so a client never applies an event before the state that explains it.
- Clients send input at **30 Hz** (every other tick), each packet carrying the last 6 inputs for redundancy against packet loss.

### 3.2 Snapshot shape

One packet, a `u8` type byte, then this payload. `StreamPeerBuffer` with quantized integers; no string keys, no Variants.

```
u8   type = 0x01 (snapshot)
u16  tick
u8   seq_ack          last client input sequence the host applied
u8   flags            bit0 world_frozen, bit1 boss alive
u8   wave
u16  wave_kills
u16  elapsed_ds       deciseconds since run start
u16  souls_party      party Soul pot, 0.1 units
u8   player_count
  u8  id, u8 level, u8 flags(downed), u16 hp, u16 max_hp,
  u16 xp, u16 xp_to_next, i16 x, i16 y, u8 aim
u16  entity_count
  u16 id, u8 type, u8 flags, i16 x, i16 y, u16 hp, u8 phase
```

Quantization: world spans 4600 units, so `i16` gives **0.07 unit** resolution - finer than the 7-unit bullet hit radius. `aim` is `u8` (1.4 degrees), which is enough for a gun sprite. `phase` is `u8` animation/wobble offset so bodies do not march in lockstep.

**Budget at the worst case:** 120 visible entities x 9 B + 4 players x 16 B + header 16 B = **1,160 B per snapshot**. At 12 Hz that is **13.9 KB/s** per client; three clients is **42 KB/s (335 kbit/s) upstream** from the host. That is a fifth of a typical upload budget on a home connection, and it is the single number to measure throughout the build.

### 3.3 Events

Reliable, small, and only sent when something happens that cannot be derived from a state diff.

| Event | Payload | Why it cannot be inferred |
| --- | --- | --- |
| `SPAWN` | id, type, flags, pos, hp, modifier | new entity, needs its type and elite modifier |
| `DEATH` | id, x, y, soul, killer_id | the body disappears; the client needs the pop and the soul value |
| `FIRE` | player_id, x, y, angle, speed, pierce, seed | bullets are not replicated per tick |
| `HIT` | entity_id, damage, crit | damage numbers are per-hit, hp is sampled |
| `PICKUP` | kind, value, player_id | gems vanish; the client should not guess |
| `WAVE` | wave, quota | banner + wave change |
| `BOSS` | id, name_id | banner, health bar ownership |
| `DRAFT_OPEN` | cards[player_id][3], title_id | the roll is host-side |
| `DOWN` / `REVIVE` | player_id | state transition with audio and camera effects |
| `RUN_OVER` | results dictionary (compressed) | per-player reward screen |

**Two of these were cut in S3 and should not be re-added without a reason.** The event list that shipped is `SPAWN`, `DEATH`, `FIRE`, `WAVE` only. `DOWN`/`REVIVE` and `RUN_OVER` are *state*, not events: both facts repeat in every packet until they change (`PLAYER_DOWN` flag, run-over flag), and a player who joins or drops one packet sees them with no replay logic. Repeatable facts belong in the header; one-shot facts that would otherwise leave no trace belong in the event tail. `DRAFT_OPEN` is the one genuinely modal thing left, so S4 plans it as a client message with an ack, not a snapshot event.

Damage numbers, particles, screen shake, hit flashes and the snowfall layer are **never** sent. The client derives hit flash from an hp drop in the snapshot and plays its own cosmetics, which is why a 200-zombie arena does not need an FX stream.

### 3.4 Interest management

Each client only ever knows about the zombies it can see:

- every entity within **1,500 units** of that client's camera centre, plus
- every boss and golden zombie anywhere (they are the run's punctuation), plus
- anything that damaged or was damaged by that player in the last 2 seconds.

Hard cap of **120** entities per client, nearest first. In a 4-player party the union of visible regions is larger, but each client's own stream is bounded, which is what keeps the host upload flat as the party grows.

Entities outside interest are not deleted on the client; they are simply not updated, and they are removed when a `DEATH` event or the despawn radius arrives. Beyond the arena there is nothing to see, because the camera is already limited to the arena.

### 3.5 Prediction and interpolation

- **Own player:** input is applied immediately with the same acceleration/friction code as the host, then compared against the host's position for that input sequence in the snapshot. Error under **40 units** is eased out over 100 ms; over 40 units it snaps. Wall clamping runs locally too, so the arena edges never fight the prediction.
- **Other players and zombies:** rendered **110 ms behind** the newest snapshot, interpolating between the last two. Jitter buffer grows to 200 ms if arrival variance exceeds 40 ms.
- **Aim:** host-computed target per player, sent as `aim` in the snapshot, so every client draws the gun pointing where it is actually shooting.
- **Fire timing:** host-side, driven by each player's own `fire_rate`. A client never decides when it shoots, which is what makes damage authoritative without a hit-confirmation round trip.

### 3.6 Transport details

- Transport is an interface (`open_host`, `open_client`, `send`, `poll`, `peer_left`) with two implementations: **WebRTC** (web and desktop, production) and **WebSocket** (localhost and headless tests).
- `WebRTCMultiplayerPeer` in server mode on the host, client mode with the host as peer 1 on clients. Clients never open channels to each other: it is a star, not a mesh.
- Packets go through `MultiplayerPeer.put_packet()` and are dispatched from `SceneMultiplayer.peer_packet`, with the type byte above. High-level RPC is not used for gameplay traffic.
- The default reliable, ordered channel carries everything in v1.8. At 14 KB/s there is no head-of-line problem worth a second channel; unreliable snapshots are a v1.8.x optimisation if measurement ever asks for one.
- WebRTC needs STUN (the public Google servers are enough) and, for the ~10% of connections behind symmetric NAT, **TURN**. TURN is configuration, not code: an optional server list in the net settings, defaulting to a free-tier TURN provider. A failed direct connection shows a phone-tethering-likely explanation and a retry button, not a stack trace.

---

## 4. Making the single-player code co-op

The work here is small if one rule holds: **the UI keeps talking to the local player, and the facade keeps its shape.**

### 4.1 `RunPlayer` and the facade

Today `GameState` is two things at once: the meta/save layer and the current run. The run half becomes per-player. `GameState.run` keeps its name and its dictionary shape, because 75 call sites across `hud.gd`, `pause_menu.gd`, `game.gd`, `player.gd` and the capture harness read it.

```gdscript
# game_state.gd (sketch)
var players: Dictionary = {}      # peer_id -> RunPlayer (host owns all, client mirrors all)
var local_id := 1

var run: Dictionary:              # same name, same shape, 75 call sites untouched
    get:
        return players[local_id].run if players.has(local_id) else {}
var stats: Dictionary:
    get:
        return players[local_id].stats if players.has(local_id) else {}
```

`run` stays a Dictionary rather than a class because it is passed to `end_run`, `record_run_history`, `check_achievements` and the results screen as a plain dictionary, and because existing writes are `run["key"] = value` through references, which keeps working unchanged.

Party-wide fields (`wave`, `wave_kills`, `wave_quota`, `elapsed`, `souls_live`, `biome`, `event`, `bosses`...) are **copied into every player's dictionary by the mutator functions** - `set_wave`, `on_wave_cleared`, `register_boss_seen`. One writer, every reader sees it, no second source of truth. Per-player fields (hp, xp, level, upgrades, stats, rerolls, revives) only exist on their owner.

`compute_stats()` splits into `compute_stats()` (local player, unchanged signature) and `compute_stats_for(meta_effects, run_upgrades, pact)` (pure), so the host can build a remote player's stats from the small meta blob that player sent at join time.

### 4.2 Targets and pickups

Every place that means "the player" becomes one of three things:

| Today | Co-op |
| --- | --- |
| `game.player` (render centre, cull reference, local camera) | `game.local_player` - this peer's own avatar |
| `game.player` inside AI and contact damage | `game.nearest_player(pos)` with 0.4 s retarget hysteresis so bodies do not flicker between two targets |
| `_spawn_ring_position()` around `player` | around the **party centroid**, clamped to the arena, with a floor on distance so a spawn never lands on a teammate |
| `zombie.setup(..., p_player, ...)` | `zombie.setup(..., p_party, ...)`; the zombie resolves its own target |
| `xpgem` magnet toward `game.player` | toward the nearest player whose own `pickup_radius` contains it |
| `_refresh_player_target()` | runs per player, each with its own `target` and its own range stat |

Shared XP: any gem collected by anyone feeds one party XP bar, and the party levels together. That is what makes the party draft possible and prevents a four-way race for gems.

### 4.3 Freeze instead of pause

`get_tree().paused = true` is a single-player instrument: it stops everything, including the host's ability to answer a client whose draft is open. Co-op uses one replicated flag instead.

```gdscript
GameState.world_frozen    # host writes, clients mirror from the snapshot flags
```

It is checked in exactly the places that already check `GameState.is_run_active()`: `Game._process` (spawn timer, wave advance, timers), `Zombie._physics_process`, `XpGem`, `SoulDrop`, `HazardField`, and `Player` input. Rendering, FX and the draft overlay keep running, which is also nicer to look at: the draft sits on a frozen battlefield instead of a grey one.

Freeze covers the party draft and the host's pause menu. Solo runs keep the existing tree pause untouched - nothing about the single-player path changes.

### 4.4 The party draft

The draft is the moment co-op has to make a design decision, not just a technical one.

- **Shared level, personal cards, simultaneous pick.** Everyone levels together; each player is dealt three cards from their own pool and picks their own. Two players can be playing completely different builds at level 12.
- **Host rolls, host freezes.** The host opens the draft, sets `world_frozen`, and broadcasts `DRAFT_OPEN` with each player's own three card ids. Clients render the existing `level_up_menu.tscn` with those cards; the reroll and banish buttons still work, because rerolling is a local re-roll request the host answers.
- **Everyone must be done.** The draft closes when every connected player has picked or when the **20 second** timer expires (auto-pick from the auto-priority list, or card one if the list is empty). A disconnected player counts as picked so the party is never held hostage.
- **Nothing else pauses.** The escape menu only freezes for the host; clients get "HOST PAUSED" and keep rendering. Window-focus auto-pause is disabled in co-op, because alt-tabbing must not stall three other people.

### 4.5 Downed, revive, run over

Three states per player, all host-authoritative:

| State | Rules |
| --- | --- |
| **Alive** | as today. Second Wind still saves them once. |
| **Downed** | a 25-second crawl window. The body stays on the floor with a marker and a ring; any teammate who stands within 140 units for 3 seconds revives them at 40% HP. Downed players spectate a teammate's camera and can ping. A downed player who is not revived is **out until the next wave**, then returns at 50% HP. |
| **Run over** | only when every player is down at once. Rewards are paid on the wave reached, exactly as a solo death. |

Second Wind is consumed per player, not per party. The party is never punished for a teammate's revive because the revive costs time, not Souls.

### 4.6 Party scaling

New `Balance` constants, one function each, no magic numbers in `game.gd`:

| Value | Formula |
| --- | --- |
| Zombie cap | `min(ZOMBIE_CAP, wave_cap * (1 + 0.45 * (n - 1)))` with `n` capped at 4 |
| Spawn interval | `spawn_interval(wave) * (1 - 0.08 * (n - 1))`, floored at 0.18 |
| Boss HP | `* (1 + 0.6 * (n - 1))` |
| Elite modifier cap | `+1` per extra player, to 9 |
| XP to next level | `* (1 + 0.15 * (n - 1))` |

Every one of these is a single constant so the four-player tuning pass in slice S4 is editing a table, not hunting through the arena.

---

## 5. Meta, saves and rewards

### 5.1 The join blob

When a client joins, it sends one small dictionary:

```
{ name, color, token, pact, meta_effects }   # meta_effects = the ACCUM_KEYS totals of that save
```

`meta_effects` is about 40 floats - the aggregated skill tree, rebirth and pact effects. The host feeds it to `compute_stats_for()` and gets that player's real starting stats. No save file crosses the wire, and a player's progress cannot be inflated by another player's save.

### 5.2 Rewards

At run end the host broadcasts `RUN_OVER` with the party results. Each client runs the same reward path it already runs on death, against its **own** save and its own multipliers (`soul_gain_pct`, achievements, career counters, run history, day streak). Co-op pays each player the full amount with no multiplier in v1.8: the party shares the risk, and a co-op bonus would need its own balance pass. The debug/career screens keep working because they read the same local dictionary.

### 5.3 Save shape

Additive only. `_merge_with_defaults` backfills every old save.

```
mp: {
  name: "Survivor",
  color: 0,
  token: "<uuid>",        # reconnect identity, no personal data
  turn_urls: [],          # optional TURN configuration
  last_room: "",          # pre-fills the join dialog
}
```

No gameplay value, no progression and no purchase is ever stored in this section.

---

## 6. Lobby, codes and hosting

### Flow

```
PLAY page
  +-- PLAY ALONE ----------> game.tscn (today, untouched)
  +-- PLAY WITH FRIENDS ---> party panel
        +-- HOST A PARTY ---> lobby (code, 4 slots, ready, start)
        +-- JOIN A PARTY ---> code field -> lobby as guest

lobby (host presses START)
  -> every peer loads game.tscn
  -> host starts the run, sends start level/wave, freezes until every client is ready
  -> wave 1
```

### Rules

- **Code, not link.** A 5-character code from a 32-character unambiguous alphabet (no O/0, no I/1). The lobby shows `rng-zombie-survivors.surge.sh?room=ABCDE` as one copyable line, and opening that URL pre-fills the join dialog and connects automatically.
- **Party size 2-4.** The host picks the cap when creating the room; the worker enforces it.
- **Names and colours** are per save, editable in the lobby, defaulting to `Survivor 2/3/4` with four distinct arena-safe colours. The colour is also the off-screen arrow and the revive marker.
- **Ready system**: host cannot start until every guest is ready. A guest leaving returns the lobby to the host, no run lost because the run has not started.
- **The main menu's `buttons[0]` stays the primary Play card.** The capture harness depends on it; the friends card is added as a second primary, not above or in place of it.
- **Reconnection**: the host holds a dropped player's slot for 45 seconds. The client reconnects by room code plus its saved `token` and resumes at its own position and level. Miss the window and the slot becomes a bot-free empty seat; the party is not restarted.
- **Host leaves**: the run ends. Every client gets the run-over screen with the wave reached and its Souls - losing the host must never cost progress.
- **Host tab hidden**: browsers throttle background tabs to roughly 1 Hz. The host freezes the party on `visibilitychange`, banners it for the guests, and resumes on return. A frozen party is a known interruption; a 1 fps horde is a broken game.

### Party HUD

A compact strip under the existing HUD: one card per teammate with name, colour, level, HP bar, and a downed state. Plus: party wave/kill counter, connection quality dot (green/amber/red from snapshot arrival jitter), and a ping button (`Q`) that flashes a marker on the shared world at the sender's position.

---

## 7. The signaling service

One Cloudflare Worker with one Durable Object per room. It never sees gameplay - it relays SDP offers/answers, then idles until the room expires.

```
POST /room            {size}          -> {code, host_secret}
WS   /signal?code=..&role=host|guest  relays JSON blobs between room members
TTL                   2 minutes after the last message
Cost                  free tier (SQLite-backed Durable Object)
```

- The host keeps the room alive while the lobby is open; the worker drops rooms with no traffic, so abandoned codes do not accumulate.
- A 60-line Node `ws` server is included as a fallback for anyone who prefers a VPS, and it is the same protocol so the client cannot tell them apart.
- The worker is a separate deployable in `net/signaling/` with its own README and `wrangler.toml`. It is deliberately **not** part of the Godot build: the web export stays static and surge-compatible.

---

## 8. Slices

The rule from the roadmap holds: each slice ends with something playable or provably correct, and the single-player harness is green at every boundary.

| Slice | Work | Done when | Days |
| --- | --- | --- | --- |
| **S0. Transport spike** | Signaling worker, WebRTC host/client spike, WS transport, packet echo, latency and jitter readout. Nothing about this game yet. | Two browser tabs exchange 1,000 packets through the worker with a latency chart; a third joins over WS from a headless process. Kickoff decision recorded on channel reliability and WebRTC web quirks. | 3 |
| **S1. Run state split** | `RunPlayer`, `GameState` facade, `compute_stats_for`, party-field copier. No networking. | Single-player plays identically: `--smoke`, `--combat`, `--boss`, `--stress`, `--bench30` all green; `--smoke` waves/kills within noise of v1.7. | 5 |
| **S2. Party plumbing** | Lobby scene, code create/join, worker wiring, avatar spawn per peer, input send/predict, party HUD stub, ready/start. | Four peers see each other move in the arena with correct prediction; the world itself is still host-only and clients see no zombies. | 6 |
| **S3. World replication** | Snapshot codec, interest filtering, entity registry and id assignment, zombie/boss interpolation, fire events, pickups, freeze flag, wave sync. | Two browsers at wave 10: zombie positions agree within 1.5 units, bullets look right, drops land, and the bandwidth counter reads ≤ 12 KB/s. | 10 |
| **S4. Co-op rules** | Shared XP, party draft with timer, downed/revive/out, all-down end, party scaling constants, teammate targeting, boss aggro, teammate HUD. **Planned in 8.4.** | A three-player run reaches wave 12 with one player downed and revived mid-wave, and the draft does not stall. | 6 |
| **S5. Meta, rewards, reconnection** | Join blob, per-player stats, run-over results and local rewards, mid-run join, 45 s reconnect, host-left handling. **Planned in 8.5.** | Souls land in each player's own save; a mid-run joiner starts at the party level; a force-quit reconnect resumes in place. | 4 |
| **S6. Polish and hardening** | Interest and delta tuning, TURN fallback, connection-quality UI, pings, host-tab freeze, mobile join, accessibility parity in the new screens, `--mp` harness. | Four players at wave 20 on the web build: host 60 fps, clients ≤ 16 KB/s, no visual pops through a 5-minute run on mixed devices. | 7 |
| **S7. Ship** | README and ROADMAP updates, version bump, worker deploy, surge republish, four-device smoke. | Both surge domains serve a build that can host and join from two machines on different networks. | 3 |

**Total: about 44 focused days.** S0 is deliberately first: it is the only slice that can invalidate the plan, and it costs three days to find out.

> **Sequencing note.** The two S2 rows that never landed - *input send/predict* and *avatar spawn per peer* - were pulled forward and shipped as **8.6 (guest agency)** rather than waiting for S6, because without them a guest is a spectator and every later slice would have been tested against the wrong thing. Pings came with them. What is still untouched from S6 proper: interest and delta tuning, TURN, and a browser-to-browser run. (Mobile join needs no code - a guest's stick is read through the same call the touch stick feeds.)

### Progress

**S1 is in.** `RunPlayer`, the `GameState` facade, `compute_stats_for()` and `_set_party()` exist, and a new `--party` harness covers the seam: a second survivor resolves its stats from its own meta blob, pact and cards, while `GameState.run` and `GameState.stats` still write through to the local survivor and party values copy to everyone.

**S0 is in, with one caveat.** The signaling service exists twice over the same protocol: `server/signaling/local_relay.js` (Node, for local testing and the gates) and `server/signaling/worker.js` (Cloudflare Durable Object, `wrangler.toml` shipped, deploy not yet run). Protocol gates: `node server/signaling/test_room.js` prints `ROOM_OK 11 checks`, `test_relay.js` prints `RELAY_OK 9 checks`.

Two Godot processes through the local relay (`tests/net_spike.ps1`, 1,000 packets each way): `SPIKE_RESULT role=host transport=relay p2p=false sent=1000 recv=1000 rtt_avg=15.12 rtt_p95=25.91 rtt_max=26.80 jitter=0.15 loss=0.000`, guest `SPIKE_GUEST echoed=1000`, `VERDICT PASS`. A repeat run on the cleaned-up tree measured `rtt_avg=19.05 rtt_p95=20.23`. That is loopback, so read it as "the path works and the bookkeeping is right", not as a latency budget; real-world numbers need the deployed worker.

**The caveat is WebRTC.** `party_link.gd` keeps the WebSocket relay always up and treats a WebRTC data channel as a best-effort upgrade, so no slice depends on P2P working. Browser-to-browser WebRTC was not verified here: this automation runs headless Godot and one visible browser tab, and a backgrounded tab freezes the engine loop (observed directly - a socket handshake stalled until the tab was focused). The web build's relay path *was* verified end to end: clicking PARTY CO-OP in the exported build opened room `J3H3N`, the relay listed `{"code":"J3H3N","peers":1}`, and a headless guest joined it (the host screen then read `PEER 2 LEFT` when the guest exited). WebRTC stays in the design but is not on the critical path until S6 tunes transports.

**S2's plumbing is in.** Lobby entry from the menu, room create/join by code, the worker protocol, and the peer bookkeeping that spawns a survivor per peer. `PLAY > PARTY CO-OP` opens a party panel (create, or type a 5-character code); the room code is shown in 30 px type and the peer count updates as people join and leave. `PartyService` (autoload) owns the link so the party survives closing the menu. Gates: `--coop` (hosts, drives the card and overlay, leaves cleanly) and `--coopin --code=` (guest); `tests/net_coop.ps1` runs both as separate processes and prints `VERDICT PASS`.

**S3 is in, and it is the slice that made the game co-op.** The codec, the 12 Hz stream, interest culling, the client's mirrored world, and one-shot events all ship; so do the two things that only show up when a real host dies or pauses. See 8.3 for the evidence, including the two failures a live experiment caught that no amount of reading would have: a paused host silently starved its guests, and network state declared below its readers was invisible to Godot without a warning.

**S4 is in (8.4).** It was a rules slice, not a networking one, and all nine rows ship: downed/revive/bleed-out/wipe, shared XP with a per-player draft, party scaling, the teammate HUD and boss aggro. A downed survivor is now state on the wire rather than an event, so the whole slice cost **zero** snapshot bytes. Evidence in 8.4.6, the four places the plan was wrong in 8.4.7, and what is still open in 8.4.8.

**S5 is in (8.5).** Rewards are per-player and cannot be double-banked: kills are attributed to the survivor who landed them, `compute_results_for()` does the arithmetic for one survivor, and each machine writes only its own save. Join blobs, mid-run joins at the party's level, and a 45 s reconnect window that returns a dropped guest to the body they left all ship. The co-op game is now *fair*; the remaining gap is that a guest still cannot act on its own input (8.5.8).

**S6 is in (8.6).** Guests can act, see and be seen. The bug behind it was small and total: every guest-to-host packet went to peer 0 while the relay's host is peer 1, so the relay dropped the lot without telling anyone - which means S5's join blob had never crossed a socket either. Guest input, draft picks, join blobs and latency pings now ride one control channel; the host draws and aims a body per guest; guests fire using their own stats; kills are credited to whoever fired the bullet; lifetime totals are banked once, per machine. Three things are left, all recorded in 8.6.6: TURN, guest abilities, and a browser-to-browser run.

**Still open in S2:** avatar spawn per peer *inside a run* and input send/predict are not done - the party exists in the lobby and the peer list is correct, but pressing ENTER still starts a host-only run with no remote survivors moving. `--lobby` now reports `cards=27` (the new PARTY card).

The rest of the harness set is unchanged. `--smoke`, `--boss`, `--lobby`, `--meta` and `--weapons` match v1.7 exactly; `--combat` and `--sim` differ only as far as their own spread, which is measurable on unchanged code (three consecutive `--combat` runs produced 52, 61 and 69 zombies). `--stress` holds 141-145 fps at 200 zombies and `--bench30` holds ~130 fps at wave 30.

---

## 8.1 S3 in detail: world replication

S3 is ten days in the table and it is the first slice where the plan can be *wrong for a reason S0 did not catch*. S0 proved the pipe moves bytes; S3 proves the arena can be described in 14 KB/s. It is worth a written order of work.

### 8.1.1 What already exists (do not rebuild it)

| Piece | Where | State |
| --- | --- | --- |
| Peer link, rooms, P2P upgrade | `scripts/net/party_link.gd` | done, `send(from, bytes)` works both directions |
| Party membership | `scripts/net/party_service.gd`, `GameState.add_player()` | done, peer id == survivor id |
| Per-survivor state | `GameState.players`, `run_player.gd` | done (S1) |
| Zombies, bullets, pickups | `game.gd` arrays, `zombie.gd`, `player.gd` | host-only simulation, **needs stable ids** |

### 8.1.1a Pre-flight checks against today's code

Run the evening before the slice; all four results below are from reading the code, and each one confirms a step rather than assuming it.

| Check | Result | What it removes from the plan |
| --- | --- | --- |
| Payload ceiling | `room_core.js:12` `MAX_DATA_BYTES = 16384`; a snapshot is 1,160 B | No fragmentation, no chunking. A snapshot is one packet. |
| Interest query | `spatial_grid.gd` rebuilds wholesale every 0.11 s (`grid.rebuild(zombies)`, `game.gd:292`) and exposes `query_circle_into()` | Querying a 1,500-unit disc per peer is **one call**. No incremental grid work, no new structure. |
| Entity identity | All 17 spawn paths funnel through `_create_zombie()` / `bullets.append` / `gems.append` | Stable ids are a ~40-line change with one choke point. See 8.2. |
| Animation phase | `zombie.gd` already carries `tick_phase` | The snapshot's `phase` byte needs no new zombie fields. |

One correction the ceiling forced: `room_core.js:99` compares against `MAX_DATA_BYTES * 2` **base64 characters**, so the real payload ceiling is ~18 KB rather than the 16,384 B the constant name suggests. Either way a 1,160 B snapshot is nowhere near it. The `--netcodec` size assert in step 2 should fail at **1,200 B** — the budget is what the plan is protecting, not the wire — and the relay check is worth one sentence in the worker's comment so nobody reads `MAX_DATA_BYTES` as a byte count later.

### 8.1.2 The one design change S0 forces

The plan's §3.6 says to hang packets off `WebRTCMultiplayerPeer.put_packet()`. **Use `PartyLink.send()` instead.** Reasons, in order of weight:

1. It works today over the relay that is already deployed *and* already tested; a second transport path would be the only move in the whole plan that doubles the surface area.
2. The relay is server-authoritative about room membership, so the host already learns `peer_left` reliably.
3. WebRTC can be added underneath `PartyLink` later as a latency optimisation (`transport=relay` vs `transport=p2p` is already reported by the spike) with zero changes above it.
4. **Send to each peer individually** (`link.send(peer, bytes)`), even though the host has the same snapshot for everyone. A broadcast would put interest management on hold: the whole point of §3.4 is that each client's stream is bounded separately, so the encoder runs once per peer and the interest query runs once per peer.

Snapshots are 12 Hz, so a 1,160 B packet is not a head-of-line concern; a single ordered channel is right for now. That is the same decision the plan reached, made one layer down.

### 8.1.3 What 'the world' is, and what has to change

**Stable ids.** Every zombie, bullet, gem and soul gets a `u16` from a host-side counter on spawn. `game.gd` currently reuses freed node slots; ids must never be reused inside a run. First commit of the slice, no networking yet — it is provable alone (`--stress` still at the same fps, `--smoke` still green).

**Deterministic zombies.** `zombie.gd` already has `tick_phase`; the `phase` byte in the snapshot is exactly that counter, so a client animates bodies out of lockstep without new code.

**Snapshot writer.** One function, `NetSnapshot.encode(game, for_peer, tick) -> PackedByteArray`, written against a plain dictionary of arrays so it can be unit-tested headlessly with no scene at all. This is the piece to write first and test hardest: `--netcodec` harness, encode/decode round-trip over 10,000 synthetic snapshots, and a hard `assert` that a snapshot never exceeds 1,200 B.

**Interest query.** `grid.query_circle_into(centre, 1500.0, out)` per peer (see 8.1.1a), then union in bosses and goldens and cap at 120 nearest. One caveat found in the pre-flight: the grid is rebuilt every 0.11 s and its cells are 140 units, so an entity that spawned since the last rebuild is missing from it. Spawns must be sent as `SPAWN` events (step 6) rather than relying on the snapshot to carry them — which is what the plan already says, now for a measured reason.

**Client integration.** `game.gd:255 _process()` gains one branch and nothing else: in `ROLE_CLIENT` it skips spawning and AI and instead applies the newest snapshot. Everything that reads `GameState.run` (HUD, wave banner) already reads the party copy, which S1 made copy per snapshot.

### 8.1.4 Order of work (each line is verifiable alone)

| # | Change | Gate |
| --- | --- | --- |
| 1 | Stable ids on zombies/bullets/gems | `--smoke`, `--stress` unchanged |
| 2 | `net_snapshot.gd` codec + interest query, no scene | `--netcodec` 10k round-trips, size assert |
| 3 | Host: build + send 12 Hz, client: receive + store | `--coop` two processes, snapshot counter matches tick/5 |
| 4 | Client applies zombies: position, hp, phase, no AI | side-by-side screenshot diff vs host |
| 5 | Player positions + `aim` for every survivor | two-process `--coop` moves survivor 2 on host |
| 6 | Events: `SPAWN`, `DEATH`, `FIRE`, `WAVE` | client sees kills it did not simulate |
| 7 | Bandwidth: `--netbw` harness at wave 10 and 20 | ≤ 12 KB/s per client at wave 10 |
| 8 | Freeze flag, drop-to-menu handling, host-left | kill the host mid-wave; client returns to menu cleanly |
|
### 8.1.5 Risks and what would make me stop

- **The 12 KB/s number.** The plan's worst case is 120 entities; wave 20 with three players may want 180. If the codec cannot hold 12 KB/s at wave 10, the fix is delta encoding (send changed entities only) or a lower interest radius — both are codec changes, both are contained in step 2. If neither works, S3's done-when is the thing to renegotiate, not the plan's transport.
- **Number of nodes.** A client receives 120 zombies it did not spawn; `game.gd` spawns through pooling helpers that assume host ownership. This is where the slice is most likely to overrun — expect step 4 to take longer than steps 1–3 combined.
- **Prediction.** The plan defers client input prediction to §3.5 and simulation of the local survivor stays host-authoritative in S3. That is deliberate: an un-predicted local player feels laggy but never wrong, and S3's job is to make the *world* right first. Prediction lands with the input stream in S4, where the draft timer already forces a round-trip budget.

**Stop condition:** if after step 7 the bandwidth is above 20 KB/s at wave 10 with three players, pause S3 and re-scope the entity stream (delta encoding) before starting S4.

---

## 8.2 S3 day-one brief: stable ids

Written the evening before the slice starts, against the code as it stands today. Everything below is verified by reading the files, not assumed.

### 8.2.1 What the code actually does

`game.gd` holds four plain arrays as the entity registry:

```gdscript
var zombies: Array = []   # line 40
var bullets: Array = []   # line 42
var gems: Array = []      # line 44
var souls: Array = []     # line 46
```

All four are **pooled**: a freed node goes back into `zombie_pool` / `bullet_pool` and is popped again for the next spawn (`_create_zombie` line 459-462, bullets line 965-973, pool returns at 610, 620, 1189). So a `Node` pointer is not an identity: the same object becomes a different zombie.

The good news, and the reason step 1 is genuinely small:

- **Every zombie spawns through one function.** `_create_zombie()` (defined at line 459) is called from 7 places in `game.gd` and 10 in the capture harness, and nothing calls `ZombieScene.instantiate()` directly. One id assignment inside that function covers the whole game.
- **Pooled nodes are re-`setup()` on every spawn** (`zombie.gd:107`), which is the natural place to reset an id: `setup()` already resets `tick_phase`, `blocked_this_hit`, `no_souls`, `facing` and friends.
- **Bullets have the same single choke point** (`b.setup_friendly(...)` then `bullets.append(b)`).
- **Gems and souls are appended straight into their arrays** (lines 750, 783) with no `setup()` call, so they need their id set at the append site.

### 8.2.2 The change

```gdscript
# game.gd
var next_entity_id := 1                      # monotonic, never reset inside a run
var _player_entity := 0                      # the survivor's own id, reserved per peer

func _take_id() -> int:
    var id := next_entity_id
    next_entity_id += 1
    return id
```

- `zombie.gd`: `var net_id := 0`; set it in `setup()` from a new **required** parameter (zombies only ever enter through `_create_zombie`, so there is no call site that would break), or assign it right after `setup()` in `_create_zombie` — **prefer the parameter**, because a zombie that forgets its id is a silent bug and a required argument is a compile error.
- `bullet.gd`: same, `var net_id := 0` set in `setup_friendly()`.
- Gems and souls: a `net_id` on their scripts, set at the append site.
- Survivors: id == `peer_id`, already true since S2 (`GameState.add_player(2, ...)`). Zombies start at 1,000 so an entity id can never collide with a player id by accident; the snapshot encoder asserts `id >= 1000` for entities.
- Ids reset only in `_start_run()`, alongside `next_entity_id = 1`. Never on a pool return.

### 8.2.3 How it is proven (no networking in this step)

1. `--smoke`, `--party`, `--lobby`, `--meta` unchanged.
2. `--stress` fps within the existing 141-145 band — the id is one integer per entity and must not show up in a profile.
3. A new `--entityids` harness: spawn 2,000 zombies through the pool in waves of 50, let each die, assert **every id is unique across the whole run** and that no id is reused after its zombie died. This is the property S3 depends on, and it costs about 30 lines in `capture.gd`.
4. `--boss` and `--eventfest` still pass, because bosses come through `_create_zombie` too.

### 8.2.4 The trap that will actually bite

`debug_spawn_enemy()` is public API used by the harness (`capture.gd:1153`), and 10 harness call sites use `_create_zombie()` directly. If step 1 changes that signature without updating `capture.gd`, **every capture scenario breaks at once** — and a capture run is how screenshots are made for the README. Give the new `_create_zombie()` parameter a default, or update all 17 call sites (7 in `game.gd`, 10 in `capture.gd`) in the same commit. Do not do one without the other.

### 8.2.5 Definition of done for tomorrow

- Every zombie, bullet, gem and soul carries a `net_id` that is unique for the whole run.
- `--entityids` green, and all existing harnesses green with identical numbers (except `cards=27`, which is now the baseline).
- Zero lines of networking code changed. If step 1 needs a protocol change, the step was scoped wrong.

---

---

## 8.3 S3 progress

| # | Step | State |
| --- | --- | --- |
| 1 | Stable ids on zombies/bullets/gems/souls | **done** |
| 2 | `net_snapshot.gd` codec + `net_interest.gd` + `--netcodec` | **done** |
| 3 | Host sends 12 Hz, client stores (`tests/net_stream.ps1`) | **done** |
| 4 | Client applies zombies: position, hp, no AI | **done** |
| 5 | Players + aim on the client (remote avatars) | **done** |
| 6 | Events: `SPAWN`, `DEATH`, `FIRE`, `WAVE` | **done** |
| 7-8 | `--netbw`, freeze/host-left | **done** |

**Step 1 evidence:** `ENTITYIDS_RESULT spawned=2000 unique=2000 reused_nodes=1949 dupes=0 low=0 live_now=1` -> `ENTITYIDS_OK`. Regression band unchanged: `SMOKE_OK`, `PARTY_OK`, `LOBBY_OK pages=4 cards=27`, `BOSS_RESULT`, `STRESS_RESULT fps=145`, `COMBAT_RESULT wave=20`, eventfest clean.

**Step 2 evidence:** `NETCODEC_PURE iter=10000 worst_bytes=1166 mismatch=0` and `NETCODEC_REAL wave=20 zombies=200 sent=120 worst_bytes=1115 budget=1200` -> `NETCODEC_OK`. Two bugs, both now understood and worth remembering:

1. **`encode_u16` writes four bytes.** Godot's u16 primitive is not a two-byte write, so a "u16 slot" silently straddles the next field. The codec now writes each half with `encode_u8` and reassembles on read (`_put_u16` / `_get_u16`).
2. **Entity records started at a constant base instead of after the players**, so every entity overwrote the player block and the round-trip read back garbage. `encode` and `decode` now both derive `entity_base` from `player_count`.

The entity record is also 9 B, not 14: type and flags share one byte (low nibble type, high nibble flags) and animation `phase` is no longer on the wire, because 4 players + 120 entities at 14 B was 1,770 B. `phase` is derivable from the client's own tick, so nothing is lost that a client cannot reconstruct.

**Step 3 evidence:** `tests/net_stream.ps1` runs two real headless processes through the local relay. Host: `NETSTREAM_RESULT ticks=774 every=5 peers=1 sent=155 want=154`, guest: `NETLISTEN_RESULT recv=155 players=1 entities=4 wave=1` -> `NETSTREAM_ALL_OK`. Send rate is the 12 Hz the plan asks for, measured against the frame counter rather than a timer.

**Step 4 evidence:** the same two-process run now asserts that the guest *renders* the host's world, not just that it receives it. `NETLISTEN_RESULT recv=72 players=1 entities=90 wave=10 mirrored=90 local_spawns=0` -> `NETSTREAM_ALL_OK`. `mirrored` counts live client nodes built from snapshot ids; `local_spawns` is zero because `_spawn_one()` refuses to run on a guest, so every zombie on a client screen came over the wire.

**Step 5 evidence:** `NETLISTEN_RESULT recv=72 players=2 entities=90 wave=10 mirrored=90 local_spawns=0 avatars=1`. The guest now draws its teammate: `scripts/game/remote_avatar.gd` is a deliberately small Node2D - nameplate, health bar with a damage ghost, and interpolation toward the newest packet, because a body that snapped to a 12 Hz feed would visibly stutter. It is not `player.gd`, which reads `GameState.stats`, input and targets that a remote body does not have.

Three bugs surfaced here, and none of them were in the new avatar code:

- **Every client thought it was peer 1.** `GameState.local_id` defaults to 1, which is the host's id, and nothing ever updated it from the party. A guest therefore hid the host's player record as "self" and never drew it. `start_run()` now adopts `PartyService.snapshot()["self"]`.
- **The host had no survivor for its guests.** Only the local player was ever registered, so the snapshot could only describe one body. `_net_sync_party_members()` adds each peer to the registry on the host, at the party's current wave.
- **JSON peer ids are floats.** `peers` arrives as `[1.0]`, so `live.has(1)` is false for an Integer key and the prune freed every avatar one frame after creating it. It failed silently, at 12 Hz, forever. Compare normalised ints.

**Flakiness worth knowing about:** the two processes run their own 6 s timers, so the guest usually exits first and the host sees `PEER 2 LEFT`. Reading the peer list *after* the window then reported `peers=0` for a stream that had plainly served one, failing 2 runs in 4. The host now records the peak peer count *during* the window. Four consecutive clean runs after the fix.

**Bandwidth (the 8.1.5 stop condition):** at wave 10 with 90 entities in view the host sends **8.3 KB/s per peer**, about seven times the 1,200 B per-snapshot budget spent per second and well under the 20 KB/s that would force a redesign. Wave 1 is 0.6 KB/s. Three peers at wave 10 is therefore ~25 KB/s of *upload* in total, which is the number that matters for a host on an asymmetric connection.

Two timing bugs came out of measuring instead of assuming:

- **Frame counting is not 12 Hz.** `net_tick % 5` on a 60 Hz loop delivered 14.6 snapshots/s, because the real frame budget is not 60; then a naive `next = now` latch undershot to 11.3 Hz by discarding each frame's remainder. The stream is now deadline-driven: `next += interval` with a catch-up clamp, which measured `sent=72 want=72` in a 6.00 s window three runs running.
- **A dead socket still accepted sends.** `_on_closed` cleared `_active` but left `_link` set, so `send()` returned success into a closed socket. `PartyLink.is_alive()` now means *connecting or open* - using `is_open()` there killed rooms that were still opening, which is how the first version of this fix broke the host.

**Step 6 evidence:** a snapshot can only say what *is* alive. A zombie that dies between two packets would simply vanish, a teammate's shot would be silent, and a wave change would be invisible until the header moved. Four one-shot events now ride inside the same packet: `SPAWN`, `DEATH`, `FIRE`, `WAVE`. With a lethal test host at wave 20 the guest replayed **272 events that the host queued as 272** - 29 deaths, 179 spawns - for a queue that holds only 16 at a time. At wave 10 the two counters matched exactly (205 queued, 202 seen, three coalesced on purpose).

**Step 7 evidence - bandwidth.** `--netbw` packs the worst-case packet every combination can produce and measures it where the bytes actually go. A **saturated** packet is 1199 B at 4 players, 113 entities and 16 events, which at 12 Hz is **14.4 KB/s per peer** - over the 12 KB/s step-7 target, and deliberately not asserted, because interest culling never fills one. What is measured live is the real stream: **8.3 KB/s per peer at wave 10** (target <= 12) and 10.6 KB/s at wave 20, both far under the 8.1.5 stop condition of 20 KB/s. The honest statement is that the cap bounds a packet at 1.2 KB and the 12 Hz cadence bounds the rate at 14.4 KB/s in the pathological case; what keeps real play well under it is the 1500-unit interest radius, not luck.

Measuring the cap also corrected a number I had been carrying around: `MAX_ENTITY_COUNT` was 111, while the arithmetic allowed 113 (111 entities is 1181 B, and 113 is 1199 B). The cap was short of its own budget for no reason. It is now **113**, the largest count that fits, and `--netbw` asserts that one more entity would not - rather than asserting equality with a helper, which only proves the helper agrees with itself.

**Step 8 evidence - freeze, and losing the host.** Two failures that only a real experiment exposes:

- **A paused host went silent.** The pump ran in the arena's `_process`, and `get_tree().paused = true` stops it, so opening the pause menu starved every guest until the host resumed - indistinguishable from a host that closed the tab. The pump and the watchdog now run on a separate `NetRunner` node with `PROCESS_MODE_ALWAYS`, so **28 frozen packets** reached the guest during a 1.5 s pause with cadence unbroken (`missed=0`, `gap_avg_ms=83`).
- **A member declared below its reader is invisible.** `net_silent_ms`, and later `net_freeze_sent`, were declared further down `game.gd` than the functions using them. Godot does not warn; the reads returned 0 and the counters never moved. All net state now lives in one block above the pump.

The host-gone test kills the host process outright. The guest streamed 36-41 packets, then went to **`MainMenu`, run ended, party left**, within 0.1-3.3 s of the link dying - and the verdict is printed by a node parented to the tree root, because handling the loss frees the arena that would otherwise report it. A solo run never trips this: the watchdog only arms once the client has actually been in a party.

Regression after steps 7-8: `NETCODEC_OK`, `NETBW_OK`, `ENTITYIDS_OK`, `SMOKE_OK`, `PARTY_OK`, `LOBBY_OK pages=4 cards=27`, `STRESS_RESULT fps=139`, `BOSS_RESULT`/`KRAMPUS`/`FROST`, `COMBAT_RESULT seen=` 13 types, `RELAY_OK 9 checks`, `NETSTREAM_ALL_OK`, `NETHOSTGONE_ALL_OK`, web export clean.

### S4 progress

| # | Row | State |
| --- | --- | --- |
| 1 | Downed is state, not death (`FLAG_PLAYER_DOWN`) | **done** |
| 2 | No acting while down; zombies stop targeting | **done** |
| 3 | Revive by proximity (48 u, 2500 ms, 40% hp) | **done** |
| 4 | Bleed-out 45 s -> out/spectator (`FLAG_PLAYER_OUT`) | **done** |
| 5 | Run ends only on party wipe | **done** |
| 6 | Shared XP + per-player draft, 20 s auto-pick | **done** |
| 7 | Party scaling (hp x1.6/x2.2, quota +35%/player) | **done** |
| 8 | Teammate HUD (name, hp, downed, revive progress) | **done** |
| 9 | Boss aggro follows nearest upright survivor | **done** |
| - | `tests/netcoop.ps1` gate (+ `--smokedeath`) | **done** |
| - | Guest sends `DRAFT_PICK`, guest input/prediction | open (8.4.8) |

Evidence, divergences and what is still open: **8.4.6 - 8.4.8**.

**S3 is complete.** Everything in 8.1.4 now ships: the codec, the 12 Hz stream, the stars, the client's mirrored world, events, the bandwidth contract, freeze and host-loss. What it deliberately does not do is let a guest *move* - input is still local-only, and avatars are host-side copies - which is exactly the gap S4 opens with.

**S4 is complete too (8.4.6).** Co-op death rules, shared XP with a per-player draft, party scaling, the teammate HUD and boss aggro all ship, and a solo run is provably unchanged (`--smokedeath`). The co-op game is now playable as a party: a friend can go down, be picked up, or spectate to the end. What it still cannot do is carry a guest's own *input* - movement still snaps to the host's snapshots, and a guest's draft pick is auto-resolved rather than sent - which is the gap the next slice opens with (8.4.8).
The wire cost is 6 B per event (kind, x, y) and the budget is the thing that shaped the design:

- **16 events, not 32.** `MAX_ENTITIES` came down 128 -> **113** so that `4 players x 17 B + 113 entities x 9 B + 16 events x 6 B + 18 = 1181 B` still fits the 1200 B cap. `NETCODEC_EVENTS worst=1165 budget=1200`. The caps are *derived*, not chosen: any per-entity or per-event growth re-breaks the budget, so the next person must re-derive both rather than bump one.
- **Coalescing, not blocking.** A burst of 150 spawns in one tick cannot be sent, so the queue keeps the newest 16 and drops the oldest *spawns* first - a death always wins, because hearing that a body left matters more than hearing that one arrived. `net_events_dropped` reports the loss instead of hiding it.
- **The queue belongs to the wire, not the recipient.** My first version drained it inside `build_snapshot()`, which runs once per peer: the first guest in the list got every event and the rest got none. It is now drained once per tick in `_net_pump()` and passed to every peer's snapshot. This is the kind of bug that never shows up with one guest.
- **Deaths replay before the state.** `_net_apply_events()` runs before `_net_apply()` so the client can still look the mirror node up by net id, play the burst and the sound, and retire it - rather than noticing next packet that an id it was drawing has gone. A node culled by interest is *not* a death: it fades out silently.

**Assertion corrections that mattered:** the guest first failed with `wave_event_9!=10`, which was the test being wrong, not the code - `WAVE` announces the wave a run is *entering*, so it fires when the previous one clears and is legitimately behind a mid-run joiner. And `no_death_events` at wave 20 turned out to be the *harness*: the test host was killing nothing, because a default 10-damage gun cannot kill a wave-20 zombie in a six-second window (`kinds={4:17, 1:150, 3:5}` - spawns and shots, no deaths). The harness now makes its host invincible and lethal before measuring.

**The 12 Hz contract, measured honestly:** the sweep kept failing `rate:65!=72` at wave 20, and the cause was not events. `SNAPSHOT_INTERVAL_MS := 1000 / SNAPSHOT_HZ` is integer division, so the real interval is **83 ms**, and a perfect 6.00 s stream carries at most 72 sends, not 72-and-a-half. The harness now derives its expectation from the pump's own interval instead of re-deriving 12 Hz, and prints its telemetry: `gap_max_ms=96 gap_avg_ms=83 missed=0`, i.e. the sender is on time to within one frame every single tick. A stale-sentinel bug in my own reset (a `0` sentinel that read as "not yet sent") had me chasing a 13-second stall that did not exist; `-1` sentinel, and the stall disappeared.

One bug worth naming, because it is invisible in code review: `PartyLink.packet` carries three arguments `(from, payload, transport)` and my first handler took two, so Godot **silently dropped every delivery** while the socket counters looked healthy. `_on_packet` now takes all three and `party_service.gd` says why.

---

## 8.4 S4 in detail: co-op rules

S4 is not a networking slice. The wire already carries the whole world; what is missing is *rules that assume more than one survivor*. Every one of them is currently written as if the local player were the only player, and each has a place in the code that says so.

### 8.4.1 What is actually true today

| Rule | Today | Where it bites |
| --- | --- | --- |
| Dying | `_on_player_died()` ends the run for everyone and opens the results screen | `game.gd:1522` - a guest dying kills the host's run |
| Revive | `second_wind` is a solo self-revive resource on `run` | nothing in the code expects a teammate |
| Level draft | `begin_level_draft()` runs inside `GameState` for the one local run | four players leveling would each open a modal |
| XP | one `run` dictionary, one xp total | a guest's kills would have no owner |
| Pause | `toggle_pause()` pauses the tree; already bridged by `FLAG_FROZEN` | a guest can pause a host's world visually |
| Downed state | does not exist | falls straight from alive to run-over |

The host is the authority for all of it. A guest never decides that it is dead: it reports damage, the host decides, and the answer arrives as state like everything else.

### 8.4.2 The change, in order

Each row is verifiable on its own, and rows 1-2 are provable headless without a second process.

| # | Change | Verified by |
| --- | --- | --- |
| 1 | **`DOWN` becomes a player flag, not a death.** Header flag bit 1 (`PLAYER_DOWN`), plus `downed_until` in the player record's spare byte. The host keeps the player alive at 0 hp and ticking a revive timer. | `--netcoop` unit: down a player, assert the run is still active and the flag is set |
| 2 | **Downed survivors crawl and stop drawing aggro.** A downed player's input is ignored for movement speed but still read for revive presses. | `--netcoop`: downed player's velocity is 0 and no zombie targets it |
| 3 | **Revive by proximity.** Standing within `REVIVE_RADIUS` (48 units) of a downed teammate for `REVIVE_MS` (2500 ms) revives them at 40% hp. The timer lives on the host and rides in the snapshot; the client only draws the ring. | `--netcoop`: guest revives host-side downed player, hp returns at 40% |
| 4 | **Bleed-out.** 45 s downed with no revive ends that player's run for the run's remainder - they become a spectator, not a corpse, and the party continues. | `--netcoop`: timer expires, one player out, run still active |
| 5 | **Run over only when every survivor is out.** `_on_player_died()` stops calling `end_run()`; a new `_check_party_wipe()` runs on each down/out transition. | `--smoke` and `--party` still end a solo run exactly as before; `--netcoop` proves two downs do not end it, two outs do |
| 6 | **Shared XP, per-player draft.** XP goes into one party pool; the draft is a single party-wide screen the host drives, with each player picking their own card from the same three (a `DRAFT_PICK` client message). Solo behaviour is unchanged because a party of one is one picker. | `--netcoop`: two players pick different cards, both apply |
| 7 | **Party scaling.** `PARTY_HP_SCALE = 1.0 + 0.6 * (players - 1)` on zombie max hp and `PARTY_COUNT_SCALE = 1.0 + 0.35 * (players - 1)` on spawn budget, both applied host-side at spawn. | `--netcoop`: 3-player wave 1 has 1.6x hp and 1.7x count |
| 8 | **Teammate HUD.** Name, hp bar, downed state and revive progress for each peer. | `--partyshot` frames; manual check on the web build |
| 9 | **Boss aggro splits.** The boss targets the nearest living survivor rather than the local player. | `--boss` unchanged solo; `--netcoop` proves the target changes when one player goes down |

### 8.4.3 The `--netcoop` harness

One flag, run twice: once against a **synthetic party** (no sockets - the harness drives `build_snapshot` for three fake peers and feeds the results back in) and once in the two-process form through the real relay. The synthetic form is what makes rules testable in a single process at all, and it is the form CI-style sweeps use.

It prints one `NETCOOP_RESULT` line per rule with the numbers that prove it, and `NETCOOP_OK` only if every rule held. The two-process form adds the one thing the synthetic form cannot prove: that the guest's snapshot agrees with the host's decisions.

### 8.4.4 Gate

The plan's own success criterion: **a three-player run reaches wave 12 with one player downed and revived mid-wave, and the draft does not stall.** In harness terms, `tests/netcoop.ps1` starts a host and two guests at wave 10, has the host force one guest down, revives it, and asserts: run still active, the downed guest saw `PLAYER_DOWN` on its own record, the revive completed in <= 3 s, and no peer's packet went over budget while it happened.

### 8.4.5 Risks

- **The draft is the stall risk.** A modal that waits for every peer's pick can hang on one distracted player. The rule: a 20 s timer, auto-pick the left card for anyone who misses it, and the host never blocks the simulation on a draft - the world keeps running underneath, it is not paused for picks.
- **Guests cannot pause, and they will try.** `FLAG_FROZEN` already covers the visual side; S4 makes it explicit in the pause menu (a guest's pause menu offers *leave*, not *pause*).
- **Death is the one-way door.** Rows 1-5 must land before anything else, because every other rule is defined against 'who is still in the run'.

### 8.4.6 What landed (S4 evidence)

All nine rows are in and proven. The table below is harness output, not a summary of it.

```
NETCOOP_DOWN     run_active=true downed=true hp=0.0 flags=1
NETCOOP_CRAWL    moved=0.00 damage_taken=0.0
NETCOOP_REVIVE   bleed=44.8s->44.6s revived=true took_ms=2676 hp=40.0 want=40.0
NETCOOP_BLEEDOUT frames=78 out=true run_active=true flags=2
NETCOOP_WIPE     before=false after=true
NETCOOP_SCALING  hp 1p=100 2p=160 3p=220 quota 1p=55 3p=94
NETCOOP_BOSS     target_is_mate=true fell_back_to_upright=true
NETCOOP_DRAFT    mine=3 theirs=3 distinct=true auto_picked=2 level=2 xp=0.3
NETCOOP_HUD      drew=true downed_rows=1
NETCOOP_OK
SMOKEDEATH_OK    (a solo run still ends exactly as it did in v1.7)
NETCOOP_ALL_OK
```

`tests/netcoop.ps1` runs `--netcoop` and `--smokedeath` and is the gate for the rules side. `tests/net_stream.ps1` and `tests/nethost_gone.ps1` stay green with a party in the run.

### 8.4.7 Where S4 diverged from the plan

Four things did not survive contact with the code, and the plan was wrong about them:

1. **`DOWN`/`REVIVE`/`RUN_OVER` are not events.** §3.3 listed them as event types. Downing is *state*, not a thing that happened once - it lasts 45 s and changes every frame. It rides the per-player `flags` byte that already existed (`FLAG_PLAYER_DOWN := 1`, `FLAG_PLAYER_OUT := 2`), which costs **zero bytes**. The one genuinely new event is `EVENT_DRAFT_AUTO` (type 5), and that still fits the existing 16 x 6 B budget: `--netbw` reports `bytes=1199 budget=1200 entities=113 of_cap=113 spare_bytes=1`.
2. **The wipe check belongs in `out_player()`, not only in `damage_player()`.** A survivor can reach `out` by bleeding out, which never passes through the damage path. `--smokedeath` caught this: the party was wiped, the solo run kept running, and nothing had ever asked. `player_died` now fires from whichever path completes the wipe.
3. **`start_run()` only built one survivor's run.** A party member added afterwards had an empty `run`, so `is_upright()` was false and they were never a revive candidate or a wipe blocker. `GameState.join_run()` gives every survivor their own copy, with the party-wide values copied in so a solo read of `run` still sees them.
4. **`_netlisten` was a latent S3 gap.** The measure-only guest never set `_net_harness`, so the host-gone watchdog tore its arena down before it could print. `tests/net_stream.ps1` had been passing without proving the guest saw the party; it now reports `players=2 avatars=1`.

Two smaller notes worth keeping:

- **Headless runs far above 60 fps**, so a frame-counted wait is not a wall-clock wait. The revive test counts time, not frames: counting 145 frames ended the revive at 2440/2500 ms and looked like a bug.
- **`_draw_party()` can only be called from inside `_draw()`.** Calling it directly raises `Drawing is only allowed inside this node's _draw()` and aborts the harness; the test asks the HUD to `queue_redraw()` instead.

### 8.4.8 Still open after S4

Rows 1-9 are rules and UI. These are the pieces S4 deliberately did **not** touch:

- **Guests do not yet send `DRAFT_PICK`.** `GameState.take_party_draft()` and `game.party_draft_pick()` exist and are proven, but no packet carries a guest's pick to the host yet. The 20 s auto-pick is what keeps a guest from picking today: safe, but not the feature.
- **Positions are still host-authoritative without guest input.** `_net_note_guest_position` exists and nothing calls it; the host presumes an unreported guest stands with the host.
- **The two-process form of the gate is not written.** §8.4.3's host + two guests through the relay is still the synthetic single-process form. Every rule above is proved against real code paths, but not yet against a real socket carrying a downed flag.
- **Prediction.** Guest movement still snaps to snapshots. Correct and playable, not smooth.


### S5 progress

| # | Row | State |
| --- | --- | --- |
| 1 | Join blob (`MSG_JOIN`: meta, pact, name, token) | **done** |
| 2 | Kill attribution - no cross-banking of save totals | **done** |
| 3 | Per-player results via `compute_results_for()` | **done** |
| 4 | Host-stated tallies so every client agrees on the run | **done** |
| 5 | Mid-run join at the party's level and wave | **done** |
| 6 | 45 s reconnect window (`hold_slot`, `expire_held_slots`) | **done** |
| 7 | Reconnect by token, survivor moves to the new peer id | **done** |
| 8 | Teammate HUD shows `LOST` with the countdown | **done** |
| - | `tests/netmeta.ps1` gate (+ `--smoke`) | **done** |
| - | Blob carried end to end over a socket | open (8.5.8) |

Evidence, divergences and what is still open: **8.5.6 - 8.5.8**.

### 8.5 S5 in detail: meta, rewards, reconnection

#### 8.5.1 What is actually true today

S4 made the party *playable*. S5 makes it *fair* and forgiving, and the honest starting point is that both are currently wrong in ways nobody notices in a two-minute test.

- **Rewards are computed from whoever happens to hold the run dictionary.** `end_run()` builds `results` from `run` and writes the local `SaveManager`. In a party the host's `run` holds the party's counters, so a guest that ends its own run banks numbers it did not earn, and the host's save silently absorbs every teammate's kills.
- **`register_kill()` writes save totals directly.** `total_kills`, `total_bosses`, `total_golden` and `total_elites` are incremented on every kill on the machine that simulated it - which is the host, for everybody.
- **There is no join blob.** Nobody tells anybody their meta, pact or display name, so a remote survivor's stats can only be guessed from defaults. The survivor is a body with no build behind it.
- **A joiner starts at wave 1 of progression.** `join_run()` gives them their own `run` copy, which is correct, but it is a *fresh* run: level 1, party-level drafts never owed, no cards. Dropping into a wave-12 party as a level-1 survivor is not a welcome.
- **Disconnecting is permanent.** `peer_left` removes the survivor from `players`. There is no window, no slot, no way back.
- **Host-left is already handled** (S3): the watchdog freezes the world, says so, and returns to the menu. It does not need to change.

#### 8.5.2 The change, in order

| # | Row | The rule |
| --- | --- | --- |
| 1 | Join blob | `MSG_JOIN` carries the survivor's meta aggregate, pact id, display name and a resume token. The host resolves that survivor's stats from it instead of guessing. |
| 2 | Kill attribution | `register_kill()` takes the earner. Only kills the *local* survivor earned touch the local save totals, so the host stops banking the party's history. |
| 3 | Per-player results | `end_run()` computes results from **party counters + local multipliers**. Each client runs this for itself, on its own machine, against its own save. |
| 4 | Results agreement | The host sends the final tallies, so every client's results screen shows the same wave, kills and bosses. Soul totals stay local: they were always per-player. |
| 5 | Mid-run join | A joiner adopts the party's level, wave and xp; hp comes from their own build. They owe drafts from the moment they land. |
| 6 | Disconnect slot hold | A guest that drops keeps their survivor - frozen where they stood, still in the party - for `RECONNECT_WINDOW_S = 45`. |
| 7 | Reconnect | Rejoining the room with the same resume token re-attaches to that survivor in place, keeping hp, level, cards and position. |
| 8 | Party HUD | A held teammate shows as `LOST` with the countdown, so nobody wonders whether their friend is coming back. |

#### 8.5.3 The `--netmeta` harness

One flag, one process, no sockets. It builds a synthetic party of three survivors with *different* meta blobs, then proves each rule directly:

- Two survivors earn different kill counts; `--netmeta` asserts each one's `results.total` matches its own multiplier, and that neither save sees the other's kills.
- A joiner is added at wave 12 and asserts it inherited level and wave but its own max hp.
- A teammate is dropped and re-attached inside the window (same hp, same cards, same position), and again after the window expires (slot gone, rejoin starts fresh).

It prints `NETMETA_RESULT` with a per-row line, and `NETMETA_OK` only when every rule held.

#### 8.5.4 Gate

`tests/netmeta.ps1` runs `--netmeta` and the existing `--smoke` as a solo regression, because every rule here is also a solo rule (one player is a party of one). The gate is green when `NETMETA_OK` and `SMOKE_OK` both appear.

#### 8.5.5 Risks

- **Double rewards are the dangerous bug.** If both the host and the guest write the guest's souls, a player's save grows twice as fast in co-op as in solo. The rule that prevents it: **results are computed exactly once, on the machine whose save they land in**, from replicated counters. There is no path where one machine writes another's save.
- **A reconnect must not duplicate a survivor.** Re-attach is keyed on the resume token, and the token is claimed on first use - a second peer presenting a live token is refused rather than allowed to fork a survivor.
- **The 45 s window is a UI promise.** The slot is held host-side; the client is told it may come back. If the host's own party ends first, the window ends with the run.

### 8.5.6 What landed (S5 evidence)

```
NETMETA_ATTRIB     local_kill_banked=1 mate_kill_banked=0 party_kills=2
NETMETA_RESULTS    mine_total=215 mine_mult=1.00 their_total=430 their_mult=2.00 distinct=true
NETMETA_JOIN       level=12 wave=9 hp=160 host_hp=100
NETMETA_RECONNECT  held=true came_back=true kept_level=13 kept_hp=160 moved_id=true
NETMETA_EXPIRE     expired=true still_here=true
NETMETA_RESULT     fails=[]
NETMETA_OK
SMOKE_OK
NETMETA_ALL_OK
```

Regression: `--smoke`, `--party`, `--combat`, `--boss`, `--lobby`, `--netcodec`, `--netbw`, `--entityids`, `--stress`, `--smokedeath`, `--netcoop`, `--netmeta` all `rc=0` with their `_OK` marker. The two-process gates stay green: `NETSTREAM_ALL_OK` (721 B/packet, 12 Hz, `players=2 avatars=1`) and `NETHOSTGONE_ALL_OK`.

### 8.5.7 Where S5 diverged from the plan

1. **`_kill_credits_local()` almost broke the kill counter.** The first cut of row 2 returned early for a non-earning kill *before* incrementing `total_kills`, so `--netmeta` reported `local_kill_banked=0`: the counter had stopped moving for everybody, not just for teammates. The harness caught it because the first assertion is a positive one - the local kill must bank - and not only a negative one.
2. **A held slot was unclaimable.** `register_slot()` stamped `resume_claimed_by = p.id`, so the only peer that could ever present the token was the one that had already gone. Reconnecting means arriving with a **new** peer id every time, so the rule had to become: a *live* survivor may not be taken over (that is the fork to prevent), a *held* one may be claimed by anybody holding the token. The token is the claim, not the id.
3. **`results` had to become a function.** `end_run()` was one long block mixing arithmetic with save writes, which is exactly why a guest could not compute its own rewards. `compute_results_for(p)` now does the arithmetic for any survivor and `end_run()` calls it for the local one, so the party and the player agree on the numbers while only the player writes them.
4. **The tallies ride a control message, not the snapshot.** Wave and kills are already in the snapshot header (`wave`, `wave_kills`), but the header is 16-bit and the party needs bosses and golden too. Rather than grow a packet that is already exactly maximal at 1199/1200 bytes, S5 adds type byte `0xC0` for control messages - join blobs, tallies - and the snapshot is untouched.

### 8.5.8 Still open after S5

Everything in this slice is proved **in one process**. What a real socket still has to prove:

- **The `--netmeta` gate is synthetic.** Join blobs, tallies and re-attachment are exercised as function calls, not as packets between two Godot processes. The control channel is wired (`_net_send_join`, `_net_send_tallies`, `_net_on_control_in`) and `net_stream` proves it does not disturb the stream, but no test yet carries a blob end to end.
- **A reconnecting guest keeps its survivor; its camera and its body do not follow.** `_on_slot_reattached` moves the avatar on the host, but the reconnecting client is a fresh process that has to be told which survivor is now its own. That handshake is not written.
- ~~**Guests still do not send `DRAFT_PICK`** (from 8.4.8) or their input.~~ **Closed in 8.6.** A guest now sends both, over the socket, and the host honours them in the same tick. The reason they had never worked is in 8.6.1: the packets were addressed to a peer that does not exist.

## 8.6 S6 in detail: guest agency

### 8.6.1 What was actually wrong

S5 proved the rewards rules with function calls. Carrying them over a socket exposed a bug that no in-process test could have found: **every guest-to-host packet was addressed to peer 0, and the relay's host is peer 1.** `room_core.js` pins the host at 1 and assigns guests 2, 3, 4; `handle()` drops any `data` message whose `to` id is not in the room, silently, with no error to the sender. Until S6 nothing had ever been sent guest-to-host, so the bug had never had a chance to show.

So the S5 join blob - name, pact, build, resume token - had never once crossed a real socket. It was written, framed, and dropped in the relay.

### 8.6.2 Rows

| # | Row | State |
| --- | --- | --- |
| 1 | `PartyService.HOST_PEER_ID` + `send_host()`; one framing helper `_net_control_send()` | **done** |
| 2 | Guest input: move vector + aim, sent at the snapshot rate, applied by the host | **done** |
| 3 | Guest draft pick: the guest chooses its own card, the host applies it | **done** |
| 4 | A stale pick for an already-closed draft is dropped, not punished | **done** |
| 5 | Join blob survives a socket | **done** |
| 6 | `--netsync` harness + assertions inside `net_stream` | **done** |

### S6 progress

| Gate | Proves |
| --- | --- |
| `--netsync` | input accepted, body moves 110 px in 30 frames (= 30 x 1/60 x 220), downed guest frozen, pick honoured with the exact card asked for, stale pick dropped, solo untouched |
| `NETLISTEN_ACT` | over a live relay socket the host moved the guest 526 px in 2.5 s (~210 px/s vs the 220 stat) |
| `NETSTREAM_CONTROL` | the host read 127 control packets from the guest, including 4 join blobs |

### 8.6.3 Divergences and things learned

1. **`_survivor_position()` is the guest's body on the host.** `_net_apply_players()` only builds `RemoteAvatar` nodes from snapshots, and only guests receive snapshots - so the host has no avatar node for a guest. Moving `net_guest_pos` is what moves the survivor, because that is what every snapshot reads. The first cut depended on an avatar existing and therefore did nothing at all.
2. **Do not start the leg from the host's position.** The zero-input fallback in `_survivor_position()` is "stand with the host", which is right for a guest that has not reported yet and catastrophic as a movement origin: the first packet teleported the guest 290 px *backwards*. The order is now: last reported spot, else its avatar, else stand with the host.
3. **Snapshot `x`/`y` are quantized s16 (world x 10), not world units.** A decoded `5407` is 540.7 px. Measuring distance straight off the record overstated guest speed by exactly 10x, which is what made a correct 220 px/s look like a 5000 px sprint.
4. **The action phase ate the observation window.** `--netlisten` asserts it saw the host freeze *and* thaw; inserting a 2.5 s action phase before the watch loop consumed the window and produced a spurious `never_thawed`. The watch window now adds back the time the action phase spends.

### 8.6.4 Round two: the things a guest still could not do

Round one made a guest *heard*. Round two made a guest *present* - and found three more defects that only show up once two machines are honestly doing the same run.

| # | Row | State |
| --- | --- | --- |
| 7 | The host draws each guest's survivor, and aims it | **done** |
| 8 | A guest shoots, using its own stats and the host's hit detection | **done** |
| 9 | A kill is credited to the survivor who fired the bullet | **done** |
| 10 | Lifetime kill totals are banked exactly once, per machine | **done** |
| 11 | A guest's own kills reach its own save | **done** |
| 12 | Round-trip latency, measured by the game | **done** |
| 13 | A guest's pick lands over a socket, not just a function call | **done** |

### S6 progress, all gates

| Gate | Proves |
| --- | --- |
| `--netsync` | input accepted, body moves 110 px in 30 frames, downed guest frozen, pick honoured with the exact card asked for, stale pick dropped, host can see the guest, guest fires and the host does not bank the kill, personal totals banked once, `end_run` adds nothing twice, solo untouched |
| `NETLISTEN_ACT` | over a live relay the host moved the guest ~526 px in 2.5 s (~210 px/s against a 220 stat) |
| `NETSTREAM_CONTROL` | 126 control packets read from the guest, 4 join blobs |
| `NETSTREAM_DRAFTPICK` | a pick the guest made arrived and was applied **over the socket** |
| `NETSTREAM_PING` | \~14 ms round trip to the guest, measured not assumed |

### 8.6.5 What round two taught

1. **`total_kills` was counted twice.** `register_kill()` banked a kill live and `end_run()` banked `run.kills` again, so a 100-kill run added 200. Fixed by banking lifetime totals only where the kill happens, and by having the host tell each guest its own numbers (`apply_personal_totals`). A guest banks its own kills; it never banks a friend's, and the host never banks a guest's.
2. **A bullet is the only thing that knows who earned a kill.** At the moment a zombie dies, the shooter is a property of the projectile, not of the game node. Without `owner_id` on the bullet every kill - the host's and every guest's - was credited to whoever was simulating.
3. **Auto-aim made guest shooting almost free.** The player already picks its target and fires on a cooldown from its own stats, so the host can run exactly that rule for each guest survivor. No aim packets, no trusting a client with hit detection, no prediction to get wrong.
4. **A guest's body has to be a real node on the host.** The survivor was simulated and hittable while being invisible, because `_net_apply_players()` only ever runs on a guest. `_net_sync_guest_bodies()` gives the host a drawn body per guest and hides it when the survivor is held.
5. **Latency has to be measured.** Neither the relay nor the WebRTC layer exposes it, so the game stamps its own ping over the control channel and answers it on both sides. A party panel that cannot say "32 ms" cannot explain why the game feels wrong.
6. **Ping must be handled before the host/guest split.** The first cut answered pings only in the host branch, so the guest never replied and the host measured nothing. A shared concern belongs above the role branch.
7. **The freeze/thaw window must wait for the event, not for a clock.** Any fixed grace period is a coin flip once the two processes start at different times; the guest now watches until the thaw actually arrives, with a hard cap.
8. **A freed instance cannot be assigned to a typed variable.** During teardown `player.target` is already freed, and assigning it to `var current: Node2D` raises before `is_instance_valid()` can guard it. It is untyped now, deliberately.

### 8.6.6 Guest parity: complete, and what is left

Worth stating plainly, because it is easy to assume otherwise: **the only input this game has is the movement stick.** Shooting is automatic and target-driven, and there is no dash or skill key. So once a guest's stick reaches the host and the host fires for it, the guest has every control the host has. There is no remaining input row to port.

- **TURN is not configured.** WebRTC falls back to the relay when a direct path fails, which works, but a symmetric NAT costs more relay bandwidth than it should. Needs a TURN server and credentials - an external dependency, not code.
- ~~**No browser-to-browser verification** of the two-player path beyond the headless relay pair.~~ **Done in 8.7** - two real Chromium tabs now create and join a party over the local relay.
- **Mobile is unproven, and it was already unproven.** A guest's movement is read through the same `read_move_input()` that the touch stick feeds, so a mobile guest needs no separate code - but the headless `--mobile` harness still reports `stick=(0,0) moved=0.00`, because synthesised touches do not reach the viewport in headless. That predates S6 and is untouched by it.

### 8.7 Real-browser pass: three bugs the headless harnesses could not see

Every S0-S6 harness was green, and online multiplayer was still broken for a real player. Opening two Chromium tabs against `local_relay.js` found three faults, all in code the headless gates never executed:

1. **A second join hung forever on `JOINING <CODE>...`.** `signaling.gd` created one `WebSocketPeer` at parse time and reused it for every connect. Godot cannot reopen a peer that has closed, so any join after the first sat on a dead socket: `COOPDBG` showed `state=1 wsready=0` until the relay dropped us as `NO_ROOM`. Fixed by allocating a fresh `WebSocketPeer` in `_connect()` after closing the old one.
2. **The WebRTC handshake crashed the frame** with `FATAL: Index p_index = -1 is out of bounds` (`cowdata.h`), which killed `poll()` and froze the guest one frame after joining. Cause: `create_offer()`/`create_answer()` are asynchronous and answer on `session_description_created`; the code called `set_local_description("offer")` immediately with no description, pushing an empty SDP into the backend. Fixed by connecting `session_description_created` and letting `_on_local_description()` do the set, on both the guest and host paths. P2P is also now opened from `poll()` on the next frame instead of inside the signaling callback, and is ignored when the offer SDP is empty.
3. **The party widget recursed into itself.** `_refresh()` ended with `changed.emit()` while `_refresh` was itself connected to that same `changed` signal - infinite recursion the moment a room became active. Nothing consumed the outbound signal, so it was removed.

Verified afterwards in two real browser tabs: host shows `PMP6V / 2 SURVIVORS · PEER 2 JOINED`, guest shows `IN PARTY PMP6V // YOU ARE PEER 2`, both `state=2 wsready=1`, zero console fatals. Headless regression re-run clean: `NETMETA_OK`, `NETSTREAM_OK`, `NETHOSTGONE_OK`, `SPIKE_OK` (1000/1000 packets, 0.000 loss, ~17 ms RTT), `net_coop` `VERDICT PASS`.

**The lesson worth keeping:** "all harnesses green" proved the *code paths* worked, not that a *player* could get into a room. Both remaining bugs lived in the plumbing between the two - socket lifetime and asynchronous WebRTC - which synthetic tests happily skipped. Test the product the way it is played, or the tests only prove the tests.

### 8.8 Deploy pass: surge updated, the worker is the one thing left

- **Surge: done.** `build/web` was republished to both live domains. Both now serve `index.pck` at exactly 2,064,396 bytes, byte-identical to the local build, so the two browser fixes from 8.7 are live.
  - https://rng-zombie-survivors.surge.sh/ (primary, also `CNAME` in `build/web`)
  - https://littleguy22.surge.sh/ (mirror, referenced by `MIRROR_URL` in `data/credits.gd`)
  - Surge is authenticated on this machine as `rngzombiesurvivors239@euploading.com`, so republishing needs no setup: `npx --yes surge build/web <domain>`.
- **The worker is not deployed, and that is the only thing blocking real online play.** Confirmed three ways: `/health` - a route that exists in `worker.js` and answers `{"ok":true}` - returns 404, as do `/` and `/ws`; the 404 body is `error code: 1042`, Cloudflare's "worker not found"; and the browser reports `WebSocket connection to 'wss://rng-coop-signaling.party.workers.dev/ws?mode=create' failed: Unexpected response code: 404`. So the game is behaving correctly - `PROD_URL` is the right URL, the client dials it, and the server is simply not there. The host correctly falls back to `PARTY CLOSED` instead of hanging.
- **Why I could not finish it:** `wrangler deploy` fails with `In a non-interactive environment, it's necessary to set a CLOUDFLARE_API_TOKEN`, and there is no Cloudflare credential on this machine. Worker unit tests pass locally (`test_room.js`, `test_relay.js` both exit 0), so the code is ready - only the deploy is missing.

### 8.9 Why creating a party "kicked" you

The report was "creating a party kicks me every time". The cause was 8.8 - the worker is not deployed - but the *symptom* was a separate bug, and a worse one, because it hid the cause:

- **The client waited forever.** Pointed at a host that is not there, Godot keeps the peer in `WebSocketPeer.STATE_CONNECTING` indefinitely instead of closing it. The game sat on "OPENING A PARTY..." with no way out. A headless probe against a dead port confirmed it: `ws=0 alive=true err=` for the entire 15 s window, never once reaching CLOSED. Fixed with an explicit `CONNECT_TIMEOUT_MS = 8000` in `signaling.gd`, which reports `NO_SERVER` and closes the peer.
- **A 404 was reported as a normal close.** In the browser, Godot surfaces a failed handshake as `STATE_CLOSED` with **no error set**, so the client emitted `closed` - the same event as a friend leaving - and the UI said "PARTY CLOSED". `poll()` now tracks whether the socket ever reached OPEN: closed-after-open is a real close, closed-before-open is `NO_SERVER`.
- **`is_live()` trusted a flag over the socket.** It now also requires the peer not to be CLOSED, so a silently dead link cannot keep a party "alive".
- **`room_closed` was invisible.** It emitted `closed`, so the "the host left" reason could never reach the UI. It now emits `failed` with `ROOM_CLOSED`.
- **The status was overwritten after the error.** `_on_failed()` clears `_active` before `_process()` sees the dead link, so the `if _active:` recovery branch was skipped and the last real message was lost. The recovery path now always states why the party ended, and the widget got a readable message for each code (`CAN'T REACH THE PARTY SERVER`, `NO PARTY WITH THAT CODE`, `THAT PARTY IS FULL`, `THE HOST LEFT THE PARTY`).

Verified in a browser against the **real production URL**: `err='NO_SERVER'`, `state=3`, panel reads "CAN'T REACH THE PARTY SERVER" instead of a silent kick, and the button is usable again. With a working relay the same build still creates a room (`HVWJW / YOU ARE PEER 1`). A new `--netfail` harness locks all three cases in (dead server, live server, unknown code) and `tests/netmeta.ps1` now starts and stops the relay it needs, so the gate proves both halves.

**This makes the failure legible; it does not by itself make co-op work.** The party still cannot be created until the worker in 8.8 is reachable - which, as of 8.10, means claiming the temporary account and repointing `PROD_URL`.

**8.10 The relay is deployed and permanent**

`wrangler deploy --temporary` needs no login: Cloudflare provisions a throwaway account, deploys the worker, and hands back a claim URL that keeps it alive for **60 minutes**. That deploy succeeded and got the user a live relay before any account setup existed.

The account was then claimed, which made it permanent with **no redeploy and no CLI**. Ownership was verified through the API: account `Held Handbell` (`733c452a6e39ef85020eb1f668038243`), workers.dev subdomain `held-handbell`, script `rng-coop-signaling`.

Final state:

- worker: `https://rng-coop-signaling.held-handbell.workers.dev` (`/health` -> `{"ok":true}`)
- `scripts/net/net_config.gd` `PROD_URL` now points there; the old `rng-coop-signaling.party.workers.dev` is left behind and 404s.
- `wrangler.toml` pins `account_id` and `workers_dev = true`, so a future `npx wrangler deploy` cannot land the worker in another account and silently change the URL the game dials.
- both surge domains republished from the same `index.pck`.

**Verified end to end**: a party created from the plain public URL in a real browser (`3RMT3`, `YOU ARE PEER 1`), and `--netcoop` passes a full host+guest handshake.

**8.11 Cloudflare credentials**

The token path is worth recording because it cost a round trip: a token stored via `request_secret` is a `secretRef` that only the webhook-signature feature can consume, and there is no way to hand it to a shell command. `wrangler` therefore cannot be authenticated from a stored secret. A token supplied directly in chat does work - it was used for `wrangler whoami` and `wrangler deploy`, both scoped to the user's own account - but a token pasted into chat should be revoked afterwards.

A `--temporary` deploy is the better first move for this project: it needs no credentials at all and proves the relay works before asking the user for anything.

## 9. Friends list (v1.9 scope)

Requested after co-op worked. Recorded here so the shape is agreed before any code exists, because a friends list is not an extension of the party relay - a party is ephemeral and a friends list is not.

- **Identity.** Today a player is anonymous. Friends need a stable ID: a long-lived random *player key* in `localStorage`, plus a display name. No password, no email.
- **Persistence.** The relay Durable Object stores nothing (`worker.js`, line 5) and should stay that way. Friends need durable storage - Cloudflare D1, on the same account that now hosts the relay.
- **Presence.** "Online / in a party / playing" needs a heartbeat, so each player's live state has to be tracked somewhere outside the room object.
- **Requests.** Send, accept, decline, remove, block - with dedupe and a spam limit, because the relay is public and unauthenticated today.
- **UI.** A friends panel, invite-to-party, and join-a-friend's-party on top of the existing `PartyService`.

**The limit a Fortnite-style list cannot dodge:** without a password or email, an account is only as trustworthy as the browser's copy of the player key. Clearing site data loses the account, and on a shared PC anyone can impersonate another player. Fine for playing with friends; not a real account system.

The alternative - real logins, e.g. Cloudflare Access or a Discord login - is durable and verifiable, and costs the user a sign-in each session. That trade is the open decision, and browser keys are the recommended start.

### 8.13 JOIN does nothing with a good code (reported)

Reproduced with a new gate rather than guessed: `--netfail` now hosts a room, leaves, and then drives the same `PartyService.join()` the button calls. Against the local relay the host was given `3ZTVR` and joining `3ZTVR` answered `NO PARTY WITH THAT CODE`.

The relay is not at fault. A standalone Node probe creating a room and then joining it gets `created` then `joined` with `peer: 2` on **both** the live worker and `local_relay.js`. So the code minted is good and the server's join path is correct; the client is what loses it.

### 8.12 One regression caught by the gates


Raising `CONNECT_TIMEOUT_MS` to 20000 while chasing the dead-host behaviour broke `--netfail`: the harness waits 15 s for the dead-server message, so the connect never timed out inside the window and the status stayed `OPENING A PARTY...`. Twelve seconds of timeout would have passed the test but made every real player wait longer. Restored to 8000, which is past any real handshake - a cold worker answers in well under one second - and short enough that the game never looks frozen. All six gates green afterwards.

## 8b. Deploy runbook (now done once)

The worker is deployed and permanent (8.10). To redeploy after changing `worker.js`:

    cd server/signaling
    npx wrangler deploy

`wrangler.toml` pins `account_id` and `workers_dev`, so this always lands at `https://rng-coop-signaling.held-handbell.workers.dev`, which is what `PROD_URL` in `scripts/net/net_config.gd` already names. No game re-export is needed unless that hostname changes.

Check it with `curl https://rng-coop-signaling.held-handbell.workers.dev/health`, which should return `{"ok":true,...}`.

Still genuinely open: **TURN is unconfigured** (symmetric NAT falls back to the relay, which works but costs bandwidth) and **mobile touch remains unproven**.


## 9. File map

### New

| Path | Purpose |
| --- | --- |
| `autoload/net.gd` | Autoload: role, peer ids, session state, packet dispatch, tick counters. |
| `scripts/net/transport.gd` | Interface: `open_host`, `open_client`, `send`, `poll`, `peer_left`. |
| `scripts/net/transport_webrtc.gd` | `WebRTCMultiplayerPeer` star, SDP exchange with the signaling worker. |
| `scripts/net/transport_ws.gd` | `WebSocketMultiplayerPeer` for localhost and headless tests. |
| `scripts/net/signaling.gd` | Worker client: create room, join room, relay blobs. |
| `scripts/net/snapshot.gd` | Encode/decode with `StreamPeerBuffer` and the quantization above. |
| `scripts/net/interest.gd` | Per-client visibility filtering and the 120 cap. |
| `scripts/game/run_player.gd` | One player's run state: hp, level, xp, stats, upgrades, revives, downed. |
| `scripts/ui/party_hud.gd` | Teammate cards, connection dot, ping button. |
| `scenes/lobby.tscn`, `scripts/ui/lobby_menu.gd` | Host/join panel, code, four slots, ready state. |
| `net/signaling/` | Cloudflare Worker + Durable Object, `wrangler.toml`, README, Node fallback. |

### Changed

| Path | Change |
| --- | --- |
| `project.godot` | `Net` autoload; version bump at S7. |
| `autoload/game_state.gd` | Run state moved behind `RunPlayer`; facade properties; `compute_stats_for()`; `world_frozen`; party mutators; per-player draft. |
| `autoload/save_manager.gd` | `mp` section and backfill. |
| `scripts/game/game.gd` | Role gating, entity id assignment, snapshot emit, per-player targets, party centroid spawning, draft orchestration, run-over rules. |
| `scripts/game/player.gd` | `local_controlled` and remote/interpolated modes, input source indirection, prediction and reconciliation. |
| `scripts/game/zombie.gd` | Nearest-player targeting with hysteresis, contact attribution, remote mode. |
| `scripts/game/bullet.gd`, `xp_gem.gd`, `soul_drop.gd`, `chest.gd`, `hazard_field.gd` | Owner attribution, nearest-player pickup, remote mode. |
| `scripts/ui/hud.gd` | Party strip, connection quality, ping. |
| `scripts/ui/level_up_menu.gd` | Party draft: host-rolled cards, timer, no local pause. |
| `scripts/ui/pause_menu.gd` | Host-only pause; guests see a waiting state. |
| `scripts/ui/death_screen.gd` | Downed vs run over; per-player reward line. |
| `scripts/ui/main_menu.gd` | PLAY WITH FRIENDS card, URL `?room=` handling, party shortcut. |
| `scripts/debug/capture.gd` | `--mp-host`, `--mp-client`, `--mp-assert`, lobby and draft captures. |
| `data/balance.gd` | Party scaling constants; version. |
| `README.md`, `ROADMAP.md` | Co-op section, roadmap revision 7, v1.8 entry. |

---

## 10. Testing

### Headless, every slice

```
godot --headless -- --mp-host --ws=8800 --test-save
godot --headless -- --mp-client --ws=8800 --test-save --bot=2
godot --headless -- --mp-client --ws=8800 --test-save --bot=3
```

A 90-second wave-10 run with two client bots, asserting:

1. Zombie positions agree within 1.5 units after 2 s of steady state.
2. Party HP, level, wave and kill counts agree exactly.
3. No packet exceeds 1,400 bytes and no client exceeds 16 KB/s.
4. A forced 400 ms packet gap produces a smooth catch-up, not a teleport storm.
5. Freeze, draft open and draft close leave every peer frozen or unfrozen together.
6. Killing the host mid-run produces a run-over screen on every client with the correct wave.

### Capture harness

Extend `--capture` with `lobby_host`, `lobby_join`, `lobby_full`, `party_hud`, `draft_party`, `downed` and `reconnected` shots, in the same style as the existing screenshots in `tests/`.

### Browser matrix

- Two tabs, one machine, Chrome: the everyday dev loop.
- Chrome + Firefox, two machines on one LAN.
- Chrome + Safari, two machines on different networks (this is the TURN test).
- Host on desktop, guest on a phone in landscape, guest on a tablet.
- Host tab backgrounded for 10 s: the party freezes and resumes, nothing desyncs.

### Performance

`--bench30` in host mode with two bot clients: the host must still hold its frame budget with three snapshot encodes per tick. If it does not, the answer is interest filtering and a 10 Hz snapshot rate, not a smaller horde.

---

## 11. Risks

| Risk | How it bites | Mitigation |
| --- | --- | --- |
| **Hidden host tab** | Browsers throttle background tabs to ~1 Hz; the whole party freezes. Participating, even hosting, is fine - being invisible is not. | `visibilitychange` freezes the party and banners it; resume restores the run exactly. Tested in S6. |
| **NAT failures** | Two friends simply cannot connect, with no error a player understands. | TURN configuration in settings; a connection-quality readout; a retry with a tether-it-to-a-phone hint. Measured, not guessed, in S0. |
| **Host CPU** | The host simulates 200 bodies and encodes three streams; the horde drops a tier for everyone. | Co-op cap scaling, interest filtering, 10 Hz fallback, `--bench30` host gate at S3 and S6. |
| **Godot web WebRTC quirks** | Channel configuration, message size limits or a missing API surface only appear in the browser. | S0 exists only to find this out, on both transports, before any game code depends on it. |
| **The facade refactor breaks solo** | `GameState.run` is read 75 times; a wrong split silently changes damage or rewards. | S1 ships with no networking at all, and its gate is the existing harness plus a delta against v1.7 smoke numbers. |
| **Draft scope creep** | Co-op draft becomes a redesign of the card economy. | Shared level, personal cards, 20 s timer, nothing else. Rerolls stay local requests; no new card mechanics. |
| **Reconnection edge cases** | A reconnect that resurrects a player at the wrong anything is worse than a clean drop. | 45 s TTL, resume at last known position and level, and a test that force-quits a client mid-run. |
| **Host advantage** | The host sees zero latency. | Accepted. Aim, damage and spawns are all host-side, so there is no hit-registration advantage for guests - only reaction time, which is the price of hosting. |

---

## 12. What ships

- `PLAY WITH FRIENDS` on the PLAY page, a five-letter code, and a lobby with four slots.
- A shared arena for 2-4 survivors, shared waves and bosses, personal builds, a party draft, downed-and-revive, and a run that only ends when the party does.
- Each player's Souls, achievements and history landing in their own local save.
- A deployed signaling worker, a documented deploy step for both surge domains, and a README section that explains hosting, joining, TURN and the friends-only trust model.
- Version v1.8.0 in `Balance`, the menu, README and roadmap, all agreeing.

### After v1.8 (not in this plan)

- A dedicated headless server and 6-8 player rooms, reusing the same packet format.
- A **friends list** (v1.9): persistent player keys, D1-backed friend requests, presence heartbeats, and join-a-friend's-party - scoped in 8.12. The trust limit is explicit: an account is only as durable as the browser key, because there is no password or email.
- Daily seeded co-op runs, which is where v2.0's leaderboards and shared seasonal modifiers actually become worth having.
- Unreliable snapshot channel and delta compression, if measurement asks for them.
