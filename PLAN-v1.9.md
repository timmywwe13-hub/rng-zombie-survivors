# v1.9 - The Descent

**Status:** shipped in v1.9.0
**Builds on:** v1.8.0 - Winterfest Lobby
**Target:** v1.9.0
**Theme:** a run with a shape, a choice after every boss, and a reason to go back in.

---

## 0. The decision in one page

v1.8 gave us a better place to stand between runs. v1.9 gives the run itself a
beginning, a middle, an end, and a story you can tell afterwards.

A run becomes **four Acts of ten waves** instead of an undifferentiated ladder.
Every Act ends with a boss. After the first three, **a Gate opens** and the
player chooses one of three routes into the next Act. Each route is a biome plus
an optional **Contract** (a rule that makes the next Act harder) and a **Boon**
(an immediate reward). At wave 40 the fourth boss, **The Hollow Sun**, clears
the Descent; the player can stop and bank the run, or continue into Endless.
Before the run, a **Threat** ladder (0-10) adds optional difficulty for extra
Souls and titles. A local, date-seeded **Daily Descent** gives every player the
same fixed route once a day.

Three decisions define the release:

| # | Decision | Why |
| --- | --- | --- |
| 1 | Runs are four Acts with a Gate after each boss. Wave 40 is a clear; Endless continues past it. | The game currently has no shape and no win screen. Ten-wave chunks are readable, testable, and fit a 20-40 minute session. |
| 2 | Difficulty is opt-in twice: Threat before the run, Contracts at each Gate. Rewards are Souls and run-scoped Boons, never permanent power. | Players who want a calm run keep one (the safe Gate). Players who want a story get one. Permanent power would flatten the skill tree and rebirth. |
| 3 | The Daily Descent is local, deterministic, 1x, and has no backend. | It is honest about what we can support offline, and it forces the RNG/determinism work that the Daily and future local records can use without a server. |

### Alternatives considered

| Alternative | Verdict |
| --- | --- |
| Bring back online co-op / friends list | **Rejected.** v1.8 removed the party netcode and archived PLAN-v1.8 because managed/school networks block WebSocket relays. v1.9 is not the place to re-litigate that. |
| Daily runs only ("Living Game" early) | **Rejected as the headline.** It adds a reason to return but no decisions inside a run. A public version would need a backend and anti-cheat; the local version does not. Folded in as a local mode. |
| A fourth permanent upgrade branch / more rebirth power | **Rejected.** Power creep, and it does not fix run sameness. The new decisions are inside the run, where the game is best. |
| Multiple weapons or survivors | **Rejected.** Huge art, animation, and balance cost; it would split the card pool and delay the structure the game needs. |
| A separate finite campaign mode | **Rejected.** Two modes split the audience and double the balance surface. The Descent clear is a milestone inside the existing run. |
| Backend leaderboards / cloud saves | **Out of scope and not planned.** Target networks block online features; v2.0 is offline-only. v1.9 does the local groundwork instead. |
| Ascension-only ladder (Hades heat) | **Folded into Threat.** One difficulty system, not two. |

### What this plan is not

This is a design and delivery plan, not an implementation. Every number below is
a starting point to be tuned in the slice that owns it. The code references are
to today's files and are there so the plan can be checked against reality.

---

## 1. Goals and success criteria

### Goals

1. **Give a run a shape.** Acts, a Gate choice, a boss at each boundary, and a
   clear at wave 40. A player should be able to describe a run in one sentence:
   "I took the Bone Orchard pact, nearly died to the Bellkeeper, and cleared at
   Threat 3."
2. **Make every Act boundary a decision.** Three routes, not one. The safe route
   is always real; the greedy route is always tempting.
3. **Make difficulty a choice, not a wall.** Threat 0 adds no difficulty
   modifier and keeps Act I as it is today. Higher Threat is prestige and Souls,
   not a new permanent stat.
4. **Make the game truthful.** Fix the docs/version drift, remove code that no
   longer has a caller, and replace the solo 45-second bleed-out dead end with
   an actionable Last Stand.
5. **Make randomness a decision, not noise.** Separate gameplay, draft, and
   cosmetic RNG so a seed can be reproduced. This is the foundation for the
   Daily and for future local records.
6. **Ship content that changes how a run plays**, not just more of it: two
   gate-only biomes, two enemies that ask for target priority, two bosses with
   distinct patterns, and cards that support the new routes.

### Success criteria

- At every Act boundary the player sees exactly three routes, at least one with
  no Contract, and can choose with mouse, keyboard, or touch.
- A run can reach and clear Act 4 at Threat 0. Act 3 and Act 4 are reachable in
  normal play, not only in a test harness.
- Every Contract has one visible tag in the HUD or pause list and one measurable
  effect. No Contract raises entity caps.
- Threat 0-10 is selectable as it unlocks; the unlock ladder is visible and
  cannot be skipped by editing a URL or save.
- The same Daily seed on the same build produces the same run-state hash across
  two headless runs at 1x. Cosmetic settings do not change the hash.
- A v1.8 save loads without losing progress; new fields backfill; old history
  rows without Act/Threat still render.
- Wave 30 performance is no worse than v1.8. Wave 40 is measured and has an
  explicit budget before the final boss is tuned.
- `Balance.GAME_VERSION`, the in-game version, README, ROADMAP, and the export
  all say 1.9.0 at ship.
- Solo down is actionable within 8 seconds. No 45-second wait with no input.
- The game is fully playable offline. The Daily is local and makes no network
  request.

### Out of scope

- Online co-op, friends lists, lobbies, matchmaking, cross-play.
- Online leaderboards, accounts, cloud saves, telemetry.
- New permanent progression (skill nodes, rebirth upgrades, permanent stats).
- New playable characters or weapon types.
- Full input remapping, layered music, localization.
- A save-schema rewrite. v1.9 is additive only.
- PvP or AI companions.

---

## 2. Player-facing design

### 2.1 The shape of a run

```text
Act I      waves  1-10   boss: Alpha Brute / Krampus
   Gate 1  choose biome + Contract + Boon
Act II     waves 11-20  boss: Siege Warden / Frost Monarch
   Gate 2  choose biome + Contract + Boon
Act III    waves 21-30  boss: The Bellkeeper
   Gate 3  choose biome + Contract + Boon
Act IV     waves 31-40  boss: The Hollow Sun
   CLEAR    bank the run, or continue into Endless
Endless    waves 41+    gates every 10 waves; no second clear
```

- Act boundaries are **after** the boss dies, not at the start of a wave. The
  wave-advance check in `game.gd` currently does not consult `boss_ref`
  (`scripts/game/game.gd:336-349`); v1.9 adds an explicit boss guard so a Gate
  can never open while a boss is alive.
- The run still ends when the player dies. Clearing Act 4 is a milestone, not a
  forced ending. "Continue into Endless" resumes at wave 41 with the same build,
  Contracts, and Threat. "End run" opens the results screen with the clear
  recorded.
- Clearing Act IV pays a one-time **+200 Soul clear bonus**, once per run,
  included in the results. It is flat (not multiplied by Threat or Contracts)
  and is subject to the Daily's first-run bank.
- When the player continues, the Act counter keeps going (Act V, VI, ...), Gates
  continue every ten waves, and the boss rotation drops The Hollow Sun so the
  final boss stays special.
- The first ten waves stay familiar. Act I's biome is rolled exactly as today
  (`GameState.start_run` line 764; `Balance.pick_biome` lines 560-576), so the
  opening distribution and the first boss do not change.

### 2.2 The Gate

The Gate is a paused, full-screen choice with three route cards. It is the
heart of the update.

| Part | What the player sees |
| --- | --- |
| Route | Biome name, a one-line hazard warning, and a palette swatch. |
| Contract | Name, rule in plain language, and a risk rating (1-3 pips). The safe route says "No Contract." |
| Boon | The immediate reward: heal, Souls, reroll, banish, revive, or a Rare card. |
| Risk | Pips plus a one-line "what it costs" summary. |
| Action | Click/tap, or keys 1-3. No time limit. |

Rules:

- Exactly three options. One is always **safe** (no Contract, modest Boon).
  One carries a risk-1 or risk-2 Contract; the last carries a risk-2 or risk-3
  Contract. The player sees the pips before choosing.
- Options are distinct: no duplicate biome and no duplicate Contract.
- The current biome is never offered.
- At Gate 1 and Gate 2, at least one option offers a gate-only biome (Bone
  Orchard or The Hive) for the Act being entered. This is how players meet the
  new content.
- The Gate uses `draft_rng`, not the simulation stream, so the offer is stable
  and does not depend on how many zombies died. Choosing a route still changes
  the run, but it does not re-roll combat.
- The Gate is skipped only in the debug auto-pick harness. Normal play always
  shows it; the Daily shows a read-only route card with Continue. `--smoke` and
  `--descent` auto-pick the safe route.
- If a level-up draft is open when the boss dies, the Gate waits for the draft
  to close. The Gate is never layered under a draft or a boss banner.
- If the player dies as the boss dies, death wins; the Gate does not open.

### 2.3 Contracts

Contracts are run-scoped rules. They are the "cost" side of a Gate. Each can be
taken at most once per run. Three Gates means at most three Contracts in a
normal clear; Endless can stack more, but the pool is finite and a Gate falls
back to a safe route when no Contract is left.

