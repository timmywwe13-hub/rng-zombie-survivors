# RNG Zombie Survivors - Roadmap

**Roadmap revision:** 25 (2026-12-27)
**Current release:** v2.5.1 - The Arsenal
**Next milestone:** v2.6 - Mastery & Polish
**After that:** none scheduled
**Network:** offline-first. Solo play, saves and every non-online feature work with the network off. An optional Supabase layer adds the global Daily/Descent ladder, cloud save backup/restore and two-player Party Co-op, with an optional relay for filtered networks. No accounts, passwords, telemetry or paid services; online is best-effort and never gates local progress.
**Status:** living document. The current release is fact; the forward milestones are ideas and plans, not dated promises.

This is revision 25 of the roadmap document, not a game release. Revision 17 removed the old shipped-version history and kept only the current baseline and the forward-looking version ideas. Revision 18 recorded the v2.4 Blood Moon decisions locked before slice 1 (window, rewards, rule timing) and the slice 0 version-truth repair. Revision 19 records the Blood Moon rule decision (cut) after the slice 2 content playtests, plus the slice 2 content and slice 4 season records that landed. Revision 20 records the v2.4.1 patch: the Blood Moon bosses (Sanguine Stag, Mire Sovereign) now render in gameplay, and `--entityids` fails if any `Balance.ZOMBIE_TYPES` key has no atlas variant. Revision 21 records the v2.4.2 playtest patch: Censer counter text, forced-rarity draft leaks, Shrieker pack calls, Codex bestiary pagination and text overflow, the event hub's forced biome and the Winterfest record line. Revision 22 records the v2.4.3 patch: the Blood Moon moon icon crescent is a valid simple polygon again, `--codex` asserts it, and the suite fails on any polygon triangulation error. Revision 23 records the v2.4.4 patch: the RECORDS Descent band cards share one row again, and `--lobby` asserts it. Revision 24 records the v2.5 The Arsenal milestone: three evolutions, two pacts, Endless Cursed Contracts, the balance pass, verification and docs. Revision 25 records the v2.5.1 patch: Absolute Zero boss chill stacks expire after the 3-second window again, and `--arsenal` asserts it.

> **Latest check (2026-12-27):** v2.5.0 is merged to `main` at `c1658a5` and live on both game domains and the guide site. The v2.5.1 Absolute Zero boss chill patch is on its own branch pending merge; the game domains and guide site are redeployed from `main` after merge. A separate unmerged branch, `deepai-code/alpine-lobby-redesign` (commit `70e498f`), carries the **Lobby 2.0: Alpine Outpost at Night** redesign on top of v2.3.1 without a version bump.

> **Version truth (v2.5.1):** `Balance.GAME_VERSION`, `project.godot`, the in-game display, README, GAME-GUIDE, site and this roadmap all read **2.5.1**. `--meta` asserts the version strings agree so drift is a test failure, not a surprise.

### Revision 25 - v2.5.1 Absolute Zero boss chill fix (2026-12-27)

A post-merge review of PR #7 found that Absolute Zero's boss chill stacks never lapsed. In `scripts/game/zombie.gd`, `apply_cold()` incremented `chill_stacks` in its boss branch and returned without setting `chill_timer`, and `_tick_status()` only clears `chill_stacks` when `chill_timer` expires. Cold hits spread across an entire boss fight therefore accumulated until they triggered the 35% deep-chill slow (`ABSOLUTE_ZERO_BOSS_SLOW`), instead of requiring 4 cold hits within the 3-second window (`ABSOLUTE_ZERO_CHILL_STACKS` / `ABSOLUTE_ZERO_CHILL_WINDOW`) as designed.

- **Fix:** the boss branch of `apply_cold()` now sets `chill_timer = Balance.ABSOLUTE_ZERO_CHILL_WINDOW` like the normal-zombie branch, so `_tick_status()` clears the boss's stacks when the window lapses. The 4-hits-in-window deep-chill slow is unchanged.
- **Regression guard:** `--arsenal` does 3 boss hits, lets the chill window lapse, and asserts one more hit does not trigger the deep-chill slow (`slow_amount` stays below `ABSOLUTE_ZERO_BOSS_SLOW`); it then asserts 4 hits inside the window still trigger it. The new assertion failed (`boss_chill_window_not_reset_0.35`) before the fix and passes after.
- **Verification:** `--arsenal`, `--smoke`, `--meta` (version truth), `--codex`, `--lobby` and the quick suite pass.
- **Scope:** patch only; no new content, no balance changes, no change to wave pacing, boss rotation, draft pool or offline behavior.

### Revision 24 - v2.5 The Arsenal (2026-12-27)

The full v2.5 scope landed on branch `v2.5-the-arsenal`; nothing was cut.

**Evolutions (3, all shipped):**

- **Absolute Zero** (Frost Rounds x3 + Cryo Nova x2): 4 cold hits within 3 seconds freeze a non-boss zombie for 1.4 seconds (no move, no attack); frozen zombies take +25% damage and shatter on death for 75% of the last hit in a 120 radius, up to 6 targets, with an 8-shatter-per-frame cap. Bosses instead take a 35% slow for 1.5 seconds. Also +1 cryo and +8% slow. The freeze is a distinct payoff, not "more slow".
- **Carpet Bomb** (Explosive Rounds x3 + Cluster Payload x2): every depth-0 explosion scatters 4 delayed bomblets (0.12 second stagger, 45% radius, 28% damage, 85% offset), capped at 10 waiting bomblets; depth-1 blasts still respect `EXPLOSION_MAX_TARGETS`. Also +0.5 explosion power and +1 cluster. One blast cannot clear a wave.
- **Breach Volley** (AP Rounds x3 + Sunder Rounds x2): each shot becomes 3 bolts in a 5-degree fan at 52% damage, +1 pierce, 85% range and 95% speed. Hits mark the target (+15% damage taken for 2 seconds) and break its shield arc for 2.5 seconds. Also +1 pierce and +1 sunder. Railgun keeps its long-line identity (both can be owned and stack).

**Pacts (2, both shipped):**

- **RECKLESS**: +60% damage, +20% fire rate; -40% max HP, -30% healing (heals and regen floored at 20% of normal).
- **HARVESTER**: +6% Soul drop chance, +1 Soul per drop; -20% damage, -15% max HP. The drop bonus is additive on the pickup roll and value, so it does not double-dip with Soulbound, TYCOON, MIDAS TOUCH or event multipliers; in co-op the drop roll uses the killer's stats.

**Endless Cursed Contracts (shipped):**

- Offered at Gates on waves 50, 60, 70, ... (never 40 or 41-49), opt-in with the toggle defaulting to DECLINE, one active per run (a new one replaces the old), stacking with the normal route Contract. The Daily never offers one.
- Five contracts (Blood Price, Iron Veil, Swarmfall, Hunger, Ember Storm) with depths 1-3 (wave 50/60/70+), depth capped at 3, Cursed Souls bonus 20-55% on the end-of-run multiplier.
- Wave-50+ act bosses open a Gate instead of a second clear. Co-op: the host previews and chooses; the guest sees a read-only preview and the host's choice is mirrored.
- Save: additive `cursed_depth` (default 0) and `descent.cursed_seen` (default `[]`); run history records `cursed_depth` and `cursed_id`. Schema stays version 2.
- UI: RECORDS gains a sixth band card (CURSED DEPTH); HUD and death screen show the active contract; death screen adds a Cursed Souls row and a Shatter damage source; Profile discovery adds a CURSED DEPTH row; Codex EVOLUTIONS is a paged grid (3x2 wide, 1x3 narrow) for 9 evolutions; Codex DESCENT adds a CURSED CONTRACTS strip.