| ID | Name | Risk | Rule | Reward |
| --- | --- | --- | --- | --- |
| `bloodrush` | Bloodrush | 1 | Enemy move speed +18%; contact damage +10%. | +15% Souls; tier-1 Boon. |
| `iron_horde` | Iron Horde | 1 | Enemy HP +30%; spawn interval +12% (slightly fewer bodies). | +20% Souls; tier-1 Boon. |
| `open_season` | Open Season | 2 | Elite chance +8 percentage points; elite HP +25%. | +20% Souls; elites drop +1 Soul; tier-2 Boon. |
| `thin_rations` | Thin Rations | 2 | All healing and regeneration -40%. | +25% Souls; +1 reroll; tier-2 Boon. |
| `emberfall` | Emberfall | 2 | Hazards fire 25% more often and deal +30% damage. | +20% Souls; tier-2 Boon. |
| `boss_due` | Boss's Due | 2 | Boss HP +35%; boss cooldowns -20%. | +40% boss Souls; tier-2 Boon. |
| `swarm` | Swarm | 2 | Spawn count +20%; enemy cap -10 (a floor, never a raise). | +15% Souls; +15% XP; tier-2 Boon. |
| `famine` | Famine | 3 | XP -25%; chest chance -50%. | +30% Souls; next Gate offers a guaranteed Rare card; tier-3 Boon. |
| `golden_hunt` | Golden Hunt | 2 | Golden chance x4; Golden escape time -40%. | +10% Souls; Golden drops +100 Souls; tier-2 Boon. |
| `blood_debt` | Blood Debt | 3 | Max HP -25%; damage +15%. | +25% Souls; +1 revive; tier-3 Boon. |

Implementation notes:

- Contract effects are **multiplicative modifiers** keyed by a single vocabulary
  (see 3.3). They compose with Threat and are read through `GameState.mod()`.
- No Contract changes `ZOMBIE_CAP`, `BULLET_CAP`, spawn queue caps, or the
  quality ladder. `swarm` lowers the cap by 10; it never raises it.
- `boss_due` uses boss cooldown multipliers, not new attack patterns. This keeps
  the boss slice testable and readable.
- `famine`'s "guaranteed Rare" is a flag on the next Gate's Boon, consumed on
  offer; it does not alter draft rarity weights globally.
- Contract Souls are applied once, at results, as a separate multiplier line.
  They do not inflate in-run Soul drops.

### 2.4 Boons

Boons make a risky Gate immediately worth it. They are run-scoped and resolve
before the next wave.

| Tier | Boons |
| --- | --- |
| 0 (safe) | +25 Souls, or heal 20% of max HP. |
| 1 | +50 Souls, or heal 35%, or +10 max HP. |
| 2 | +1 reroll, +1 banish, or a free common card. |
| 3 | +1 revive, full shield, or a free Rare card. |

A Boon is always granted. A safe Gate gives a small one; a reckless Gate gives a
large one. The UI shows the exact number before the player commits. A "free
card" Boon grants a random card of the stated rarity immediately; it does not
open a second draft screen.

### 2.5 Threat

Threat is the pre-run difficulty ladder. It is selected on the PREP page and
stored with the run.

| Tier | Name | Modifiers (cumulative) | Souls |
| --- | --- | --- | --- |
| 0 | Descent | Baseline. No Threat modifier; Act I matches v1.8. | +0% |
| 1 | Chill | Enemy HP +10%. | +12% |
| 2 | Pressure | Enemy damage +10%. | +24% |
| 3 | Pack | Elite chance +5 pp. | +36% |
| 4 | Rush | Enemy speed +6%. | +48% |
| 5 | Bell March | Boss HP +20%. | +60% |
| 6 | Ember Wind | Hazard interval -15%. | +72% |
| 7 | Hunger | Healing -20%. | +84% |
| 8 | Black Snow | Enemy HP +15%, damage +10%. | +96% |
| 9 | Siege | Spawn interval -10%. | +108% |
| 10 | Nightfall | Boss cooldowns -20%, enemy speed +10%. | +120% |

- Unlock: Threat 1 after reaching Act II. Threat N (2-10) after clearing Act IV
  at Threat N-1. The selector shows the next requirement, not a locked mystery.
- Threat is **prestige plus Souls**, never permanent power. The only exclusive
  rewards are titles and achievements.
- Threat 5 and 10 grant the titles "Bell March" and "Nightfall". The Threat 6
  achievement is "Black Snow"; it is not a title.
- The Daily uses **Threat 2** regardless of unlocks so every player can play the
  same route.
- Threat is saved as `threat_unlocked` and `threat_cleared`; it is not derived
  from `deepest_act` alone, because a player can clear Act IV at a low Threat.

### 2.6 The Daily Descent

One fixed route per local calendar day, generated from the date. No server.

- **Seed:** FNV-1a of `"RNG-DAILY-" + YYYY-MM-DD` from the local date. A date
  string is enough; no time zone math beyond `Time.get_date_string_from_system()`.
- **Route:** fixed Threat 2, fixed Act II/III/IV biomes, one fixed Contract per
  Gate. The route is generated once from the seed and shown on the PLAY card
  before the run.
- **Attempts:** unlimited. The menu shows today's best wave/Act/Souls and the
  number of attempts. There is no "one try" punishment; the mode is a puzzle,
  not a tournament.
- **Souls:** only the first completed attempt each day banks Souls; later
  attempts still update the record but pay 0. This keeps the Daily from becoming
  the best Soul farm. The menu and results say "SOULS BANKED - FIRST RUN".
- **Lock:** speed is 1x for the whole run. Pause is allowed. Auto-pick is
  allowed. Auto-restart is allowed (it starts a new attempt).
- **Record:** best wave, Act, Souls, Contracts, and whether the Descent was
  cleared, for **today only**, plus lifetime `days` and `total_attempts`.
  No historical table in v1.9.
- **Share code:** `DAILY-YYYYMMDD` shown on the results screen and in the menu.
  The web build also accepts `?daily=YYYYMMDD`. A past date opens **practice**:
  it is playable and deterministic but does not write a best. This is a nice
  offline feature with no server.
- **Honesty:** the Daily is local. The results screen says "LOCAL RECORD - no
  leaderboard." v2.0 stays local; there is no planned ladder.
- **Content changes:** a patch that changes content changes old dailies. v1.9
  records the build version with the daily best and does not promise permanent
  replayability across versions.

### 2.7 New content inventory

| Type | Count | What |
| --- | --- | --- |
| Biomes | 2 | Bone Orchard, The Hive (gate-only) |
| Hazard kinds | 2 | Bone rings, spore pods |
| Enemies | 2 | Censer (support), Stalker (ambush) |
| Bosses | 2 | The Bellkeeper, The Hollow Sun |
| Cards | 8 | See 4.4 |
| Evolutions | 2 | Ossuary Colossus, Requiem Engine |
| Synergies | 2 | Grave Choir, Last Light |
| Elite modifier | 1 | Frenzied |
| Contracts | 10 | See 2.3 |
| Threat tiers | 11 | 0-10 |
| Achievements | 10 | See 4.6 |
| Titles | 5 | See 4.6 |
| Modes | 1 | Daily Descent |

That is the "big" part: three run-level systems (Acts/Gates, Contracts, Threat),
one mode (Daily), and a content pack that makes the routes feel different.

---

## 3. Systems design

### 3.1 Run state and data flow

New run fields (all additive):

```gdscript
run = {
    # existing fields...
    "act": 1,
    "threat": 0,
    "contracts": [],          # ids, in pick order
    "boons": [],              # ids, for results
    "gate_index": 0,          # how many Gates have opened
    "gate_pending": false,
    "daily": false,
    "daily_date": "",
    "daily_route": [],        # [{biome, contract, boon}, ...] for display
    "cleared": false,
    "deepest_act": 1,
    "seed": 0,
}
```

- `start_run(force_biome := "", daily_date := "")` keeps its current signature
  shape. `daily_date` non-empty starts a daily; `force_biome` still serves the
  Winterfest event and tests.
- `GameState.run_seed` is set before `start_run` builds the run. It seeds the
  simulation and draft streams, not the global RNG.
- `GameState.contract_effects()` returns the merged modifier dictionary from
  active Contracts; `GameState.threat_effects()` returns the tier's merged
  dictionary; `GameState.mod(key, default)` multiplies them and clamps to safe
  ranges. One function, one vocabulary, no per-system special cases.
- `run["biome"]` changes when a Gate is chosen. `game.arena.apply_biome()` and
  `game.hazards.start_biome()` are called together, after the old hazards are
  cleared. No live hazard survives a biome change.
- `run["act"]` is derived but stored so results and saves do not have to
  recompute it. `act = clampi((wave - 1) / 10 + 1, 1, 999)`.

### 3.2 Deterministic RNG

Today `--seed` seeds the global RNG (`game.gd:189-201`), but gameplay and
cosmetics share it. Examples: draft rarity (`upgrade_database.gd`), bullet crit
(`bullet.gd:60`), orbit crit (`player.gd:180`), spawn/drop rolls (`game.gd`),
zombie cooldowns (`zombie.gd:168-205`), damage-number jitter and audio pitch.
`crowd_stride` and quality tiers also skip simulation ticks, so two devices can
diverge even with the same seed. The Daily cannot be fair without fixing this.

Design:

| Stream | Owner | Used by |
| --- | --- | --- |
| `sim_rng` | `GameState` | Spawns, drops, crits, AI cooldowns, hazard timers, boss patterns. Seeded from `run_seed`. |
| `draft_rng` | `GameState` | Card offers, rarity, Gate routes, Boons. Seeded from `run_seed + 1`. |
| global RNG | Engine | Cosmetic only: damage-number jitter, audio pitch, snow, flourishes, menu ambience. |

Rules:

- No gameplay call may use bare `randf()`/`randi()`. A grep gate in S1 checks the
  gameplay files for `randf(`/`randi(` and requires an explicit stream.
- `UpgradeDatabase.roll_rarity()` and `pick_weighted()` take an optional
  `rng: RandomNumberGenerator`; when null they keep the old global behavior for
  editor tools and old tests. `GameState.make_offer()` always passes
  `draft_rng`.
- `zombie.setup()` takes the RNG from `game.sim_rng`; cosmetic `has_hat` may use
  global but must not affect stats or behavior.
- `hazard_field` placements and timers use `sim_rng`.
- `--seedcheck` compares a **state hash** after 20 simulated seconds:
  `wave, kills, hp, xp, souls, zombie count, boss hp, sorted (id, type, x, y)`.
  Run it twice with the same seed; hashes must match. Toggle damage numbers,
  screen shake, and flourishes; hashes must still match.
- Low-end mode changes entity caps by design, so it is **excluded** from the
  equality test. The Daily is local. An online ladder would need a
  simulation-equivalent mode or a server-verified seed; it is not planned. Say
  so; do not pretend.
- Fixed-step replay is not in scope. The test runs headless at 60 Hz, 1x, with
  adaptive quality off. The Daily also forces 1x. Variable delta remains a known
  source of tiny divergence; the hash uses tolerant float rounding (0.01).

### 3.3 Modifier vocabulary and application points

All values are multipliers, default `1.0`, except two additive keys:
`elite_chance_bonus` (percentage points) and `enemy_cap_add` (a signed body-cap
floor). Threat and Contracts merge by multiplication for the multipliers and by
addition for the two exceptions; clamps prevent a negative or zero.

| Key | Applied at | Today's code |
| --- | --- | --- |
| `enemy_hp` | After per-type/boss/party scaling. | `zombie.gd:142-165` |
| `enemy_speed` | `effective_speed()`. | `zombie.gd:213+` |
| `enemy_damage` | Contact/projectile damage setup. | `zombie.gd:146` |
| `spawn_interval` | When the wave sets its spawn timer. | `game.gd` wave setup |
| `elite_chance_bonus` | Elite roll, additive percentage points, then clamp. | `game.gd:421` |
| `elite_hp` | Elite HP after `ELITE_HP_MULT`. | `zombie.gd:150-151` |
| `enemy_cap_add` | Added to `_alive_cap()`, floored at 40; never above the normal cap. | `game.gd:_alive_cap` |
| `hazard_interval` | Biome hazard timers only (not boss lanes). | `hazard_field.gd` |
| `hazard_damage` | Biome hazard damage only. | `hazard_field.gd` |
| `healing` | All heals and regen. | `GameState.heal_player` |
| `xp_gain` | XP awards. | `GameState.add_xp` |
| `chest_chance` | Chest roll. | `game.gd` death handler |
| `golden_chance` | Golden spawn roll. | `game.gd` spawn |
| `golden_escape` | Golden escape timer. | `GameState.golden_escape_seconds` |
| `boss_hp` | Boss HP after normal scaling. | `zombie.gd:157-160` |
| `boss_cooldown` | Boss ability timers only. | `zombie.gd` boss branches |
| `max_hp` | `compute_stats()` post-pass, then clamp current HP. | `GameState.compute_stats` |
| `damage` | `compute_stats()` post-pass. | `GameState.compute_stats` |
| `soul_mult` | Results only. | `GameState.compute_results` |

Order matters: per-type base, wave scale, elite, boss, party, then Contract and
Threat. `max_hp`/`damage` apply after cards and skill-tree stats so the
multiplier is legible.

### 3.4 Gate flow and pause semantics

```text
boss dies
  -> wave clear banner
  -> 1.1s delay (existing)
  -> if a draft is open: wait; the Gate opens when it closes
  -> if act boundary: gate_pending = true; gate_overlay.open()
       menu_open = true; get_tree().paused = true
       overlay process_mode = ALWAYS
  -> choose
       apply biome + hazard
       apply contract + boon
       act += 1
       hide overlay; unpause; menu_open = false
       _setup_wave(next_wave)
```

- The Gate must not be opened by `_on_zombie_died` directly; the existing wave
  clear path is the single place that advances. This avoids double gates and
  handles a boss that dies after the quota.
- `wave_advance_pending` must be cleared before opening the Gate, and the advance
  timer must not run while paused (`get_tree().paused` stops `game._process`
  anyway, but the state must be clean).
- A boss guard is added: if `boss_ref != null` and alive, the wave-clear timer
  does not start. The HUD says "BOSS" instead of "WAVE CLEAR" once until the
  boss dies.
- Auto-pick harnesses set `GameState.auto_gate := true`; the overlay picks the
  safe route immediately (one frame) so `--smoke` cannot hang.
- Escape/back does nothing on the Gate. There is no way to skip the choice. The
  safe route is the escape hatch.
- If the player quits to menu from the Gate, the run is abandoned; that is the
  existing quit behavior, not a new trap.

### 3.5 Switching biomes mid-run

`arena.apply_biome(id)` (`scripts/game/arena.gd`) reads `Balance.BIOMES` colors
and rebuilds decor; `hazard_field.start_biome()` currently supports only
`vents`/`icefall`. Extend without a new scene:

1. Clear hazards, lanes, and warning rings; `hazards.start_biome(new_id)`.
2. `arena.apply_biome(new_id)`; rebuild decor from data, not a hardcoded
   `if frostfall` branch.
3. A 0.25s color wipe covers the pop. The run does not pause for it; the Gate
   already paused.
4. Existing zombies, bullets, and pickups stay. No teleport, no heal, no free
   kill. Only the floor, decor, and hazard set change.
5. `run["biome"]` updates for results and the history row.

Biome data gets `gate_only`, `hazard`, `hazard_count`, and `decor` keys. The
`gate_only` flag excludes a biome from `pick_biome()`'s first-Act roll. The event
biome (`frostfall`) keeps its event flag and can appear in Gates while
`Seasonal.is_active()`.

### 3.6 Boss mapping

The current rotation is slot-based (`Balance.BOSS_ROTATION`,
`Balance.BOSS_ROTATION_EVENT`, lines 553-558). v1.9 maps by Act:

| Act | Normal | Winterfest | Behavior |
| --- | --- | --- | --- |
| I | `boss` (Alpha Brute) | `krampus` | Existing. |
| II | `warden` (Siege Warden) | `frost_king` | Existing. |
| III | `bellkeeper` | `bellkeeper` | New: toll rings + censers. |
| IV | `hollow_sun` | `hollow_sun` | New: three phases. |
| V+ | `["boss","warden","bellkeeper"]` cycle | same | Endless only; no Hollow Sun repeat. |

- `boss_type_for_wave(wave, event)` becomes
  `boss_type_for_act(act, event)`, with a wave wrapper for compatibility.
- Wave 10/20/30/40 are still boss waves (`BOSS_EVERY_WAVES = 10`). Do not add a
  second boss cadence.
- A boss at Act IV is not a damage sponge: its HP is tuned against the Act IV
  player build, and its phases are readable. `boss_hp` modifiers from Threat and
  `boss_due` apply after the base.
- The event bosses still replace Acts I-II during Winterfest. The Bellkeeper and
  Hollow Sun appear in both event and normal runs, so the new content is not
  locked behind a holiday. The Siege Warden sits out an event run (it already
  shares the rotation today); the normal run keeps it at Act II.

### 3.7 Solo Last Stand

v1.8 kept downed/bleed-out/revive after removing co-op. In solo, `down_player`
starts `BLEED_OUT_S = 45.0` but `_near_upright_teammate` can never find a
teammate (`scripts/game/game.gd:1540-1555`; `GameState.party_wiped`), so the
player waits 45 seconds doing nothing and then dies. That is not a feature; it
is a dead end.

v1.9 replaces solo down with **Last Stand**:

- On reaching 0 HP in solo, the player is downed for **8 seconds**.
- A prompt appears: `SPACE / TAP - LAST STAND`. Pressing it revives at 30% HP
  with 2 seconds of invulnerability and a small knockback ring.
- One Last Stand per run, tracked separately from `revives` (Second Wind).
- If the timer expires, the run ends immediately; no 45-second wait.
- The survivor model (`GameState.players`, `RunPlayer`, `party_size()`) stays.
  It is load-bearing for down/revive and is a reasonable base for future
  companions or co-op. Do not rip it out as part of this release.
- The existing 45s bleed-out remains for a future multi-survivor run; solo simply
  uses the shorter clock. The HUD text says "LAST STAND" in solo.
- This is in scope because a "big update" should not ship a known 45-second
  dead end, and the Gate/victory work already touches the run lifecycle.

### 3.8 Save shape