**Balance pass:** `--weapons` was cleaned up so the audit measures the synthetic build (stationary unkillable dummy ring, no auto-pick stat replacement, no chest drafts or spawns, fixed RNG seed and cooldown per phase, base bullet speed, Hot Load x3 for the Railgun phase). Flag-only evolution deltas on the same build (two runs, reproducible within ~1%): FROST_BASE 742 dps -> ABSOLUTE_ZERO 879 (+18%); EXPLOSIVE_BASE 2134 -> CARPET_BOMB 2109 (neutral in the ring, where the base blast already saturates the 10-target cap; the bomblets pay off in denser hordes and the card's +0.5 explosion power and +1 cluster are on top); AP_BASE 708 -> BREACH_VOLLEY 931 (+31%); RAILGUN 834 (+18%). Breach Volley's first pass at 52% per bolt measured +80% and was tuned down to 38% so it does not dominate. No existing card, evolution, pact, boss or biome number was changed. `--simlong --seed 7`, `--boss`, `--arsenal`, `--endless` and the co-op gates pass.

**Verification:** `--meta` (version truth), `--codex`, `--migration`, `--lobby`, `--gates`, `--descent`, `--endless`, `--arsenal`, `--weapons`, `--simlong`, `--boss`, `--season`, `--eventmoon`, `--smoke`, `coop_endless` and the quick suite pass; online Descent submission is untouched (no protocol or snapshot codec changes).

**Cuts:** none.

### Revision 18 - v2.4 decisions locked (2026-12-23)

Conner's go-ahead on the roadmap recommendations closes the v2.4 open decisions before slice 1:

1. **Blood Moon window:** **October 1 - October 31 local time**, the mirror of Winterfest's December 1 - January 6. Boundaries tested: September 30 (off), October 1 (on), October 31 (on), November 1 (off).
2. **Rewards:** **Souls + badge + one title**; no permanent stats. No reward grants power, and the badge/title are cosmetic and local.
3. **Blood Moon rule:** decided **after the slice 2 content playtests**. Default is to **cut it** if there is no clear, readable twist. The decision is recorded in this roadmap (revision 19) once the playtests are in; the rule is event-scoped data, never a generic run-modifier system.

Also locked for the milestone: the FPS bar is **60+ FPS** on the roadmap's reference cases (browser wave 30 at 2x, wave 40, 200-enemy stress), measured against the v2.3.1 baseline; any drop below 60 FPS blocks the milestone. Targeted balance changes are in scope: tune the new Blood Moon content and make small number-level adjustments to existing content where warranted, with every change and its reason listed in the release notes.

### Revision 19 - Blood Moon rule cut; slice 2 content and season records (2026-12-23)

The slice 2 content playtests are in (`--eventmoon`, `--boss`, and bot runs on an October date in Crimson Mire). The Blood Moon rule is **cut** (cut path item 1):

- The event already has a clear identity without a rule: Crimson Mire's bone rings and red wash, the Sanguine Stag's telegraphed antler lanes plus runner packs, the Mire Sovereign's player-centred blood ring, fan volley and stalker summons, six event cards, blood gifts, the six-step track and the badge + title.
- Every candidate rule either duplicated a mechanic already in the event (extra gifts, extra bone rings) or stacked a hidden modifier on top of Contracts/Threat (enemy speed, elite chance, Soul gain), which the milestone's own guardrail forbids. No candidate read clearly in one line before a run.
- The rule stays out of the registry (`rule: {}`); the event-scoped rule hook remains data-only for a later season, and no generic run-modifier system was built.

Also recorded in revision 19:

- **Slice 2 content shipped:** Crimson Mire, Sanguine Stag, Mire Sovereign, six Blood Moon cards, blood gifts, the event track, Codex tab content and the `--eventmoon` / `--boss` harness coverage.
- **Slice 4 season records shipped:** the event hub shows the player's local record (track or badge + title, best wave, cards collected); the profile gains a SEASONS section with badge/title + track, best run and Codex completion per season; old saves backfill the new season keys without touching Winterfest progress or old badges.
- **Balance changes:** the new content's numbers are listed in the v2.4 release notes / PR; no existing card, boss or biome numbers were changed.

### Revision 20 - v2.4.1 Blood Moon boss render fix (2026-12-23)

The v2.4.0 build shipped the two Blood Moon bosses invisible in gameplay: `autoload/art_cache.gd` did not list `sanguine_stag` or `mire_sovereign` in `ZOMBIE_VARIANTS`, so `Art.zombie_region()` returned an empty rect and `zombie.gd:_draw()` returned before drawing the body, HP bar and telegraphs. The Codex was unaffected because it draws through `EntityArt.zombie_shape` directly.

- **Fix:** both types are now baked into the zombie atlas (`ZOMBIE_VARIANTS`), using the existing `stag` and `sovereign` shapes in `EntityArt`.
- **Regression guard:** `--entityids` asserts every key in `Balance.ZOMBIE_TYPES` has a variant in `Art.ZOMBIE_VARIANTS` and a non-empty atlas region.
- **Verification:** `--boss` captures both bosses (`tests/17_boss_sanguine_stag.png`, `tests/18_boss_mire_sovereign.png`); `--smoke`, `--boss`, `--eventmoon`, `--season`, `--entityids`, `--meta`, `--codex`, `--lobby` and the quick suite pass.
- **Scope:** patch only; no new content, no balance changes, no change to wave pacing, boss rotation or draft pool. The pre-existing Censer data/runtime mismatch is untouched.

### Revision 23 - v2.4.4 RECORDS layout fix (2026-12-26)

A live browser screenshot of the RECORDS pane showed the five Descent band cards (Deepest Act, Descent Clears, Top Threat, Daily Best, Contracts) cascading diagonally down the pane instead of sitting in one row, pushing Recent Runs and Biome Bests off the bottom. `_draw_records_body()` advanced `y` by 58 inside the loop that draws the five cards, so each card stepped down and right by one card width.

- **Fix:** `_records_band_rects(x, avail, y)` computes the five rects on one row; the draw loop reads them and `y` advances once after the loop, so Recent Runs and Biome Bests return to their intended positions. The empty-history path also called `_draw_biome_bests()` at a hard-coded `y = 320`, overlapping the "Finish a run and it lands here." panel; it now starts below the panel (`ry + 54 + 18`).
- **Regression guard:** `--lobby` asserts the five band rects share the same `y`, do not overlap and stay inside the content column; `tests/01p_2_records.png` is recaptured with the fixed layout.
- **Verification:** `--lobby`, `--meta` (version truth), `--smoke` and the quick suite pass; a browser pass on the exported build shows the band on one row with Recent Runs and all six Biome Bests visible.
- **Scope:** patch only; no new content, no balance changes.

### Revision 22 - v2.4.3 Blood Moon icon fix (2026-12-26)

The v2.4.2 deploy verification found the Blood Moon `moon` icon missing from the Blood Moon Blessing card: `UiKit.draw_icon("moon")` built the crescent from the right halves of the outer circle and an offset inner ellipse, whose arc reached x = 1.14r (outside the outer circle). The polygon crossed itself, Godot logged `Invalid polygon data, triangulation failed` and skipped it, leaving only the faint halo.

- **Fix:** `UiKit.moon_polygon()` builds the crescent from the outer circle's left arc and the inner circle's left arc between the two intersection points, a simple polygon with positive area inside the outer radius.
- **Regression guard:** `--codex` asserts the moon polygon has no self-intersections, a positive area and stays inside the outer radius (`MOON_POLY ... crossings=0`), and captures `tests/16c_codex_bloodmoon.png`; `tests/run_suite.ps1` marks any test whose output contains `triangulation failed` as `POLYGON_ERROR`.
- **Playtest verification:** the quick suite passes (39/39), a 31-case bot sweep across seeds, dates, pacts, Threats, start waves and biomes reports `PLAYTEST_OK` on every case, and a browser pass on the exported build shows the crescent on the Blood Moon Blessing card with no `triangulation failed` logs.
- **Scope:** patch only; no new content, no balance changes.

### Revision 21 - v2.4.2 playtest fixes (2026-12-25)

A full playtest of v2.4.1 (quick suite, 31 bot sweeps across seeds/dates/pacts/threats/start waves/biomes, and a browser pass on the live web build) found and fixed:

- **Censer counter text:** the bestiary now describes the runtime (7 damage pulses in a 240 ring, 20 on death) instead of the unimplemented "smoke hardens the horde".
- **Forced-rarity draft leak:** `eligible_ids()` takes a `max_rarity`; `make_offer()`, co-op guest drafts and Head Start pass the forced rarity, so a Free Rare Card Boon or Famine's promise can no longer roll an Epic-only event card during a live season. This was the intermittent `--boons` failure.
- **Shrieker pack calls:** `pack_call` carries the caller's pack type, so a Shrieker alive during the Bellkeeper fight no longer spawns censers (or stalkers during the Mire Sovereign).
- **Codex layout:** the bestiary paginates 3 rows (12 cards) at a time with UP/DOWN and a page indicator, so every counter note fits inside its card; the compact card layout fits small screens; evolution flavor and event card value text wrap inside their cards.
- **Event hub ENTER:** `_start_run()` no longer clears the forced biome set by `_on_event_start()`, so ENTER FROSTFALL / ENTER CRIMSON MIRE starts in the season's biome; `--eventmenu` asserts it and joins the quick suite.
- **Winterfest record line:** seasons without a track show their collection state instead of "TRACK 0/0".
- **Scope:** patch only; no new content, no balance changes.

---

## What the game is now (v2.5.1 baseline)

| Area | Current state |
| --- | --- |
| **Platforms** | Web (primary), desktop from the same Godot project, touch/mobile layout |
| **Run loop** | Four Acts x 10 waves. Bosses at 10/20/30/40; Gates after Acts I-III; clear at 40; optional Endless at 41+. From wave 50 every 10th wave ends in a Gate that offers an opt-in Cursed Contract. Solo Last Stand on the first lethal hit; co-op uses downed / bleed-out / partner revive and a party wipe ends the run. |
| **Arena** | 9200 x 9200 units (doubled from 4600 for two-player co-op) |
| **Draft content** | 56 draft entries: 27 base cards, 8 Descent cards, 9 evolutions (4 base-line + 2 Descent + 3 Arsenal), 6 Winterfest cards, 6 Blood Moon cards; 10 synergies |
| **Enemies** | 10 standard enemies (Walker, Runner, Tank, Bulwark, Spitter, Burrower, Exploder, Shrieker, Censer, Stalker) plus the Golden Zombie; 8 bosses (Alpha Brute, Siege Warden, Krampus, Frost Monarch, Sanguine Stag, Mire Sovereign, Bellkeeper, Hollow Sun); 4 elite modifiers (Volatile, Hive, Plated, Frenzied) |
| **Biomes** | Frostline, Ash Yard, Bone Orchard and The Hive in normal/Gate runs; Frostfall Village during Winterfest; Crimson Mire during Blood Moon |
| **Meta** | 140-node, 5-branch skill tree (Offense, Defense, Utility, Chaos, Descent; 1,000+ ranks; 12 keystones); 12 rebirth upgrades; 6 pacts (Berserker, Windrunner, Soulbound, Bulwark, Reckless, Harvester); 3 build presets |
| **Season** | One data-driven season registry (`data/seasonal.gd`), one season active at a time on local time: Winterfest (December 1 - January 6) and Blood Moon (October 1 - October 31). Each has its own biome, two bosses, six cards, gifts, Codex tab and local records; Blood Moon adds a six-step event track, badge and title. No event rule (cut in revision 19). |
| **Descent** | 10 Contracts, 5 Cursed Contracts (Endless, waves 50/60/70+, depths 1-3, one active per run), Threat 0-10, 4 titles (Bellbreaker, Sunless, Bell March, Nightfall), Boons, 3-route Gates, local UTC date-seeded Daily at Threat 2 and a local Daily archive |
| **Lobby** | Four-pane Survivor Lobby; PLAY carries ONLINE LADDER and PARTY CO-OP cards; RECORDS carries LIVING GAME (backup, codes, archive) and a six-card Descent band (CURSED DEPTH added); seven Codex tabs (SYNERGIES, EVOLUTIONS, BESTIARY, WINTERFEST, BLOOD MOON, AWARDS, DESCENT). The unmerged Lobby 2.0 branch redesigns this presentation. |
| **Save** | JSON schema 2, defaults merge, `.bak` fallback, corrupt-file preservation, `--test-save` isolation; old saves upgrade additively; checksummed `rz-save` export/import; additive online identity block; `cursed_depth` (default 0) and `descent.cursed_seen` (default `[]`) added in 2.5.0 |
| **Online (optional)** | Supabase: global TODAY'S DAILY and ALL-TIME DESCENT boards, automatic best-only run submission, device-key identity and editable display name, cloud save backup/restore with checksum validation, RLS-locked tables reached through SECURITY DEFINER RPCs |
| **Party Co-op** | Two players over Supabase Realtime rooms via a 5-character code; host-authoritative 12 Hz snapshots, shared XP and clock, per-player card drafts (20 s auto-pick), partner targeting/revives, party HUD with link latency, 20 s mid-run reconnect grace, relay + HTTPS long-poll fallback; Endless Cursed Contracts are host-chosen and mirrored to the guest |
| **Performance** | 200-enemy cap (110 low-end), 400-bullet cap (160 low-end), pooled entities, spatial grid, adaptive quality, low-end 30 Hz mode; wave-40 bench and guest snapshot budget; skill-tree screen caches geometry/text |
| **Achievements** | 30 across COMBAT (7), BUILD (5), SURVIVAL (9) and DISCOVERY (9); zero power rewards |

The Act rotation is **Alpha Brute** at wave 10, **Siege Warden** at 20, **Bellkeeper** at 30 and **Hollow Sun** at 40. Winterfest keeps Krampus/Frost Monarch in the first two Acts and shares the Bellkeeper/Hollow Sun finale; Blood Moon puts the Sanguine Stag and Mire Sovereign in the first two Acts and shares the same finale. In Endless, bosses cycle `boss, warden, bellkeeper`; Hollow Sun does not repeat.

### Basics the next versions inherit

- The save schema stays additive: unknown keys are preserved and missing keys merge from defaults. New online/co-op fields are sanitized on load and fall back rather than crashing.
- `--seed` is reproducible: gameplay uses `sim_rng`, cards/Gates/Boons use `draft_rng`, cosmetics use the global RNG.
- The normal simulation ticks at 60 Hz; low-end mode ticks at 30 Hz and has different entity caps.
- The survivor model (`GameState.players`, `RunPlayer`) is load-bearing in both modes: solo Last Stand uses one local survivor, and Party Co-op keeps one authoritative survivor per player with its own build, pact, stats, HP and revive state over shared run state.
- `GameState.run` is the single source of truth for wave, quota and kills; the HUD reads it every refresh.
- The Daily, the day streak, the "past date" check and the Daily archive all read one UTC clock (`DailyRun.today()`).
- Online and co-op networking are inert in solo play and headless tests unless a dedicated gate flag is used. Online submission is fired only after the local run result is written; it never blocks the results screen or changes offline progress.
- Co-op is host-authoritative: the host simulates the world and streams snapshots; the guest sends movement input and picks; pacts, builds and drafts are per-survivor. Relay transport is a byte pipe plus an in-memory same-relay shortcut; the protocol stays unchanged.

---

## North star

1. **Every run should produce a story.** A build, a near miss, a boss mistake, a lucky chest, or a co-op partner pulled back from the brink.
2. **Randomness should create decisions, not excuses.** The draft is random; positioning and pick order are yours.
3. **Readability is part of balance.** If the player cannot tell what is happening, the mechanic is not finished.
4. **The browser is a first-class platform.** Wave 30 on 2x speed has to stay playable, and a school-network co-op link has to stay playable too.
5. **Old saves are a promise.** New fields merge in; progress is never silently deleted.
6. **A patch is a repair, not a surprise.** Stability first, content later.
7. **Offline is the floor; online is optional.** Solo play, saves and every non-online feature work with the network off. Online features may enrich the game, but they never gate local progress and their failures are never fatal to a run.

---

## Forward roadmap

### Dependency order

```text
v2.5.1 (current: offline core + optional ladder/cloud + Party Co-op + relay + The Arsenal)
   |
   +--> v2.4  Blood Moon        [SHIPPED 2.4.x] reusable season framework + second event
   |        |
   |        +-- season framework in seasonal.gd --> candidate home for later seasons
   |
   +--> v2.5  The Arsenal       [SHIPPED 2.5.0, patched 2.5.1] evolutions, pacts, Cursed Contracts
   |        |
   |        +-- Cursed Contracts --> the Endless ladder v2.6 badges measure
   |
   +--> v2.6  Mastery & Polish  remapping, layered audio, zero-power badges
            |
            +-- remapping, layered audio, badges --> the "finished" pass
```

**Hard dependencies** (a milestone cannot start without them):

| Milestone | Needs first | Why |
| --- | --- | --- |
| v2.4 | Nothing unshipped | Seasons are independent of build content and polish. |
| v2.5 | Current 5-branch tree (shipped) | New pacts and evolutions are tuned against the current tree. |
| v2.6 | v2.5's Cursed Contracts | Endless depth badges need a deep ladder to be earned on; remapping and audio do not block on it, but the final polish pass stays last. |

**v2.4 has no hard dependency.** It can ship before v2.5, after it, or between v2.5 and v2.6; it is listed in the diagram for reading order, not build order.

**Soft dependencies** (nice to have, not blocking): v2.4's Blood Moon records reusing the local save/export shape and (optionally, without a new board) the online status line; v2.5's new pacts and evolutions working in Party Co-op as per-survivor choices; v2.6's remapping covering both solo and co-op input, with touch layout unaffected.

### Per-milestone ship gate

| Question | Pass condition |
| --- | --- |
| **Did it keep the promise?** | The milestone's *Player promise* sentence is true of the shipped build. |
| **What got cut?** | Every cut is listed in the release note, not silently dropped. |
| **Is the next milestone unblocked?** | Its hard dependencies above are met. |
| **Did the plan change?** | Any change to this document is recorded as a new revision. |
| **Is the offline promise intact?** | Solo boot, a run, the Daily, save/load, Codex and the milestone's new content all work with the network off; DevTools shows no required runtime request. |
| **Is the online contract intact?** | If the milestone touches online: only the public publishable key ships in the client, tables stay behind RLS and RPCs, online failures are readable and non-blocking, and old saves still load offline. |
| **Is the version truth aligned?** | `Balance.GAME_VERSION`, `project.godot`, in-game display, README, GAME-GUIDE, site and this roadmap agree. |

---

## v2.4 - Blood Moon

**Status:** in progress on branch `v2.4-blood-moon`: slices 0-4 landed, slice 5 verification/docs pending. **Offline-first.** No hard dependency on another unshipped milestone; it can ship before or after v2.5 / v2.6.
**Goal:** prove seasons are a reusable system, not a Winterfest one-off, by shipping a second event on a data-driven season framework rather than a code fork.

**Player promise:** "There is another time of year to come back to, and it works exactly like Winterfest does."

### Scope

| Feature | Minimum version | Conditional rule |
| --- | --- | --- |
| **Season framework** | Reusable window, palette, biome, boss, cards, rewards, Codex tab and season registry in `seasonal.gd` / event data. | One season active at a time; outside the window the content is hidden, not deleted. Winterfest is not rewritten if that risks its progress. |
| **Blood Moon** | **Crimson Mire** biome, **2 bosses**, **6 cards**, its own Codex tab. | Reuses the Bone Orchard palette and language. |
| **Blood Moon rule (event-scoped)** | One visible rule packaged with the event data and previewed before the run. | **Cut (revision 19):** no clear, readable twist; the event ships as biome + bosses + cards + Codex. The data hook stays empty (`rule: {}`). |
| **Season records** | Badge, countdown, best run per season, Codex completion; local only. | No FOMO penalty; old badges remain. Online play stays optional and unchanged; no new leaderboard. |

**Why Blood Moon:** the autumn event reuses Bone Orchard, which already ships with bones decor and ring hazards - cheaper than a wholly new art direction. (An earlier spring "The Bloom" idea reusing The Hive is parked.)

### Slices

| Slice | Work | Done when |
| --- | --- | --- |
| 0. Release hygiene + re-baseline | Align the version strings and docs (`Balance.GAME_VERSION`, `project.godot`, README, GAME-GUIDE, site, roadmap); read what actually shipped in v2.3.1; lock the season date window. | Version truth agrees; the window is written here before any content is authored. |
| 1. Season framework | Window data, active-season resolver, palette/biome/boss/card hooks, leak tests. | `--date` proves on/off boundaries for Winterfest and Blood Moon; no event content appears outside its window. |
| 2. Blood Moon content | Crimson Mire, 2 bosses, 6 cards, gifts, event track, Codex tab. | A player can enter, meet both bosses, collect cards and finish the track without a dead end. |
| 3. Blood Moon rule | Event-scoped rule data, preview, application, Records line. | The rule applies once while the season is active, is visible before the run, and has no effect outside the window. |
| 4. Season records | Badge, countdown, best run, completion, save backfill. | Old saves load; Winterfest progress is untouched. |
| 5. Verification/docs | `--date` matrix, old saves, offline, Codex, 200-body performance, co-op/online smoke, README/ROADMAP/GAME-GUIDE/version. | Winterfest still works; Blood Moon works; co-op and online paths are unaffected; the version agrees everywhere. |

### Acceptance

- The new season activates and deactivates on the documented local dates, with no leak into normal runs or the other season.
- Every season feature works with the network off; there is no online-only event path, login or download step.
- Winterfest works exactly as before; its cards, bosses and gifts are not rewritten. Refactoring it behind the shared framework is allowed only if parity is asserted by the harness.
- Both Blood Moon bosses are reachable in a normal event run and have readable counters.
- The event track is completable without a no-life grind; no reward grants permanent power.
- A v2.3.1 or older save loads; season flags backfill; old badges remain.
- The season framework is data-driven enough that a third event is a data pack, not a code fork.
- Version strings agree and the co-op/online gates still pass.

### Cut path

**Never cut item 0.**

| Order | Cut | Cost of cutting |
| --- | --- | --- |
| 0 | **Never cut:** season date/leak tests; Winterfest working exactly as before. | A leak breaks normal runs; a Winterfest regression breaks a promise. |
| 1 | Blood Moon rule | The event still ships as a complete biome + bosses + cards + Codex; the rule is flavour. |
| 2 | Blood Moon's second boss | One boss is a complete event; two is a luxury. |
| 3 | Two of the six Blood Moon cards | Six is the Winterfest standard; four still reads as an event. |
| 4 | Season records | Badges and best-run tracking can follow in v2.4.x. |

### Out of scope

- More than one new seasonal event (Blood Moon only; no second event).
- New skill nodes, pacts or evolutions (v2.5 territory) and input/audio/badge work (v2.6 territory).
- The generic offline run-modifier system and Local Echo Ghosts (both parked).
- Live-service seasons, battle passes, paid cosmetics or a seasonal leaderboard.
- Accounts, cloud saves, event downloads or a login gate; the event works offline.
- Rewriting Winterfest into the new framework if that risks its progress.

### Open decisions (closed in revision 18)

1. **Blood Moon window?** **Locked (revision 18):** October 1 - October 31 local time, the mirror of Winterfest's December 1 - January 6. Test September 30 (off) / October 1 (on) / October 31 (on) / November 1 (off).
2. **Rewards: Souls, titles, or cosmetics?** **Locked (revision 18):** Souls + badge + one title; no permanent stats. No reward grants power.
3. **Does Blood Moon need a rule at all?** **Decided (revision 19): cut.** After the slice 2 content playtests there was no clear, readable twist that did not duplicate an existing mechanic or stack a hidden modifier with Contracts/Threat. The event ships as biome + bosses + cards + Codex; the event-scoped rule hook stays data-only and empty. Do not revive the parked generic modifier system.

### Risks

- **Season bleed:** event content appearing in normal runs is the most likely bug. Test every boundary and every entry point.
- **Content cost:** a boss + six cards + biome art is a full milestone on its own.
- **Old progress:** Winterfest saves are a promise. Backfill, never rewrite.
- **FOMO:** if a player misses the window, the Codex should still show what they missed without punishing them. Do not promise a Season Vault early; it is parked.
- **No online fallback:** if the season fails to activate locally, there is no server-side switch. Test the date resolver and both boundaries on a clean profile, not only with `--date`.
- **Scope creep:** the event rule must stay event-scoped. Do not turn it into a generic run-modifier system during implementation.

---

## v2.5 - The Arsenal

**Status:** shipped in 2.5.0 (revision 24). **Offline-first.** Depends on the current 5-branch tree (shipped) and nothing else unshipped; independent of v2.4 Blood Moon.
**Goal:** give finished builds somewhere to go - three more evolutions to chase, two more pacts that change how a run is played, and an Endless ladder that keeps paying past the Descent's clear.

**Player promise:** "There are builds I have not tried yet, pacts I want to master, and a reason to keep going past wave 40."

### Scope

| Feature | Minimum version | Conditional rule |
| --- | --- | --- |
| **Absolute Zero** (evolution) | A new cold-themed evolution built on the existing Frost Rounds / Cryo Nova line. | Must be a distinct payoff, not "more slow". Freeze or shatter or chain-chill. |
| **Carpet Bomb** (evolution) | A new explosion/saturation evolution built on Explosive Rounds / Cluster Payload. | Must not let one blast clear a wave; respect `EXPLOSION_MAX_TARGETS`. |
| **Breach Volley** (evolution) | A new piercing/armour-break evolution built on AP Rounds / Sunder Rounds. | Must not obsolete Railgun. Distinct identity or it does not ship. |
| **Reckless** (pact) | A damage-for-durability pact. | The Offense tree node `o11` keeps "Glass Cannon"; the pact is **RECKLESS**. Re-audit the name against the current 140 tree nodes, 47 draft entries, 30 achievements, 4 pacts and 4 titles before writing text. |
| **Harvester** (pact) | A soul/drop-focused pact with a real cost. | Must not double-dip with Soulbound, TYCOON, MIDAS TOUCH or event reward multipliers. |
| **Endless Milestones** | **Cursed Contracts every 10 waves past wave 40** (50, 60, 70 ...). | Each is opt-in at its Gate; a Cursed Contract stacks with a normal Contract and is visibly different. Escalation must be bounded so Endless stays winnable but never free. Works in solo and Party Co-op: the host previews and chooses; both survivors see the same offer. |

### Slices

| Slice | Work | Done when |
| --- | --- | --- |
| 0. Re-baseline | Read v2.4's "what landed / where it diverged" if it shipped first; survey existing evolutions and pacts; re-confirm the Reckless/Harvester names are free across current content. | Every item here names its prerequisite cards or nodes. |
| 1. Evolutions | Three card definitions, prerequisites, effects, draft eligibility, Codex entries, art. | Each evolution is reachable in a real run and measurably distinct from its base line. |
| 2. Pacts | Two pact definitions, costs and bonuses, preview in the next-run briefing, save handling, per-survivor selection in co-op. | Each pact forces a real trade; one pact active per survivor. |
| 3. Endless Milestones | Cursed Contract data, Gate integration past 40, escalation curve, Records markers, host-choice sync in co-op. | A run past 40 meets a Cursed Contract every 10 waves, can decline it, and the record shows how deep it went. |
| 4. Balance | `--weapons` spread, `--simlong`, boss runs per build, co-op smoke. | No new evolution or pact is dominant; no AFK build; co-op drafts/snapshots stay stable with the new content. |
| 5. Verification/docs | Codex, Codex tabs, saves, README/ROADMAP/GAME-GUIDE, version, online Descent submission unaffected. | Old saves load; Codex counts agree; the version agrees everywhere. |

### Acceptance

- Three evolutions and two pacts exist with unique, readable identities; none duplicates an existing one.
- Cursed Contracts begin at wave 50, not 41, so the Descent clear stays clean.
- A Cursed Contract is always opt-in and always previewed; in co-op the host's choice is mirrored to the guest.
- New evolutions and pacts work per-survivor in Party Co-op without desyncing the host's authoritative run.
- Old saves load; Codex entries for new content backfill as undiscovered; no new save field breaks the additive schema.
- No new content breaks the wave-30 or wave-40 performance budget or the snapshot payload budget.

### Out of scope

- New biomes, new seasons, new enemies or new skill branches.
- Changing the Descent itself (waves 1-40).
- New leaderboards, accounts, matchmaking or other online features.
- Any required network step; all new content works in solo offline play.

### Cut path

| Order | Cut | Cost of cutting |
| --- | --- | --- |
| 0 | **Never cut:** the evolution balance pass. | An unbalanced evolution ships a dominant one. |
| 1 | Harvester pact | Two pacts is nice; one well-tuned pact is enough. |
| 2 | One evolution (the one closest to an existing line) | Two new evolutions still read as an Arsenal. |
| 3 | Cursed Contracts past wave 60 | The ladder can start at 50 and extend later. |
| 4 | Endless Milestones entirely | The evolutions and pacts are the milestone; the Endless depth badge in v2.6 is cut with it. |

### Risks

- **Redundancy:** three evolutions that are all "more damage in a cone" are a wasted milestone. Each one needs a sentence a player could repeat.
- **Endless power spiral:** Cursed Contracts that stack unboundedly will either be free or impossible. Cap the escalation curve and test at wave 60+.
- **Name collisions:** audit every new name against all 140 tree nodes, 47 draft entries, 30 achievements, 4 pacts and 4 titles before writing text. The pact button in `rebirth_menu.gd` renders the name in a half-width grid cell, so prefer one word.
- **Co-op drift:** per-survivor upgrades and host-chosen Cursed Contracts must flow through the existing draft/event/snapshot plumbing; a solo-only implementation is not shippable.

---

## v2.6 - Mastery & Polish

**Status:** planned. **Offline-first.** Final planned milestone. Depends on v2.5's Cursed Contracts only for the Endless-depth badge; everything else is independent.
**Goal:** make the game fully controllable, make its audio respond to what is happening, and give long-term players something to be proud of that is not power.

**Player promise:** "I can play it my way with any controller, the music knows when it matters, and my hardest clears are recognised."

### Scope

| Feature | Minimum version | Conditional rule |
| --- | --- | --- |
| **Full keyboard/gamepad remapping** | Every action rebindable (move, draft 1-3, reroll, banish, heal skip, XP skip, Last Stand, pause, speed). Conflict detection, reset to default. | Persisted in the save; must not break the existing fixed bindings on first load. Touch layout is unaffected. In co-op each client uses its own local bindings; only actions travel over the link. |
| **Dynamic layered audio intensity** | Music layers in and out for bosses and Last Stand. | No new required audio files if possible; must not regress the Web audio unlock or loop guard. |
| **Zero-power Mastery badges and titles** | **Threat 10 per Pact**, **no-Evolution clears**, **7-day Daily streak**, **co-op Act IV clears**, plus Cursed depth if v2.5 shipped. | Badges grant NO power, ever. They are cosmetic and permanent, and survive rebirth. Co-op badges are earned locally on a real co-op clear and never require the ladder. |

### Slices

| Slice | Work | Done when |
| --- | --- | --- |
| 0. Re-baseline | Read v2.5's "what landed / where it diverged"; align version strings if any drift remains; list every current input action. | The action list is complete and version truth still agrees. |
| 1. Input remapping | Action map, rebinding UI, conflict handling, persistence, safe defaults, co-op input regression. | Every action rebinds, survives a restart, resets on demand, and co-op movement/drafts still work. |
| 2. Layered audio | Layer data, mix cues for bosses and Last Stand, loop safety, Web unlock test. | Intensity changes are audible in a run and never stall the soundtrack. |
| 3. Mastery badges | Badge definitions, criteria checks, titles, profile grid, save backfill, zero-power assertion. | Every badge is earnable, displays with its own tier state, and grants nothing. |
| 4. Verification/docs | `--lobby`, `--profile`, `--boss`, co-op/online smoke, save load, README/ROADMAP/GAME-GUIDE/version. | Access settings stay cosmetic; old saves load; co-op/online gates pass; the version agrees everywhere. |

### Acceptance

- Every gameplay action can be rebound, persisted and reset; default bindings still work on a clean profile and touch layout is unchanged.
- Audio intensity rises and falls for bosses and Last Stand without breaking the loop guard or Web audio unlock.
- Every Mastery badge is provably zero-power: `compute_stats()` is identical with or without every badge earned.
- A Threat 10 clear per Pact, a no-Evolution clear, a 7-day streak and a co-op Act IV clear can each be earned and displayed; Cursed-depth badge appears only if v2.5 shipped Cursed Contracts.
- No badge requires a network call, leaderboard position or account.

### Out of scope

- Any online leaderboard, sharing or account-bound titles; Mastery stays local to the profile.
- Any badge that changes a stat or unlocks power.
- New cards, bosses, biomes, seasons, pacts or skill nodes.
- Any required network feature.

### Cut path

| Order | Cut | Cost of cutting |
| --- | --- | --- |
| 0 | **Never cut:** the zero-power assertion on badges; safe default bindings. | Losing either breaks the access contract or the first launch. |
| 1 | Layered audio intensity | The most regress-prone item (Web audio broke before). |
| 2 | Extra badge criteria beyond the headline set | Threat 10 per pact, no-Evolution clears, 7-day streak and co-op clear are the headline set. |
| 3 | Gamepad remapping (keyboard only) | Keyboard remapping is the larger audience on Web. |
| 4 | Mastery badges entirely | Remapping and audio are the "polish"; badges are the reward. |

### Risks

- **Remapping regressions:** a bad default map can make the game unplayable on first launch. Always ship safe defaults and test a clean profile; check co-op still sends actions correctly.
- **Audio loops:** Web audio has regressed before. Any change here must re-run the `--audio` gate.
- **Badge power creep:** "cosmetic" badges are the easiest place to leak power. Assert on `compute_stats()` in the harness, as access settings already do.
- **Co-op badge proof:** co-op clear criteria must be checked against the host's authoritative result, not trusted from the guest's UI, without changing the offline save promise.

---

## Standing rules

### Release naming and patch policy

- **Milestone release** (v2.4, v2.5, v2.6): one new system or identity pass, its polish and its verification run.
- **Patch release** (v2.4.x, v2.5.x, v2.6.x): repairs only, never a new milestone.
- A patch may change numbers only when the change fixes a run-breaking problem or a clear dominant strategy; it must not invalidate an active run.
- A version number is never reused. Dates are omitted; a release ships when its gate passes.

**Allowed in a patch:**

1. Crashes, save loss and progression blockers.
2. Performance regressions at wave 20+, in the skill-tree screen, or in co-op's frame/snapshot budget.
3. Seasonal-window bugs, especially wrong dates or leaks outside the event.
4. Text, layout and control-hint fixes.
5. Small balance corrections that do not invalidate a run in progress.
6. Documentation and version-string corrections.
7. Online and co-op reliability fixes: reconnect, relay/poll fallback, ladder submission/display, cloud backup/restore validation, draft/revive/speed sync, without adding new content.

**Not allowed in a patch:**

- New cards, enemies, bosses, biomes, evolutions, synergies or skill nodes.
- A new pact, achievement group, preset slot, profile section, online board, season or co-op player slot.
- A change to the boss rotation or draft pool.
- A save-schema rewrite that cannot merge with an old save.
- A new online feature or required network step; security fixes to RPCs/RLS must still preserve offline play and old-client tolerance.

**Patch checklist:**

- Reproduce the bug on a `--test-save` profile.
- Fix the smallest cause, not the whole system.
- Run `--smoke`, the relevant manual path and a save load; for online/co-op bugs run the relevant `online` / `coop` / `coop_relay` / `coop_lag` gate.
- Add or update the version string in **every** required place: `Balance.GAME_VERSION`, `project.godot`, README, GAME-GUIDE, site and roadmap. Confirm the in-game display reads the right number.
- Confirm the patch did not change wave pacing, boss rotation, draft pool or offline behavior.

### Release gates

| Gate | Check | Expected |
| --- | --- | --- |
| **Loop** | A full run can start, draft, fight, die and reach the results screen; Party Co-op can host, join, draft, revive and end cleanly. | No dead ends in solo or co-op. |
| **Fairness** | No AFK build is optimal; no single card trivialises a boss; co-op is a shared challenge, not one player carrying a passive guest. | Boss runs with each pact remain tense. |
| **Performance** | Wave 30, wave 40 and the 200-zombie stress test are no worse than the baseline; co-op holds its snapshot budget and low-end mode still runs. | Same hardware, same settings. |
| **Readability** | New enemies and effects are identifiable within two seconds, with cues other than colour. | Play a crowded wave, not a test scene. |
| **Saves** | Old save + `.bak` fallback + defaults merge + corrupt-file preservation are tested. | Progress kept; never delete progress to fix a config bug. |
| **Platforms** | Web export boots from a local HTTP server; touch layout works; desktop input works. | One device per input class. |
| **Offline** | With the network off, solo boot, a run, Daily, Codex and save/load all work; DevTools shows no required request. | Local play never waits on a server. |
| **Online / Co-op** | When touched: ladder, cloud save, co-op direct, relay WebSocket and HTTPS long-poll fallback, plus lag/reconnect gates pass or degrade with a readable message. | Online failure never destroys local progress or the run. |
| **Security** | Only the public publishable key ships in the client; tables stay RLS-locked behind RPCs; no secret in logs or repo. | No client-side service-role key. |
| **Docs** | README, GAME-GUIDE, roadmap, site, `Balance.GAME_VERSION`, `project.godot` and the in-game version display agree. | No stale version or plan text. |
| **Scope** | One system, one polish pass, one verification run. | Small, testable slices. |

A patch uses the same gates at a smaller scale: loop, saves, platforms, docs, version truth and the specific bug. It does not need a new fairness study unless the fix changes balance. An online/co-op patch runs the relevant live or two-process gate; if the live backend is unavailable, the offline fallback behavior must still be demonstrated.

### Performance budget

| Resource | Normal | Low-end |
| --- | --- | --- |
| Live zombies | 200 | 110 |
| Player bullets | 400 | 160 |
| Simulation tick | 60 Hz | 30 Hz |
| Draw cull | 1000 units | 880 units |
| XP gem cull | 1500 units | 1100 units |
| Spatial grid | 140-unit cells | 140-unit cells |

- Pooling covers zombies, bullets, gems, Souls and damage numbers.
- Damage-number popups are throttled per frame and can be disabled.
- Adaptive quality may reduce effects density, but it must never change wave pacing, enemy HP or damage.
- New content has to fit this budget. Measure with `--bench30`, `--bench40` and `--stress` before promising it.
- The browser at wave 30 on 2x is the reference case, not an afterthought.
- Co-op host snapshot encoding must stay inside the frame budget and the Realtime channel payload limit; snapshots stream at 12 Hz and must not allocate per frame in the codec. The 9200 x 9200 arena still uses the same entity caps; the guest must stay responsive on the HTTPS long-poll path.
- Skill-tree screen geometry/text caching is part of the budget; `--treeperf` guards it against per-frame rebuild regressions.

### Save compatibility

- Save schema is versioned; currently version 2 (`Balance.SAVE_VERSION`). New fields bump this or merge additively; either way, an old save must load.
- New fields are merged with defaults, never assumed present. Unknown keys survive; malformed nested blocks (online, descent, archive, history) are sanitized back to defaults rather than trusted.
- The previous successful save is kept as `.bak`; a malformed main file falls back to it and the damaged file is preserved as `.corrupt`.
- `--test-save` is for isolated testing and must never touch the real save.
- Rebirth may reset run progression, but it must not reset unlocks, career records, event discoveries, achievements, pacts, presets, online identity or settings.
- `rz-save` export/import and cloud restore both preview/validate version + checksum, keep a `.bak` before replacing, and make a corrupt or tampered import a no-op. Online failures never touch the local save.
- Online identity (`online.device_key`) is additive and sanitized; an invalid key is dropped and re-minted on first use. It is a bearer token: never log it or expose it on a leaderboard.
- If a migration cannot be made safe, the update waits.

**Save additions:**

| Milestone | Field group | Default | Notes |
| --- | --- | --- | --- |
| v2.4 (shipped) | `blood_moon` / season block | `{}` | Event runs, gifts, bosses defeated, collection claimed; mirrors the Winterfest block. Local only. |
| v2.5 (shipped) | `cursed_depth` | `0` | Deepest Cursed Contract wave taken, for records and the v2.6 Endless badge. Sanitized to 0 when malformed. |
| v2.5 (shipped) | `descent.cursed_seen` | `[]` | Cursed Contract ids offered so far; unknown ids are filtered. |
| v2.6 (planned) | `bindings` | defaults | Input map; a missing or invalid entry falls back to the default binding. |
| v2.6 (planned) | `mastery` | `[]` | Earned badge ids. Zero power: never read by `compute_stats()`. |

**Schema version:** bump `Balance.SAVE_VERSION` only when a field cannot be merged additively. A bump requires a migration test on a real older save and export/import plus cloud backup remain the recovery paths if a migration goes wrong.

### Test harness

All commands run from the project root. Add `--test-save` to anything that could touch real progress.

| Command or URL | What it proves | Expected |
| --- | --- | --- |
| `--smoke` / `--smokedeath` | Parse, boot, full loop and lethal-hit results | `SMOKE_OK` / `SMOKEDEATH_OK` |
| `--lobby` | Main-menu panes, settings, records and cosmetic access switches | `LOBBY_OK`; `compute_stats()` unchanged by access settings. |
| `--meta` / `--profile` / `--achievements` | Meta screens, save fields, profile, badge and achievement gates | `META_OK`, profile and achievement verdicts. |
| `--codex` / `--weapons` | Codex tabs; weapon and evolution spread | Codex renders; no dominant weapon. |
| `--descent` / `--gates` / `--contract` / `--threat` / `--daily` / `--boons` / `--downed` | Descent rules, one system each | Each rule provable in isolation. |
| `--endless` | Endless Cursed Contracts: wave-50 preview and opt-in, depth scaling, replacement, cap, save round-trip, results/history, wave-50 boss Gate, guest handlers | `ENDLESS_OK`; `ENDLESS_RESULT fail=[]`. |
| `--arsenal` | v2.5 mechanics: Absolute Zero freeze/shatter, Carpet Bomb bomblets, Breach Volley bolts and shield break, RECKLESS and HARVESTER stat and drop checks | `ARSENAL_OK`; `ARSENAL_RESULT fail=[]`. |
| `tests/coop_endless_gate.ps1` / `coop_endless` | Two-process co-op Cursed Contract sync through the local relay (`--coop-endless`) | `COOP_ENDLESS_OK`; guest sees the preview and the mirrored curse. |
| `--tree` / `--treeperf` | 140-node budget, frozen legacy costs, bulk-buy exactness, old-rank preservation, effect hooks, tree screen build/FPS | `TREE_OK`; no per-frame rebuild regression. |
| `--living` | Living Game overlay: backup/import, Challenge Codes, Daily archive | Overlay renders and round-trips. |
| `--online` | Live Supabase gate: identity, score submit/best-only/rank, past-Daily rejection, cloud backup + restore, ONLINE panel (network required) | Live backend verdict; skips/degrades cleanly when offline. |
| `tests/coop_lobby.ps1`, `tests/coop_gate.ps1` | Two-process lobby + run + host-quit delivery (`--coop-lobby-gate`, `--coop-gate`, `--coop-quit`); `coop` suite entry | Host/guest enter arena, snapshots/mirrors/drafts/speed sync, guest told on host quit. |
| `tests/coop_relay_gate.ps1` / `coop_relay` | Local relay, WebSocket phase and `BLOCK_WS=1` HTTPS long-poll fallback phase, plus local shortcut | `COOP_RELAY_OK ws+poll`, `localDelivered` rises. |
| `tests/coop_lag_gate.ps1` / `coop_lag` | Slow/stalling proxy with WebSockets refused; reconnect grace keeps guest's run alive | `COOP_LAG_OK` / guest survives without death screen. |
| `--seedcheck` | Same-seed draft determinism | Identical offers for one seed. |
| `--date 2026-11-30` / `2026-12-01` / `2027-01-06` / `2027-01-07` | Winterfest boundaries | off / on / on / off |
| `--eventfest` / `--no-event` | Seasonal state forced on or off | Deterministic regardless of date. |
| `--simlong --seed <n>` | Long-run balance | No AFK build. |
| `--bench30` or `?bench30=1` / `--bench40` / `--stress` | Wave-30 browser, saturated wave-40 and 200-enemy performance | Within budget vs baseline. |
| `--audio` | Soundtrack stream, bus, peak and loop wrap | Loops without stalling. |
| `--migration` / `--saveaudit` / `--dayclock` | Old-save migration, save audit and UTC Daily clock | Additive upgrade; no lost fields. |
| `--playtest` + `--playtest-*` | AI bot plays whole runs through real input, retries and start-wave checks | `PLAYTEST_OK` |
| `--test-save` | Save isolation | Real save untouched. |
| `powershell -File tests\run_suite.ps1` | Full headless suite (quick set; `-Long yes` adds long sim/playtests) | `SUITE: N/N OK`, exit 0. |

**Harnesses the future milestones will need** (not built yet):

| Milestone | New harness | Proves |
| --- | --- | --- |
| v2.4 | `--season` (extend `--date` matrix) | Both seasons activate on their dates, no leak into normal runs or each other, Winterfest parity unchanged. |
| v2.5 | `--endless` (built) | Cursed Contracts appear every 10 waves past 40, are opt-in and previewed, and host choice syncs in co-op. |
| v2.6 | `--input` | Every action rebinds, persists, resets and keeps safe defaults; co-op input smoke still passes. |
| v2.6 | `--mastery` (or extend `--profile`) | Every badge is earnable, backfilled where provable, and provably zero-power on `compute_stats()`. |

---

## Parked ideas (not scheduled)

These ideas are **not** in the committed v2.4 - v2.6 sequence. Reviving one requires a new roadmap revision with its own dependency check and cut path; do not quietly reintroduce it inside another milestone.

- **Local Echo Ghosts** — the path-recording pace marker deferred earlier. Online ladders, cloud saves and Party Co-op already carry the "alive" role. Revive only if it stays cheap, visual-only, and proven fun.
- **Generic offline run modifiers** — Blood Moon uses an event-scoped rule instead; there is no global run-modifier framework.
- **The Bloom** — a spring event reusing The Hive. Candidate third season only after Blood Moon proves the season framework.
- **Season Vault** — replaying missed seasonal content. Candidate later if seasons feel punishing; not promised.
- **3+ player co-op, matchmaking, friends lists, host migration** — each is a protocol/server/product change, not a patch. Two-player host-authoritative co-op stays the limit for now.
- **Accounts, passwords, cross-device identity** — device keys are the identity model. No account system is planned.
- **Lobby 2.0 follow-up** — the Alpine Outpost at Night redesign lives on its unmerged branch for now; promotion into a release is not scheduled until it is merged and versioned.
- **One-handed mobile layout / deeper phone polish** — safe-area insets exist in `autoload/mobile.gd`; a dedicated one-handed layout is not scheduled.
- **Localization, PvP, paid cosmetics, battle passes, telemetry** — out of scope for the current roadmap.
- **Full deterministic replay** — a developer tool, not a player-facing feature.

---

## Open questions

1. **How much online maintenance is enough?** The online layer (ladder, cloud save, co-op rooms, relay) is shipped and valuable, but it is not the identity of solo play. Recommendation: online gets fix-lane work unless a future milestone explicitly owns it.
2. **How do we prevent version/doc drift?** Right now the version constants and docs disagree. Recommendation: close the drift as v2.4 slice 0, add a single release checklist/assertion, and treat any future mismatch as a release blocker.
3. **Should Party Co-op get exclusive content or only shared content?** Recommendation: v2.4/v2.5 content works in co-op (per-survivor pacts/evolutions, host-synced event rules), and v2.6 may add co-op Mastery badges, but no co-op-only cards, bosses or modes until co-op has had a full stability cycle.
4. **Blood Moon: window and rule?** Recommendation: October 1 - October 31 local time, mirroring Winterfest; Souls + badge + one title; event-scoped rule decided after the content slice playtests and cut if it is noisy.
5. **Is a generic run-modifier system worth reviving?** Recommendation: no. Seasonal twists can be event-scoped data; a global modifier layer multiplies save, UI and stacking complexity for little gain.
6. **Are Local Echo Ghosts worth another attempt?** Recommendation: leave parked unless a cheap offline ghost clearly beats the current ladder/cloud/co-op offering. A full deterministic replay remains a dev tool.
7. **How much season is too much?** One event at a time, 6-8 weeks at most. The moment seasons become a live-service calendar or a paid pass, the offline-first promise is at risk. Seasons must never require a login or download.
8. **Are three more evolutions enough — or too many?** Answered in v2.5: all three shipped (Absolute Zero, Carpet Bomb, Breach Volley), each with a one-sentence identity, and the draft pool is now 56 entries (27 base, 8 Descent, 9 evolutions, 6 Winterfest, 6 Blood Moon). `--weapons` shows each new evolution within a narrow band over its base line and none dominant; the Codex EVOLUTIONS tab pages the 9 cards.
9. **Should `rz-save` export and cloud backup strip or redact `online.device_key`?** The device key is a bearer token for submissions and cloud restore. The current export contains the save document; a shared export could hand over the device identity. Recommendation for the next maintenance pass: review the export/import contract and decide whether the key stays, is re-minted on import, or is excluded from shared text. Document the answer either way.
10. **Is host leaving ending the co-op run acceptable long-term?** Host migration is parked. Recommendation: keep the current honest "host quit ends the run" behavior for now and only revisit if co-op retention justifies the protocol work.

---

## Related documents

- [README.md](README.md) - the full game manual and current systems reference.
- [GAME-GUIDE.txt](GAME-GUIDE.txt) - the plain-text overview of the whole game as shipped.
- [relay/README.md](relay/README.md) - co-op relay setup, deployment options and HTTPS long-poll fallback.
- [supabase/README.md](supabase/README.md) - online backend schema, setup and live checks.
- This roadmap is the forward plan for v2.4 - v2.6; write each milestone brief at the start of its milestone so it can inherit what the previous release actually landed.
- Each brief should open by copying its roadmap section, closing every *Open decision* that blocks slice 1, and restating its *Cut path* unchanged. The cut path is agreed before the work starts, not negotiated when it overruns.

Dates are intentionally omitted. A milestone ships when it is readable, stable and fun, not when a calendar says so.