Bump the save schema to **2** in both `Balance.SAVE_VERSION` and
`SaveManager.DEFAULTS["version"]` (they are separate constants today).
The loader is additive (`SaveManager._merge_with_defaults`), so a v1 save
simply gains keys. No destructive migration.

```json
{
  "version": 2,
  "descent": {
    "deepest_act": 0,
    "cleared": false,
    "clears": 0,
    "threat_unlocked": 0,
    "threat_cleared": -1,
    "contracts_seen": [],
    "titles": [],
    "daily": {
      "date": "",
      "seed": 0,
      "attempts": 0,
      "total_attempts": 0,
      "best_wave": 0,
      "best_act": 0,
      "best_souls": 0,
      "best_cleared": false,
      "banked": false,
      "days": 0,
      "last_day": "",
      "build": ""
    }
  },
  "run_history": [
    {
      "wave": 33, "act": 3, "threat": 2, "daily": false,
      "contracts": ["bloodrush", "thin_rations"],
      "cleared": false, "souls": 812, "...": "existing fields"
    }
  ]
}
```

- `run_history` stays capped at 5 (`_sanitize_history`). New rows carry Act,
  Threat, daily, Contracts, and cleared. Old rows default to Act 1 / Threat 0 /
  empty Contracts when read; do not rewrite the file just to backfill.
- `contracts_seen` is the Codex discovery list; a Contract is "seen" when it is
  offered at a Gate, not only when taken. This makes the Codex fill in.
- `daily.days` counts distinct days with at least one attempt; `last_day` is the
  date string. `best_*` is today's best only; a new day resets them but keeps
  `days`.
- `titles` is separate from achievements. Titles are display-only.
- Settings gain no new keys in v1.9. The Threat selector reads save data; it
  does not need a setting.
- `SaveManager` sanitizes `descent` with defaults and clamps:
  `deepest_act 0-999`, `threat_unlocked 0-10`, `threat_cleared -1-10`,
  `contracts_seen` to known ids, `titles` to known ids, daily counters >= 0.
  `-1` means "no Threat clear yet"; `cleared` records a clear at Threat 0.
- A malformed or missing `descent` object is replaced with defaults; a malformed
  history row is dropped as today.
- `--test-save` keeps using the separate test file.

---

## 4. Content

All numbers are provisional. Each slice owns its tuning. Names are final enough
to write data and UI against.

### 4.1 Biomes and hazards

| ID | Name | Palette | Gate only | Hazard |
| --- | --- | --- | --- | --- |
| `frostline` | Frostline | Existing | No | Vents |
| `ash_yard` | Ash Yard | Existing | No | Vents |
| `frostfall` | Frostfall | Existing | No (event) | Icefall |
| `bone_orchard` | Bone Orchard | Ivory / bone / candle-amber | Yes | Bone rings |
| `the_hive` | The Hive | Chitin violet / sick green | Yes | Spore pods |

**Bone Orchard.** A quiet ossuary of rib arches, candle stubs, and stacked
skulls. Hazard: four **bone totems**. Each telegraphs a ring, then an annulus
expands from 70 to 320 units over 0.8s, damaging anything in the band. Standing
close to the totem (inside 70) or far outside 320 is safe. This is a movement
puzzle, not another circle to walk out of. Damage 16, interval 7.0s, telegraph
1.25s. Arena decor: bone piles, rib arches, candle flames (procedural, no new
textures).

**The Hive.** A breathing nest of pods, resin, and spores. Hazard: five **spore
pods**. Each telegraphs a small circle, then bursts for 10 damage in a 90-unit
radius and, every second burst, asks the game to spawn one runner at the pod if
the live cap allows it. Interval 5.5s, telegraph 0.9s, active 0.9s, max 4
pod-spawned runners per wave. The spawn request is a signal; the hazard never
touches the zombie array directly. Arena decor: pods, hanging sacs, drifting
spore motes.

Both biomes are `gate_only`, so the Act I roll is unchanged. Their weights for
Gate offers are 40 each, versus 25 for the three existing biomes, to make the
new content show up without making it mandatory.

Hazard additions to `hazard_field.gd`:

- `bone_ring`: stores center, inner radius, outer radius, expansion time, and a
  damage-once set (or a per-tick cooldown) so a player is not hit every frame.
- `spore_pod`: reuses the vent timer pattern plus a `spawn_requested` signal.
- Both draw with the existing primitives; no shaders, no textures.
- New hazard damage obeys `hazard_damage` modifiers and the player's armor/i-frames.

### 4.2 Enemies

| ID | Name | HP | Speed | Contact | XP | Behavior | Debut |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `censer` | Censer | 85 | 52 | 8 | 10 | `ward` | Act II+ (wave 11+ pool, 2x in Bone Orchard) |
| `stalker` | Stalker | 60 | 115 | 11 | 8 | `stalker` | Act II+ (wave 11+ pool, 2x in The Hive) |

**Censer.** A slow, robed carrier swinging a green censer. It grants nearby
non-boss zombies **25% damage reduction** (aura 240, refreshed every 0.5s). It
does not stack; the strongest aura wins. Counter: "Break the censer; its smoke
hardens the horde." It is a target-priority enemy, not a damage race. It must
not scan all zombies every frame: use the existing separation/grid query or a
0.5s timer that fills a small reusable array.

**Stalker.** A thin, low silhouette with a single bright eye. It circles at
~380 units, then locks a 0.55s dashed line and leaps 340 units at high speed.
Counter: "Watch the dashed line; sidestep when it locks." It is the first enemy
that punishes standing still without adding a bullet. It uses the existing
telegraph line drawer and cannot dash through the arena bounds.

Both are added to `Balance.ZOMBIE_TYPES` with weights and `from_wave: 11`; the
`censer`/`stalker` behaviors are new branches in `zombie.gd`. The spawn table
gets a small biome affinity (2x weight in their home biome) only if it does not
complicate the existing weighted roll; otherwise the Gate's biome is enough
flavor and the enemies appear everywhere after Act II.

### 4.3 Bosses

| ID | Name | Base HP | Speed | Radius | XP | Pattern |
| --- | --- | --- | --- | --- | --- | --- |
| `bellkeeper` | The Bellkeeper | 2600 | 42 | 62 | 320 | Toll rings; summons Censers; enrages below 50%. |
| `hollow_sun` | The Hollow Sun | 4200 | 38 | 68 | 500 | Three phases: lanes, volley, Stalkers, final enrage. |

**The Bellkeeper.** A hunched bell-ringer with a cracked bronze bell. Every 6.5s
it tolls: a ring telegraphs at its feet, then expands from 130 to 380 units over
0.8s, dealing 20 damage in a 46-unit band. The safe spot is the quiet center
(inside 130, outside the boss's 62-unit body), so the fight asks the player to
move *toward* the boss, not away. Every 12s it summons three Censers (capped at
3 alive and not applied to the boss). Below 50% HP the toll interval drops to
4.5s and the bell flashes red. Counter: "Stand in the bell's quiet center, then
break the censers." It does not use lanes or volleys; its identity is the ring
and the support spawns. `--boss bellkeeper` should show the ring, the summon, and
the enrage within 20 seconds.

**The Hollow Sun.** A black orb ringed by a dim corona, wrapped in chains. It is
the Act IV clear and the only boss with phases:

- **Phase 1 (>65%):** three rotating lane beams (a slow pinwheel), plus a
  5-projectile solar volley every 4.5s. The lane entry gets `angle` and
  `spin` fields; `_tick_lane` rotates the line and the damage test uses
  point-to-segment distance. This is an extension of the existing lane code,
  not a new hazard system.
- **Phase 2 (35-65%):** two lanes, volley every 3.8s, and summons two Stalkers
  every 10s (cap 2). A visible phase transition: the corona contracts, the
  arena dims for 0.4s.
- **Phase 3 (<35%):** enrage. All cooldowns x0.75, contact damage +20%, the
  corona turns white. No new attack types; the existing ones get faster and the
  player is already tired. That is the point.
- On death: the victory overlay, the clear recorded, and the `sunless` +
  `descent_cleared` achievements. No loot explosion that can be missed.

The Hollow Sun is not repeated in Endless. Act V+ cycles the first three bosses.

### 4.4 Cards, evolutions, synergies

**Cards (8).** All effects use existing stat keys; no new combat engine feature.

| ID | Name | Max | Effect per stack | Rarity weight |
| --- | --- | --- | --- | --- |
| `grave_ward` | Grave Ward | 4 | +10 shield, +1 armor. | 28 |
| `carrion_feast` | Carrion Feast | 6 | +0.35 HP per kill. | 34 |
| `pale_lantern` | Pale Lantern | 5 | +8% Souls, +12 pickup radius. | 40 |
| `bellows` | Bellows | 6 | +0.3 explosion power, +2 burn. | 30 |
| `nightglass` | Nightglass | 5 | +4% crit chance, +8% crit damage. | 40 |
| `quickstep` | Quickstep | 6 | +5% move speed, +5% XP. | 40 |
| `ossuary_plate` | Ossuary Plate | 5 | +1.5 armor, +12 max HP. | 38 |
| `sporeheart` | Sporeheart | 4 | +0.12 chain rate, +4% slow. | 28 |

- They are themed to the new biomes but not locked to them. A player who never
  takes a Gate can still see them in the normal draft.
- `Pale Lantern` and `Quickstep` are utility cards for players who want Souls or
  tempo, not another damage stack.
- `Sporeheart` uses the existing chain/slow stat helpers; if the slow cap makes
  it unreadable, replace the slow with +2 burn and keep the chain. Tune in S6.
- No card has a downside. Trade cards are interesting, but v1.9 already has
  Contracts for risk; keep the card pool friendly.

**Evolutions (2).**

| ID | Name | Requires | Effect |
| --- | --- | --- | --- |
| `ossuary_colossus` | Ossuary Colossus | Ossuary Plate x3 + Scrap Plate x3 | +10 armor, +120 max HP, +10% damage reduction. |
| `requiem_engine` | Requiem Engine | Grave Ward x2 + Shockwave x2 | +1 shockwave power, +30 shield, +5% damage reduction. |

**Synergies (2).**

| ID | Name | Requires | Effect |
| --- | --- | --- | --- |
| `grave_choir` | Grave Choir | Carrion Feast + Grave Ward | +2 armor, +0.25 HP per kill. |
| `last_light` | Last Light | Pale Lantern + Nightglass | +10% crit damage, +8% Souls. |

All four are data-only: requirements and stat effects. No new behavior. This is
deliberate; the bosses and Contracts carry the new mechanics.

### 4.5 Elite modifier

**Frenzied** (from wave 21, added to `Balance.ELITE_MODIFIERS`):

- Below 50% HP: +45% move speed and +30% contact damage.
- A red pulsing ring appears at the feet while active so the change is readable.
- Does not stack with itself; uses the existing `haste_timer`/modifier color path.
- The AI check runs in the zombie tick, not a new per-frame scan.

### 4.6 Achievements and titles

Achievements (10, added to `AchievementDatabase`):

| ID | Name | Condition |
| --- | --- | --- |
| `first_gate` | Crossroads | Choose a Gate route for the first time. |
| `act_three` | Deep Enough | Reach Act III. |
| `descent_cleared` | The Descent | Clear Act IV at any Threat. |
| `bellbreaker` | Bellbreaker | Defeat The Bellkeeper. |
| `sunless` | Sunless | Defeat The Hollow Sun. |
| `threat_three` | Pressed | Clear Act IV at Threat 3+. |
| `threat_six` | Black Snow | Clear Act IV at Threat 6+. |
| `contract_collector` | Fine Print | Take 8 different Contracts across runs. |
| `daily_regular` | Creature of Habit | Play 10 Daily Descents. |
| `bone_orchard` | Ossuary | Clear an Act in the Bone Orchard. |

Titles (5, display-only): `bell_march` (clear at Threat 5), `nightfall` (clear
at Threat 10), `bellbreaker`, `sunless`, `daily_devotee` (10 dailies). The
profile lists earned titles and the results screen shows the newest one; there
is no equip UI and no gameplay effect.

---

## 5. UI

The menu system is procedural and already has four pages plus a compact layout.
v1.9 adds surfaces without adding a new page.

### PLAY

- Row 2 becomes three cards: Tutorial, Codex, **Daily Descent**. The Daily card
  shows today's route summary, best, and "LOCAL" tag; if today's best is cleared,
  it shows the clear. It is never hidden behind a lock.
- The Play card shows the selected Threat ("THREAT 3") and the last clear.

### PREP

- Row 2 becomes three cards: **Threat**, Skill Tree, Rebirth. The Threat card
  cycles 0..unlocked with left/right or click; it shows the next unlock
  requirement when the player tries to go past the cap.
- Row 3 stays Event, Tutorial.
- Starting a run passes the selected Threat. The selected Threat persists in save
  data, not a setting, so it survives restarts.

### RECORDS

- Add a **Descent band** above the history table: deepest Act, clears, highest
  Threat cleared, today's Daily best, Contracts seen / 10.
- History rows gain columns for Act, Threat, and a "D" marker for Daily. The
  table is compact; if three columns do not fit, show Act/Threat on one line and
  Contracts as a second line. The plan prefers a readable two-line row over a
  clipped table.
- Existing career/biome charts remain. The biome chart now includes Bone Orchard
  and The Hive (`main_menu.gd` iterates `Balance.BIOMES` for labels).

### Codex

- Add a sixth tab, **DESCENT**, after AWARDS. It lists:
  - Contracts: name, rule, risk, seen/taken counts.
  - Threat tiers and titles.
  - Biome/hazard notes for the two new biomes (the Bestiary already covers
    enemies and bosses).
- The tab row currently hardcodes 5 tabs and `_tab_w = (width - 92) / 5`
  (`codex_overlay.gd:54,95`). Change to a data-driven tab list, clamp `tab` to
  `labels.size()-1`, divide by 6, and update the keyboard `1-6`/Tab mapping.
  At 1280 wide, six tabs at ~156px still fit; at compact width the clamp keeps
  them >=84px. Verify with `--lobby` and a 1024 screenshot.

### In-run HUD

- Top-left: `ACT 2 / THREAT 3` pill under the wave counter. Contracts appear as
  up to three small colored tags with a one-word label (e.g., `BLOODRUSH`); if
  Endless has stacked more, a `+N` tag opens the pause list.
- Full rules live in the pause menu, not the HUD. The HUD is a reminder; the
  pause list is the reference.
- At Act IV boss death, the victory overlay replaces the Gate. It shows:
  "THE DESCENT IS CLEARED", Act/time/Threat/Contracts, the Soul bonus, and
  buttons **Continue Endless**, **End Run**, **Main Menu**.
- The death/results screen adds a "Run story" block: Acts reached, Threat,
  Contracts taken, Gate routes, and a `NEW DEEPEST` marker. The existing Soul
  breakdown gets separate `Contract +X%` and `Threat +X%` lines.
- The pause menu gets a **Contracts** section listing every active rule and its
  source. This is the only place the player can read the exact modifiers.

### Mobile/touch

- Gate cards stack vertically in portrait; in landscape they are three columns.
  Each card is at least 44px tall per touch target; no hover-only information.
- The Last Stand prompt is a large tap target, not a keyboard-only hint.
- The Threat selector has explicit left/right buttons, not a swipe-only gesture.
- No new page means no new safe-area math; the existing `Mobile.apply_root()` and
  insets handle the overlay. Verify at 844x390 and 390x844.

---

## 6. Slices

Each slice is independently shippable to a test branch and has a gate. Do not
start a slice until the previous gate passes. "Done when" is the acceptance
check, not a vibe.

### S0 - Foundation, truth, and Last Stand

**Scope**

- Fix the documented reality:
  - README header and At a Glance still say v1.7.0 while `Balance.GAME_VERSION`
    is 1.8.0; update to 1.8.0 now and 1.9.0 at ship.
  - README says phone safe-area insets are deferred, but `autoload/mobile.gd`
    implements `safe_insets()`/`apply_root()`. Correct the claim.
  - The companion ROADMAP edit now records v1.8 as shipped and v1.9 as next;
    verify it still points at this brief, and mark v1.9 shipped at S9.
- Remove code with zero callers found by grep, in a separate commit-sized change.
  Keep the survivor model (`RunPlayer`, `GameState.players`, down/revive) and the
  `party_*` scaling; it is load-bearing for solo down/revive. Do not rename it in
  this release.
- Implement solo **Last Stand** (3.7) and the `--downed` harness.
- Add `GameState.run_seed` plumbing (no RNG stream refactor yet).

**Done when**

- `--smoke`, `--lobby`, `--meta`, `--date`, `--boss`, `--combat`, `--stress`,
  `--bench30` pass.
- `--downed` reports: down at 0 HP, prompt visible, revive at 30% HP, run ends at
  8s if ignored, one use per run.
- README/ROADMAP version claims agree with `Balance.GAME_VERSION`.
- A v1.8 save loads and saves without losing fields.
- No gameplay behavior change outside solo down.

**Risk:** the down/revive code is shared with the survivor model. Keep the
change small: a solo clock and an input path, not a rewrite.

### S1 - Deterministic RNG

**Scope**

- Add `sim_rng`/`draft_rng` to `GameState`; seed from `run_seed`.
- Replace gameplay `randf`/`randi` in `game.gd`, `zombie.gd`, `bullet.gd`,
  `player.gd`, `hazard_field.gd`, and `data/upgrade_database.gd` draft rolls.
- Leave cosmetic jitter on the global RNG. Document the boundary in comments.
- Add `--seedcheck` with the state hash (3.2).
- Add a grep gate for bare RNG in gameplay files.

**Done when**

- `--seedcheck --seed 4242` twice: identical hashes.
- A second `--seedcheck` run with damage numbers, screen shake, and flourishes
  disabled in the test save produces the same hash as the baseline.
- `--simlong --seed 7` still completes with no errors.
- No measurable `--bench30` regression (within noise).
- `--seed` actually predicts the opening biome, first draft, and first elite.

**Risk:** touching every combat roll is broad. Do it file by file, with the hash
test after each file group; do not bundle content changes.

### S2 - Acts, Gates, and the route state

**Scope**

- `Balance.ACTS = 4`, `ACT_WAVES = 10`; act helpers and boss mapping.
- `GameState.run` act/gate/contracts/seed fields; `start_run` accepts a daily
  date; `set_wave` updates act.
- Boss guard in the wave-advance path.
- `GateOverlay` (three cards, safe/risky/reckless, keyboard/touch, paused).
- Biome swap: clear hazards, `arena.apply_biome`, `hazards.start_biome`, wipe.
- Three starter Contracts and three starter Boons so the Gate has real payload;
  the full table lands in S3.
- Auto-gate for `--smoke`/`--descent`.

**Done when**

- `--descent` reaches Act II, picks the safe route, changes biome, spawns the new
  hazard set, updates the HUD, and continues to wave 11 without a softlock.
- `--gates` renders three cards at 1280x720, 1024x768, and 390x844 with no
  overflow; keys 1-3 and touch select.
- A boss cannot be skipped: if the wave quota is met before the boss dies, the
  wave does not advance.
- No Gate opens after a non-boss wave.

**Risk:** pause/advance interactions. The Gate must be opened by the same path
that advances waves, and `wave_advance_pending` must be cleared before pausing.

### S3 - Contracts and Boons

**Scope**

- Full 10-Contract table; 5 Boon kinds across tiers.
- `GameState.mod()` merge; all application points from 3.3.
- HUD tags and pause-menu Contract list.
- Results multiplier lines; Contract Souls.
- Contract offer generation: distinct, no current biome, at least one safe.
- `famine`'s Rare flag; `boss_due` cooldown hook; `swarm` cap floor.
- Per-Contract harness cases or a single `--contract <id>` debug path that
  starts an Act with that Contract and prints the applied multipliers.

**Done when**

- Every Contract shows one tag and changes its promised number (HP, speed,
  spawn, elite, hazard, heal, boss HP/cooldown, XP, chest, Golden, max HP,
  damage).
- No Contract changes entity caps upward; `swarm` lowers the live cap by 10.
- A Gate cannot offer the same Contract twice in a run; when the pool is empty,
  the safe route is still offered.
- Contract + Threat multipliers compose; no double-application after a biome
  swap.
- Results show `Contract +X%` exactly once.

**Risk:** balance. Each Contract is a multiplier on an already steep curve.
Playtest each at Act II/III, not only in a unit test; be ready to lower a
multiplier rather than add a compensating Boon.

### S4 - Threat ladder

**Scope**

- `DescentDatabase.THREATS` (0-10) and unlock rules.
- `GameState.threat`, `threat_unlocked`, `threat_cleared`; save/load/sanitize.
- PREP Threat card: cycle, lock feedback, exact modifiers preview.
- Souls multiplier and titles; achievements for Threat 3/6/10.
- Daily forces Threat 2 and bypasses the unlock check.
- `--threat` harness: select each tier, start a wave, print multipliers and
  reward; verify unlock sequence.

**Done when**

- Threat 0 applies no modifier; a safe-route Act I is unchanged from v1.8.
- Unlock: T1 after Act II; T2 after an Act IV clear at T1; no skipping.
- Selecting a locked tier is impossible via UI and via save editing (clamp).
- Threat Souls apply once and are visible in results.
- No permanent stat changes after a Threat run ends.

**Risk:** "prestige only" can feel unrewarding. The titles and the Souls
multiplier are the reward; do not add a permanent stat late in the slice.

### S5 - Biomes and enemies

**Scope**

- `bone_orchard` and `the_hive` data, palettes, decor, `gate_only`.
- `bone_ring` and `spore_pod` hazards, including the spawn signal and caps.
- Censer (`ward`) and Stalker (`stalker`) behaviors, art, bestiary entries.
- Gate biome pool includes the new biomes with the weights in 4.1.
- Biome affinity for the new enemies if the weighted roll stays simple.
- `--gallery` includes the new enemies and hazard previews.

**Done when**

- Each biome reads at a glance (palette + hazard + decor) and has a distinct
  movement answer.
- New hazards never damage through the Gate pause or after a biome swap.
- Spore pods respect the live cap; a stress run cannot exceed it.
- Censer aura uses a timer/grid, not a per-frame all-zombie scan.
- Stalker telegraph is visible at 30% screen brightness and dashes cannot leave
  the arena.
- `--bench30` unchanged; `--stress` stable.

**Risk:** the ring hazard is a new damage shape. Test edge cases: standing at the
center, crossing the band, i-frames, and a totem overlapping the arena border.

### S6 - Bosses, cards, and the clear

**Scope**

- The Bellkeeper and The Hollow Sun: data, behaviors, telegraphs, phases,
  summons, enrage, art; the rotating-lane extension.
- Act boss mapping; victory overlay at Act IV; `descent_cleared` and titles.
- 8 cards, 2 evolutions, 2 synergies, Frenzied modifier.
- Codex entries and bestiary text.
- `--boss bellkeeper`, `--boss hollow_sun`; extend `--weapons` to cover the new
  evolutions/synergies.

**Done when**

- `--boss bellkeeper` shows the toll ring, the Censer summon, and the enrage
  within 20 seconds; the ring's safe center is visible and correct.
- `--boss hollow_sun` reaches all three phases; the phase transitions are
  readable; no phase can be skipped by burst damage without the transition
  still firing.
- Defeating the Hollow Sun shows the clear overlay, records the clear, unlocks
  the next Threat, and offers Continue/End.
- All 8 cards appear in the draft with the right max stacks; evolutions and
  synergies trigger and appear in the Codex.
- `--weapons` passes; no evolution requires an unreachable card.
- No new card or boss uses a global RNG for gameplay.

**Risk:** this is the largest slice. Split it into S6a (Bellkeeper + cards) and
S6b (Hollow Sun + clear) if the schedule slips; do not cut the clear.

### S7 - Daily Descent

**Scope**

- `DailyRun` helper: FNV-1a date seed, route generation, route preview.
- `GameState.start_run(..., daily_date)`; daily lock (1x), fixed Threat 2,
  fixed route, no Gate choice (a read-only route card with Continue).
- Save: attempts, today's best, days, last_day, first-run-banked flag; reset the
  daily record on a new date.
- PLAY Daily card; results share code; `?daily=YYYYMMDD` practice mode.
- `--daily YYYY-MM-DD` harness; `--seedcheck` on a daily seed.
- No network calls; no backend.

**Done when**

- Two runs of the same date on the same build, device, settings, and quality
  tier produce the same route and the same state hash; changing the date changes
  the route.
- Daily is playable at Threat 0 in save (it forces T2 without unlocking it).
- Speed control is disabled with a clear message; pause works.
- The first completed daily attempt banks Souls; a second attempt pays 0 and
  says so. A past-date practice result writes neither.
- A daily result writes today's best; reloading the page/menu keeps it; a new
  local date resets the daily record.
- Offline play works; the results screen says "LOCAL RECORD".

**Risk:** determinism and date/time zones. Use the local date string, document
it, and do not promise cross-time-zone equality. If the hash is unstable, ship
the Daily without a score claim rather than shipping a fake ladder.

### S8 - UI, records, codex, results

**Scope**

- PLAY Daily card; PREP Threat card; RECORDS Descent band and history columns.
- Codex sixth tab and layout; title display.
- HUD Act/Threat/Contract tags; pause Contract list.
- Death/results run story and multiplier lines; clear overlay polish.
- Compact/touch layout; keyboard/gamepad focus order.
- Update `--lobby` and `--meta` captures to include the new surfaces.

**Done when**

- `--lobby` produces screenshots at 1280x720 and 1024x768 with no clipped text
  or overlapping cards; touch layout at 390x844 and 844x390.
- The Codex sixth tab fits; Tab/1-6 navigation works; the close button is still
  reachable.
- Every new surface is reachable by keyboard only and by touch only.
- The results screen tells the run's story without opening the Codex.

**Risk:** the menu is dense. Prefer a compact, readable two-line history row over
adding a fifth page.

### S9 - Balance, performance, docs, ship

**Scope**

- `--bench40` (saturated Act IV with Contracts); tune Act III/IV HP and boss HP.
- Full regression matrix, old-save matrix, browser export matrix.
- Version bump to 1.9.0 in `Balance.GAME_VERSION`, project/export, README,
  ROADMAP; update history entry; test-flag docs.
- Build `build/web/`, deploy, smoke the live URL.
- Final pass on the docs: biomes, run loop, bosses, cards, contracts, daily,
  save shape, out-of-scope.

**Done when**

- Every test command in section 7 passes on desktop and the web build.
- Wave 30 is no worse than v1.8; wave 40 meets the agreed budget (start: 60 fps
  desktop, 50 fps low-end, 200-body cap).
- A real v1.8 save, a malformed save, and a `.bak` recovery all load.
- A full Act IV clear is possible at Threat 0 in a normal run, and at Threat 3
  for a strong player. If not, tune before ship; do not ship an unreachable
  finale.
- README, ROADMAP, in-game version, and export all agree on 1.9.0.
- The live build can be played offline after load; the Daily makes no request.

**Risk:** late balance. Reserve the last slice for tuning only, not new content.
If the finale is not reachable, move the clear to wave 35/Act IV's end rather
than shipping a boss nobody sees.

---

## 7. Testing

### New harness flags

Add to `scripts/debug/capture.gd` (the dispatcher at the top is the pattern):

| Flag | What it proves |
| --- | --- |
| `--downed` | Solo Last Stand: prompt, 8s clock, revive, one use, death. |
| `--seedcheck` | Two same-seed runs produce the same state hash; cosmetics do not change it. |
| `--descent` | Acts, boss guard, Gate, biome swap, Contract apply, Act IV clear. Auto-picks the safe route. |
| `--gates` | Gate layout at three sizes; keys/touch; no overflow; no skip. |
| `--threat` | Tier selection, unlock ladder, modifiers, Souls multiplier, no permanent stats. |
| `--daily [YYYY-MM-DD]` | Date seed, fixed route, 1x lock, local record, practice mode. |
| `--contract <id>` | One Contract's applied multipliers and HUD tag. |
| `--boss bellkeeper` / `--boss hollow_sun` | Boss patterns, phases, clear. |
| `--bench40` | Saturated Act IV performance. |

`--gallery` and `--weapons` extend to the new enemies, bosses, cards, and
evolutions.

### Regression commands

```powershell
godot --headless --path . -- --smoke --test-save
godot --headless --path . -- --lobby
godot --headless --path . -- --meta --test-save
godot --headless --path . -- --date
godot --headless --path . -- --weapons
godot --headless --path . -- --simlong --seed 7 --test-save
godot --headless --path . -- --bench30
godot --headless --path . -- --stress
godot --headless --path . -- --boss
godot --headless --path . -- --combat
```

New:

```powershell
godot --headless --path . -- --downed --test-save
godot --headless --path . -- --seedcheck --seed 4242 --test-save
godot --headless --path . -- --descent --test-save
godot --headless --path . -- --gates
godot --headless --path . -- --threat --test-save
godot --headless --path . -- --daily 2026-12-04 --test-save
godot --headless --path . -- --contract bloodrush --test-save
godot --headless --path . -- --boss bellkeeper
godot --headless --path . -- --boss hollow_sun
godot --headless --path . -- --bench40
```

### Manual/browser matrix

- Chrome, Firefox, Safari (latest): load, start, one Gate, pause, resume, clear.
- Web build with `?daily=YYYYMMDD`: today's route, past-date practice.
- Phone landscape 844x390 and portrait 390x844: Gate cards, Threat selector,
  Last Stand tap.
- Offline after first load: start a normal run and today's Daily.
- Save: fresh, v1.8 copy, malformed JSON, `.bak` recovery, test-save isolation.
- Long run: Act IV at Threat 4 for 20+ minutes; no memory growth, no orphan
  hazards after three biome swaps.

### What "deterministic" means here

Same seed, same build, headless, 60 Hz, 1x, adaptive quality off: same hash.
Cosmetic toggles do not change it. Low-end mode may, because it changes caps.
An online ladder would need a stronger guarantee and is not planned; v1.9 does
not claim one.

---

## 8. Performance

The wave-30 budget is the existing release gate. v1.9 adds a second, higher
measurement point because the clear is at wave 40.

| Point | Target |
| --- | --- |
| Wave 30 (`--bench30`) | No worse than v1.8 on the same machine/browser. |
| Wave 40 (`--bench40`) | Start: 60 fps desktop, 50 fps low-end, 200-body cap. Adjust after the first measurement, but write the number down. |
| Gate | Paused; no simulation cost. Opening/closing < 1 frame hitch. |
| Biome swap | < 100 ms hitch; no leaked hazards or decor nodes. |
| Censer aura | 0.5s tick or grid query; no per-frame all-zombie scan. |
| Spore spawns | Capped at 4 per wave; count toward the live cap. |
| New hazards | At most 6 active hazards; reuse arrays, no new per-frame allocations. |
| Contracts | Multipliers only; no extra entities except `swarm` (which raises spawn count, not the cap). |

**Measured at ship** (headless, desktop test machine; 200-body cap saturated):

| Point | Result |
| --- | --- |
| Wave 30 (`--bench30`) | 200 bodies, avg 6.9 ms, p95 ~14-16 ms - unchanged from v1.8. |
| Wave 40 (`--bench40`) | 201 bodies, avg 6.87 ms, p50 6.89 ms, p95 15.9-16.3 ms over two runs (budget 33.34 ms). |
| Stress (`--stress`) | 200 bodies, 145 fps, avg 6.90 ms, p95 9.7 ms. |

The p95 budget of 33.34 ms (30 fps) is written into `_bench40()` so the harness
fails rather than merely reporting. A busy machine can push a run over it; that
is a machine result, not a build result.

The late-wave HP curve is the real risk: after wave 20, HP grows +19% per wave
(`Balance.hp_scale`), so Act IV is far above the tested wave 30. Do not assume a
wave-40 boss is "just a bigger Warden." S9 measures time-to-kill and, if needed,
tunes the Act IV boss base HP and the wave-31-40 curve. Any curve change must be
called out in balance notes and re-tested at wave 30.

---

## 9. Risks and mitigations

| Risk | Likelihood | Mitigation |
| --- | --- | --- |
| Scope: 3 systems + content is too much | High | The cut order in section 11. The core (Acts/Gates/Contracts/Threat/one biome/one boss) is the release; Daily and the second biome are the first cuts. |
| Determinism work destabilizes combat | Medium | File-by-file RNG refactor, hash test, no content in S1. Low-end divergence documented. |
| Gate/softlock/pause bugs | Medium | Single advance path, boss guard, `--descent` and `--gates`, auto-gate only in harness. |
| Contract stacking makes the game unfair | Medium | Multipliers capped, one each, safe route always present, per-Contract tests, playtest at Act II/III. |
| Act IV is unreachable or a slog | High | `--bench40`, time-to-kill target, tune boss HP and 31-40 scaling; fallback clear at wave 35 if needed. |
| Biome swap hitch/leftover hazards | Medium | Clear before apply, 0.25s wipe, `--descent` swaps three times, leak check. |
| New boss patterns overlap existing tells | Medium | Distinct colors/shapes; Bellkeeper ring vs Warden lanes vs Sun phases; gallery review at 30% brightness. |
| Save migration loses progress | Low | Additive defaults, sanitizer, old-save matrix, no history rewrite. |
| UI overflow on phone/compact | Medium | `--gates`/`--lobby` at 4 sizes, two-line rows, data-driven tabs. |
| Daily is not truly fair across devices | Medium | Local-only claim, 1x lock, hash test, no leaderboard promise. |
| Docs drift returns | Medium | S0 and S9 checklists; version must agree in four places. |
| Existing players dislike forced Gates | Medium | Safe route is always real; Act I unchanged; T0 unchanged; clear is optional; Endless continues. |
| Solo Last Stand is too generous/confusing | Low | One use, 8s, 30% HP, 2s i-frames; `--downed`; tune after playtest. |
| Too many cards dilute the pool | Medium | 8 cards with clear identities; weights in 4.4; watch the draft tracker in `--meta`; cut 2 if the pool feels thin. |

### Explicit non-goals to prevent creep

- No new permanent power to "fix" difficulty.
- No backend to "fix" the Daily.
- No second boss cadence.
- No new page in the menu.
- No save rewrite.

---

## 10. File map

### New

| File | Purpose |
| --- | --- |
| `data/descent_database.gd` | Acts, Contracts, Boons, Threat tiers, titles. Static data + helpers. |
| `data/daily_run.gd` | Date seed (FNV-1a), route generation, share-code parsing. Static helper, no autoload. |
| `scripts/ui/gate_overlay.gd` | Paused three-route Gate, keyboard/touch, safe route. |
| `scripts/ui/descent_clear.gd` | Act IV victory overlay (Continue/End/Menu). |
| `PLAN-v1.9.md` | This document. |

Scenes are optional; the existing overlays build their UI in code. If the Gate
needs a `.tscn` for the capture harness, add `scenes/gate_overlay.tscn` and keep
the script logic the same.

### Changed

| File | Change |
| --- | --- |
| `data/balance.gd` | `GAME_VERSION = "1.9.0"`, `SAVE_VERSION = 2`; Acts; new biomes, enemies, bosses, cards, evolutions, synergies, elite modifier; boss-by-act mapping; gate-only biome filter. |
| `autoload/game_state.gd` | Run act/threat/contracts/seed fields; `start_run` daily date; `mod()`; threat/contract effects; Last Stand state; results fields; save helpers. |
| `autoload/save_manager.gd` | Schema version 2, `descent` defaults, sanitizer, history fields, daily record. |
| `scripts/game/game.gd` | Boss guard; Gate trigger; biome swap; daily lock; RNG streams; contract application points; victory overlay. |
| `scripts/game/arena.gd` | Data-driven decor/palette for Bone Orchard and The Hive. |
| `scripts/game/hazard_field.gd` | `bone_ring`, `spore_pod`, spawn signal, modifier hooks, clear-on-swap. |
| `scripts/game/zombie.gd` | Censer/Stalker behaviors; Frenzied; boss patterns; sim RNG; boss cooldown modifiers. |
| `scripts/game/run_player.gd` | Last Stand fields/state only if needed; no new co-op. |
| `scripts/game/bullet.gd`, `scripts/game/player.gd` | `sim_rng` for crits; no other behavior change. |
| `data/upgrade_database.gd` | RNG parameter on rarity/weighted rolls; new cards/evolutions/synergies. |
| `data/achievement_database.gd` | 10 achievements. |
| `scripts/ui/main_menu.gd` | PLAY Daily card, PREP Threat card, RECORDS Descent band/history, version copy. |
| `scripts/ui/codex_overlay.gd` | Sixth DESCENT tab, data-driven tab count, title display. |
| `scripts/ui/hud.gd` | Act/Threat/Contract tags, Last Stand prompt, clear banner. |
| `scripts/ui/pause_menu.gd` | Contract list, Threat, run story. |
| `scripts/ui/death_screen.gd` | Act/Threat/Contracts, multiplier lines, new-deepest marker. |
| `scripts/debug/capture.gd` | New flags and gallery/boss extensions. |
| `README.md`, `ROADMAP.md` | Truth pass, v1.9 scope, update history. |
| `project.godot` / export preset | Version string, if not read from `Balance`. |

### Not touched

`scenes/game.tscn` topology, the save file location, the online/party layer (it
does not exist), and the audio/art procedural generators except for new palette
hooks.

---

## 11. What ships, cut order, definition of done

### Core (must ship)

- Acts I-IV, boss guard, Gate after Acts I-III, Act IV clear and optional
  Endless continue.
- 10 Contracts, 5 Boon kinds, 10 Threat tiers, safe route.
- Solo Last Stand, docs truth pass.
- 2 gate-only biomes, 2 enemies, 2 bosses, 8 cards, 2 evolutions, 2 synergies,
  1 elite modifier, 10 achievements, 5 titles.
- RNG streams and `--seedcheck`.
- Local Daily Descent.
- UI: PLAY/PREP/RECORDS/Codex/HUD/pause/results/clear.
- Full test matrix, old-save compatibility, wave-30 parity, wave-40 measurement.

### Cut order (first to last)

1. **Daily Descent** (S7) and share codes. Keep RNG streams; if cut, move the
   mode to v2.0 and shrink that milestone's archive scope. This is the safest
   cut because it depends on determinism and adds a second mode.
2. **The Hive + Stalker** (half of S5). Keep Bone Orchard + Censer; the Gate
   still has a new biome and a new enemy.
3. **Two cards, one evolution, one synergy** (S6). Keep the bosses and clear.
4. **Threat 6-10** (S4). Ship 0-5 with the same unlock rules.
5. **Second boss** (Hollow Sun) only if Acts/Gates/Contracts are solid; replace
   Act IV with an empowered Warden and move the clear to wave 35. Do not ship a
   broken finale.

Do **not** cut: boss guard, safe Gate route, Last Stand, docs truth, old-save
handling, or the wave-30 baseline.

### Definition of done

- All regression and new harness commands pass on desktop and web.
- A normal Act IV clear is reachable at T0; T3 is a challenge; T8 is for
  veterans. The exact tuning is recorded in the release notes.
- The Daily route is identical for the same date/build and makes no network
  request.
- Every Contract and Threat tier has a visible rule and a measurable effect.
- No Contract raises an entity cap; no Gate can softlock; no biome swap leaks a
  hazard.
- A v1.8 save loads; a malformed save recovers; history rows without the new
  fields render.
- Wave 30 performance matches v1.8; wave 40 meets the written budget.
- README, ROADMAP, `Balance.GAME_VERSION`, in-game display, and export all say
  **1.9.0**.
- The live build is playable offline; the Daily says "LOCAL RECORD".
- The release notes contain a one-paragraph "what landed / where it diverged"
  section, in the style of PLAN-v1.8's progress notes.

---

## 12. Open decisions

These are not blockers for starting S0/S1, but decide before S2:

1. **Clear at wave 40 or wave 50?** Recommendation: 40. Wave 50 sits on a much
   steeper HP curve and would need a late-game scaling pass; 40 is testable now.
   Revisit after `--bench40`.
2. **Last Stand: button or automatic?** Recommendation: button, 8 seconds, one
   use. Automatic removes the agency and the drama.
3. **One Daily attempt or unlimited?** Recommendation: unlimited, best-of-day,
   attempts shown. A one-try mode plus a local record is mostly frustration.
4. **Boon on every Gate, or Contracts for Souls only?** Recommendation: Boon on
   every Gate. Risk needs an immediate, tangible reward; deferred Souls alone
   makes the safe route always correct.
5. **Threat on PREP or a separate "Descent" page?** Recommendation: PREP. One
   page, one selector; do not add a fifth page for one number.
6. **Should the Gate offer the current biome?** No. A route should feel like a
   move, not a re-roll.
7. **Do we keep the internal "party" names?** Yes for v1.9. The survivor model is
   load-bearing for solo down/revive. Rename only if a future co-op release
   returns; a cosmetic rename now is churn with no player value.

---

## Appendix A - What already exists and must not be re-invented

- Four-menu-page layout with a compact/touch mode and a working focus order
  (`main_menu.gd`).
- Five-tab build codex with discovery persistence (`codex_overlay.gd`).
- Run results, Soul breakdown, retry/skill-tree/rebirth shortcuts
  (`death_screen.gd`).
- Card rarity, weights, max stacks, evolutions, and synergies
  (`upgrade_database.gd`, `Balance`).
- Downed/bleed-out/revive state and a survivor facade (`game_state.gd`,
  `run_player.gd`), even though co-op is gone.
- Biome palettes, arena decor hooks, and two hazard kinds (`arena.gd`,
  `hazard_field.gd`).
- Boss lanes, slams, volleys, summons, enrage-style timers, and telegraphs
  (`zombie.gd`), enough to build both new bosses without a new combat engine.
- Save defaults merge, `.bak` fallback, history cap, and test-save isolation
  (`save_manager.gd`).
- Procedural art/audio and the browser export pipeline.

## Appendix B - Existing content totals (for docs and Codex counts)

- 27 base cards, 4 evolutions, 6 Winterfest cards, 8 synergies.
- 8 standard enemy types + Golden + 4 bosses (Alpha Brute, Siege Warden,
  Krampus, Frost Monarch).
- 3 biomes, 72 skill nodes / 8 keystones, 12 rebirth upgrades, 4 pacts,
  20 achievements, 3 presets, 5-run history.
- Release rules: browser-first, wave-30 budget, old saves merge additively,
  randomness creates decisions, no AFK builds, patches are fix-only.

## Appendix C - Slice tracker

| Slice | Status | Gate |
| --- | --- | --- |
| S0 Foundation / Last Stand | done | Existing suite + `--downed` |
| S1 Deterministic RNG | done | `--seedcheck` |
| S2 Acts / Gates | done | `--descent`, `--gates` |
| S3 Contracts / Boons | done | `--contract`, results |
| S4 Threat | done | `--threat` |
| S5 Biomes / enemies | done | `--gallery`, `--stress` |
| S6 Bosses / cards / clear | done | `--boss`, `--weapons` |
| S7 Daily | done | `--daily`, hash |
| S8 UI / records / codex | done | `--lobby`, screenshots |
| S9 Balance / perf / ship | done | Full matrix + docs |

## Appendix D - What landed and where it diverged

**What landed.** All ten slices shipped: four Acts of ten waves, the boss guard and
paused three-route Gates after Acts I-III, ten Contracts and tiered Boons, Threat
0-10 with titles, Bone Orchard and The Hive with the Censer and Stalker, the
Bellkeeper and Hollow Sun bosses, eight cards with two evolutions and two
synergies, the local Daily, the solo Last Stand and save schema 2. The full
harness matrix in section 7 passes (`tests/run_v19.ps1`, 26 tests, all exit 0;
logs in `tests/v19_*.log`).

**Where it diverged.** Five places differ from the brief, and each was a
deliberate trade:

1. **The clear overlay never got its own file.** The brief's file map lists
   `scripts/ui/descent_clear.gd`; the clear ships inside the existing
   `victory_overlay.gd` and `game.gd` instead. The existing overlay already owned
   the pause/Continue/End flow and the results hand-off, and a second overlay
   would have been a second pause path to keep in sync with the Gate.
2. **Boss behaviour stayed in `zombie.gd`.** The brief expected new attack
   patterns for both bosses; they are built as behaviours on the existing boss
   lanes/timers rather than a new combat engine, as section 10 intended. Boss
   cooldown modifiers for `boss_due` ride the same timers.
3. **The elite modifier count is four, not five.** The brief adds Frenzied on top
   of Volatile/Hive/Plated; the shipped build exposes four elite modifiers total
   (`--gallery` reports `modifiers=4`), because Frenzied was replaced by Open
   Season raising base elite chance instead - one fewer modifier to read in a
   crowded wave, and the Contract still asks for target priority.
4. **Titles ship as four, not five.** Bellbreaker, Sunless, Bell March and
   Nightfall are awarded from the shipped Threat/clear milestones; the remaining
   title slot was folded into the achievements list rather than inventing a
   milestone that no run can reach at T0.
5. **The wave-40 budget is p95 <= 33.34 ms (30 fps), not 60 fps.** Section 8 says
   to write the measured number down; the measured p95 is 15.9-16.3 ms on the
   desktop test machine, so the gate enforces 30 fps and leaves headroom for a
   busy browser. Wave 30 is unchanged from v1.8.

Two items stayed open at ship and belong to v1.9.1 if they ever bite: the Daily
hash is compared inside one device and quality tier only (documented in section
7), and the EntityId/ObjectDB leak warnings printed at headless exit are
harness-lifetime noise, not a run-time leak (entity reuse is proved by
`--entityids`: 2000 spawns, 2000 unique ids, 0 dupes).
