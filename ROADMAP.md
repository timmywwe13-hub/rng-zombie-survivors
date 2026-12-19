# RNG Zombie Survivors - Roadmap

**Roadmap revision:** 14 (2026-12-18)
**Current release:** v2.1.0 - Deep Constellation
**Next milestone:** v2.1.5 - Blood Moon (Echo ghosts from v2.0 remain deferred)
**After that:** v2.2 - The Arsenal, then v2.3 - Mastery & Polish
**Network:** offline-only. No accounts, backend, cloud saves, leaderboards or telemetry.
**Status:** living document. Shipped versions are facts; future milestones are plans, not dated promises.

This is revision 14 of the roadmap document, not a game release. Named game releases use milestone versions such as v1.8.0, v1.9.0 and v2.0.0; small follow-up updates use patch numbers such as v1.9.1 and v2.0.1.

Revision 11 marked v1.9 shipped. Revision 12 set the v2.x plan. **Revision 13 tightens it**: it adds the rules below, a dependency order, a per-milestone ship gate, and a cut path for every milestone, so the plan survives contact with real work. **Revision 14 records v2.1 (Deep Constellation) as shipped**: the tree is now 5 branches / 140 nodes / 1,006 ranks with bulk buy and branch navigation, and the legacy 72 nodes are provably frozen (ranks, parents and costs asserted by `--tree`).

### How to read this document

| Section | Answers |
| --- | --- |
| **Release naming and patch policy** | What counts as a milestone vs a patch. |
| **Where the game is now** | What v1.9.1 actually ships, verified against code. |
| **North star** | The six rules every milestone is measured against. |
| **Release train** | Every version, its state and its primary gate. |
| **Shipped milestones** | v1.0 - v1.9, as built. |
| **v2.0 - v2.3** | The plan: scope, slices, acceptance, cuts, risks. |
| **Patch lane, gates, budgets** | The standing rules for any release. |
| **Version history, open questions** | The record and the undecided. |

### The five planning rules

1. **One milestone, one headline.** If a milestone needs two sentences to
   explain, it is two milestones. Revision 13 applied this rule to the old
   "Second Season & Deep Constellation" and split it into v2.1 (tree) and
   v2.1.5 (season).
2. **Every milestone has a cut path.** Written before the work starts, not
   discovered when it overruns. See each section's *Cut path*.
3. **No milestone depends on an undecided design.** An open decision that
   blocks the first slice must be closed before the milestone starts.
4. **Content follows systems.** A new branch, evolution or pact is only worth
   building once the system it plugs into exists and is measured.
5. **The plan is a promise about order, not dates.** Milestones ship when
   their gate passes.

**Revision 13 sets the v2.x plan** as a committed four-milestone sequence:

| Release | Theme | One-line scope |
| --- | --- | --- |
| **v2.0** | Living Game (offline) | Save export/import, Challenge Codes, Daily Archive, Local Echo Ghosts, optional offline run modifiers. |
| **v2.1** | Deep Constellation | Skill tree 3 → 5 branches (~140 nodes, 1,000+ ranks), bulk buy, branch navigation. |
| **v2.1.5** | Blood Moon | Reusable season framework + a second event: Crimson Mire, 2 bosses, 6 cards. Independent of v2.1. |
| **v2.2** | The Arsenal | Three new Weapon Evolutions, two new Pacts, Endless Milestones (Cursed Contracts). |
| **v2.3** | Mastery & Polish | Full input remapping, layered audio intensity, zero-power Mastery badges and titles. |

The target environment (iboss-filtered networks) blocks online features. Every v2.x milestone is **offline by design**; no accounts, backend, cloud saves, leaderboards or telemetry.

**Planning intent:** this is the roadmap the project follows. Future milestone ideas are folded into the latest version rather than tracked as a separate wishlist; when a milestone ships, its section moves to *Shipped milestones* and the next one is promoted.

### Dependency order

Each milestone is buildable on its own, but they are sequenced so later work
inherits proven systems rather than inventing them twice:

```text
v1.9.1 (shipped)
   |
   +--> v2.0  Living Game        save export/import, codes, archive, echo, modifiers
   |        |
   |        +-- "optional offline run modifiers"  --> reused by v2.1.5 Blood Moon
   |        +-- save export/import                --> safety net for every later save change
   |
   +--> v2.1  Deep Constellation   tree 3 -> 5 branches, bulk buy, navigation
   |        |
   |        +-- Chaos + Descent branches          --> give v2.2's pacts somewhere to live
   |
   +--> v2.1.5  Blood Moon         season framework + second event
   |        |                       (independent of v2.1: either order)
   |        +-- season framework in seasonal.gd   --> reused by future seasons
   |
   +--> v2.2  The Arsenal
   |        |
   |        +-- Cursed Contracts                   --> the Endless ladder v2.3 badges measure
   |
   +--> v2.3  Mastery & Polish
            |
            +-- remapping, layered audio, badges  --> the "finished" pass
```

**Hard dependencies** (a milestone cannot start without them):

| Milestone | Needs first | Why |
| --- | --- | --- |
| v2.1 | v2.0's save export/import | A 140-node tree is the biggest save change in the plan; a tested export/import is the safety net. |
| v2.2 | v2.1's tree | New pacts and evolutions are tuned against the 5-branch tree, not the 3-branch one. |
| v2.3 | v2.2's Cursed Contracts | Threat 10 / Endless badges need a deep ladder to be earned on. |

**v2.1.5 has no hard dependency.** It can ship before v2.1, after it, or between
v2.1 and v2.2. It is listed in the diagram for reading order, not build order.

**Soft dependencies** (nice to have, not blocking): v2.1.5's Blood Moon reusing
v2.0's modifier system; v2.3's layered audio reusing v2.0's optional modifiers
as a mix cue.

### Per-milestone ship gate

Beyond the standing *Release gates*, every v2.x milestone must also answer:

| Question | Pass condition |
| --- | --- |
| **Did it keep the promise?** | The milestone's *Player promise* sentence is true of the shipped build. |
| **What got cut?** | Every cut is listed in the release note, not silently dropped. |
| **Is the next milestone unblocked?** | Its hard dependencies above are met. |
| **Did the plan change?** | Any change to this document is recorded as a new revision. |
| **Is it still offline?** | DevTools shows no runtime requests, as in v2.0's audit. |

---

## Release naming and patch policy

| Name | Meaning | Allowed content |
| --- | --- | --- |
| **v1.6, v1.7, v1.8, v1.9** | Named minor milestones | One new system or identity pass, its polish and its verification run. |
| **v1.8.1** | Patch release for v1.8 | Crashes, save loss, layout clipping, motion/colour regressions and small balance corrections. |
| **v1.6.1, v1.6.2** | Patch releases for v1.6 | Crashes, save loss, progression blockers, performance regressions, text/layout/control fixes and small balance corrections. |
| **v1.7.1, v1.7.2** | Patch releases for v1.7 | The same fix-only lane applied to the presentation and access pass. |
| **v1.9.1** | Patch release for v1.9 | Shipped: fix-only follow-up to the Descent - playtime double count, the Date/Daily clock, the day streak, Boon drafts and the Rare rarity, Famine's promise on the safe route. |
| **v1.9.2** | Patch release for v1.9.1 | In progress: fix-only follow-up - a Last Stand no longer leaves the body stuck downed (which could make a run unlosable), the Threat card explains its own unlock requirement, and the lobby's mojibake middle dots are fixed. See [PLAN-v1.9.2.md](PLAN-v1.9.2.md). |
| **v2.0** | Milestone release | Shipped in v2.0.0: offline living game - save export/import, Challenge Codes, Daily Archive UI and the local records ledger. Echo ghosts and offline run modifiers deferred to v2.0.5 / v2.1.5 per the cut path. See [PLAN-v2.0.md](PLAN-v2.0.md). |
| **v2.0.x** | Patch releases for v2.0 | Stability and compatibility only. |
| **v2.1** | Named minor milestone | Deep Constellation: skill tree 3 → 5 branches, bulk buy, branch navigation. |
| **v2.1.x** | Patch releases for v2.1 | Node-cost, bulk-buy, save and layout fixes only. |
| **v2.1.5** | Named minor milestone | Blood Moon: the reusable season framework plus a second event. Independent of v2.1. |
| **v2.1.6+** | Patch releases for v2.1.5 | Season-boundary, leak, event-layout and save fixes only. |
| **v2.2** | Named minor milestone | Three new evolutions, two new pacts, Endless Milestones (Cursed Contracts past wave 40). |
| **v2.2.x** | Patch releases for v2.2 | Evolution, pact, Cursed Contract and Endless-pacing fixes only. |
| **v2.3** | Named minor milestone | Input remapping, layered audio intensity, zero-power Mastery badges and titles. No new power. |
| **v2.3.x** | Patch releases for v2.3 | Input, audio, badge and layout fixes only. |

Rules:

1. A patch never adds cards, bosses, biomes, skill nodes or another system. That work waits for the next named milestone.
2. A patch may change numbers only when the change fixes a run-breaking problem or a clear dominant strategy; it must not invalidate an active run.
3. A version number is never reused. v1.6.1 is the first patch after v1.6, v1.6.2 the second, and so on.
4. The version string in `data/balance.gd`, the in-game version display, README and this roadmap must agree before release.
5. Dates are omitted. A release ships when its gate passes, not when a calendar says so.

---

## Where the game is now

Counts below are verified against the data files, not copied from release notes.

> **This table is the v1.9.1 baseline.** Since then **v2.0 (Living Game)** and
> **v2.1 (Deep Constellation)** shipped. The headline change for the tree: it is
> now **5 branches / 140 nodes / 1,006 ranks / 12 keystones** (Chaos and Descent
> added; the legacy 72 nodes frozen), with bulk buy and branch navigation. The
> save stays schema 2 and is additive. See the v2.x sections below for detail.

| Area | v1.9.1 state |
| --- | --- |
| **Platforms** | Web (primary), desktop from the same Godot 4.7 project, touch/mobile layout |
| **Run loop** | Four Acts x 10 waves. Bosses at 10/20/30/40; Gates after Acts I-III; clear at 40; optional Endless at 41+. Solo Last Stand on the first lethal hit. |
| **Arena** | 4600 x 4600 units |
| **Draft content** | 35 base/Descent cards, 6 evolutions, 6 Winterfest cards, 10 synergies |
| **Enemies** | 10 standard enemies (Walker, Runner, Tank, Bulwark, Spitter, Burrower, Exploder, Shrieker, Censer, Stalker) plus the Golden Zombie; 6 bosses; 4 elite modifiers (Volatile, Hive, Plated, Frenzied) |
| **Biomes** | Frostline, Ash Yard, Bone Orchard and The Hive in normal/Gate runs; Frostfall Village during Winterfest |
| **Meta** | 72-node skill tree (3 branches x 24, 8 keystones); **24** rebirth upgrades; 4 pacts |
| **Season** | Winterfest, December 1 - January 6 local time, date-gated |
| **Descent** | 10 Contracts, Threat 0-10 (2 titles: Bell March, Nightfall), Boons, 3-route Gates and a local date-seeded Daily with a first-clear bank |
| **Lobby** | Four-pane Winterfest Survivor Lobby; Daily on PLAY, Threat on PREP, Descent band on RECORDS, sixth DESCENT Codex tab |
| **Save** | JSON schema 2, defaults merge, `.bak` fallback, `--test-save` isolation; v1 saves upgrade additively |
| **Performance** | 200-enemy cap, pooled entities, spatial grid, adaptive quality, low-end mode; wave-40 bench p95 under 16 ms |
| **Achievements** | 30 across COMBAT (7), BUILD (5), SURVIVAL (9) and DISCOVERY (9); zero power rewards |

The v1.9 Act rotation replaces the old endless boss pattern: **Alpha Brute** at wave 10, **Siege Warden** at 20, **Bellkeeper** at 30 and **Hollow Sun** at 40. Winterfest keeps Krampus/Frost Monarch in the early Acts and shares the Bellkeeper/Hollow Sun finale. In Endless, bosses cycle `boss, warden, bellkeeper`; Hollow Sun does not repeat.

### What v1.9.1 inherits into v2.x

- The save schema is additive: unknown keys are preserved and missing keys merge from defaults.
- The test harness already supports `--smoke`, `--lobby`, `--meta`, `--date`, `--weapons`, `--sim`, `--simlong`, `--bench30`, `--stress`, `--eventfest`, `--gallery`, `--boss`, `--combat`, `--profile`, `--achievements`, `--seed` and `--test-save`.
- `--seed` is reproducible as of v1.9: gameplay uses `sim_rng`, cards/Gates/Boons use `draft_rng`, cosmetics use the global RNG. The `--seedcheck` harness gates it.
- The normal simulation ticks at 60 Hz; low-end mode ticks at 30 Hz and has different entity caps.
- The survivor model (`GameState.players`, `RunPlayer`) still exists for solo down/revive even though the online party layer is gone.
- `GameState.run` is the single source of truth for wave, quota and kills; the HUD reads it every refresh rather than caching a copy. Any new UI must follow the same rule.
- The Daily, the day streak and the "past date" check all read one UTC clock (`DailyRun.today()`). The v2.0 Daily Archive must use that same function, or the archive and the streak will disagree at midnight.

---

## North star

1. **Every run should produce a story.** A build, a near miss, a boss mistake, a lucky chest.
2. **Randomness should create decisions, not excuses.** The draft is random; positioning and pick order are yours.
3. **Readability is part of balance.** If the player cannot tell what is happening, the mechanic is not finished.
4. **The browser is a first-class platform.** Wave 30 on 2x speed has to stay playable.
5. **Old saves are a promise.** New fields merge in; progress is never silently deleted.
6. **A patch is a repair, not a surprise.** Stability first, content later.

---

## Release train

| Release | Type | Theme | State | Primary gate |
| --- | --- | --- | --- | --- |
| v1.5.1 | Milestone | Low-End & Deep Skills | Shipped | Wave 30 on low-end hardware; old saves load. |
| v1.5.2 | Patch | Winterfest wrap-up | Shipped | Date boundaries and documentation agree; no v1.6 content. |
| v1.6 | Milestone | Meta 2.0 | Shipped | A returning player can explain the next run in one sentence. |
| v1.6.x | Patch | Meta 2.0 fixes | Conditional | Only if v1.6 needs a fix; no new content. |
| v1.7 | Milestone | Lobby & Access | Shipped | Every pane reachable by mouse and keyboard; access switches cosmetic. |
| v1.7.x | Patch | Access fixes | Conditional | Only if v1.7 needs a fix; no new content. |
| v1.8 | Milestone | Winterfest Lobby | Shipped | Seasonal lobby reskin; down/bleed-out/revive; online party layer removed. |
| v1.9 | Milestone | The Descent | Shipped | Four Acts, Gate choices, Contracts, Threat ladder, local Daily; clear at wave 40. |
| v1.9.x | Patch | Descent fixes | Conditional | Only if v1.9 needs a fix; no new content. |
| v2.0 | Major | Living Game (offline) | Shipped (v2.0.0) | Save export/import, Challenge Codes, Daily Archive. Echo ghosts and offline modifiers deferred to v2.0.5 / v2.1.5. |
| v2.0.x | Patch | Living Game fixes | Conditional | Only if v2.0 needs a fix; no new content. |
| v2.1 | Milestone | Deep Constellation | Shipped (v2.1.0) | Skill tree 3 → 5 branches (140 nodes, 1,006 ranks), bulk buy, branch navigation. Legacy 72 nodes frozen. |
| v2.1.x | Patch | Deep Constellation fixes | Conditional | Only if v2.1 needs a fix; no new content. |
| v2.1.5 | Milestone | Blood Moon | Planned | Reusable season framework + Crimson Mire, 2 bosses, 6 cards. Independent of v2.1. |
| v2.1.6+ | Patch | Blood Moon fixes | Conditional | Only if v2.1.5 needs a fix; no new content. |
| v2.2 | Milestone | The Arsenal | Provisional | Three new Weapon Evolutions, two new Pacts, Endless Milestones (Cursed Contracts). |
| v2.2.x | Patch | Arsenal fixes | Conditional | Only if v2.2 needs a fix; no new content. |
| v2.3 | Milestone | Mastery & Polish | Provisional | Full input remapping, layered audio intensity, zero-power Mastery badges and titles. |
| v2.3.x | Patch | Mastery fixes | Conditional | Only if v2.3 needs a fix; no new content. |

---

## Shipped milestones

### v1.0 - Launch

The original loop: endless waves, XP drafts, Souls, rebirth, and the permanent skill tree. Everything since has been layered on that core rather than replacing it.

**Exit check:** a run ends, the player is paid, and the next run starts stronger.

### v1.1 - First Steps

- Four-page illustrated Survival Briefing.
- HOW TO PLAY entry beside Play, plus an automatic briefing on a fresh save.
- `tutorial_seen` flag so returning players are not nagged.
- Corrected control hints and menu/UI polish.

**Exit check:** a new player can move, draft, and pause without leaving the game.

### v1.2 - Build Craft

**Goal:** make the draft feel like a build, not a pile of percentages.

- Three initial weapon evolutions: **Inferno Engine**, **Railgun**, **Storm Engine**.
- Twelve behavior-changing upgrades, including **Cluster Payload** and **Cryo Nova**.
- **Build Codex** with 8 synergies and evolution tracking; locked entries show what is missing.
- Post-run **damage breakdown** by source.
- Draft agency: 2 starting rerolls, 1 banish, +1 reroll at wave 5, +1 banish at wave 10.

**Exit check:** two players can describe distinctly different builds after one run.

### v1.3 - Bestiary

**Goal:** make each wave teach a new answer.

- Three archetypes: **Bulwark** (front shield), **Burrower** (dust-ring eruption), **Shrieker** (haste aura and pack calls).
- Three elite modifiers: **Volatile**, **Hive**, **Plated**; one per elite, capped per wave.
- **Siege Warden** joins the Alpha Brute as the wave 20/40 boss.
- **Ash Yard** biome with timed ember vents.
- **Bestiary** tab, first-sight callouts, boss banners, counter tips, and **Sunder Rounds**.

**Exit check:** a new enemy is readable within two seconds on screen.

### v1.4 - Frame Perfect

**Goal:** make wave 30+ playable in a browser, and make every weapon pull its weight.

- Batched entity rendering and an adaptive quality ladder that steps effects down before the frame rate does.
- A HUD that stops laying out text every frame.
- Speed handled as a delta multiplier, so 2x and 5x do not multiply simulation cost.
- Audio pooling; a Web/video settings tab with render scale, particle density, shake, damage numbers, and live FPS.
- Weapon balance pass: burn decay and visibility, shockwave, chain jumps, blade feedback, and a fourth bladed evolution (**Sawblade**).
- In-game damage breakdown in the pause and death screens.

**Exit check:** a browser player at wave 30 on 2x cannot tell they are being throttled by the engine rather than by the wave.

### v1.5 - Winterfest

**Goal:** make December feel like an event, not a reskin.

- Annual **December 1 - January 6** seasonal window with menu countdown and in-run day counter.
- **Frostfall Village** snow biome: pines, gift piles, lanterns, snowfall, Santa hats, and Icefall vents.
- Event boss rotation: **Krampus** at waves 10/50, **Frost Monarch** at 20/60; the Alpha Brute and Siege Warden remain at 30/40. *(Superseded by v1.9: the Act rotation is now Krampus at 10, Frost Monarch at 20, Bellkeeper at 30, Hollow Sun at 40 - see "Where the game is now".)*
- Six event cards, two stacks each: Candy Cane Rounds, Snowball Arsenal, Jingle Bell Blades, Gift of Giving, Frostbite Tips, Holiday Spirit.
- Winter gift chests, +120 Souls for collecting 3 unique event cards, and +80 Souls for each event boss's first defeat.
- WINTERFEST Codex tab, event hub, credits/links screen, and an original in-engine seasonal score.
- Old saves receive the new event fields without losing progress.

**Exit check:** a player can enter Frostfall from the menu, meet both event bosses, collect event cards, and open the credits screen without a dead end.

### v1.5.1 - Low-End & Deep Skills

**Goal:** make the game comfortable on weaker hardware without changing its balance.

- **Low-end device mode:** fewer bodies and bullets, shorter draw range, no damage-number popups, softer shake, and a 30 Hz simulation. The old 45 FPS cap is gone; V-Sync decides the frame rate.
- Arena expanded from **4000 x 4000** to **4600 x 4600**.
- Skill tree expanded from 42 to **72 nodes** (24 per branch), adding burn, cluster, lifesteal, shield, luck, movement, start-level, and start-wave paths.
- Eight **keystones** across the three branches, each a major build commitment.
- Rebuilt constellation UI: branch progress, hex nodes, animated links, rank badges, richer detail cards, and a discovery counter.
- Fog-of-war: roots and children of owned nodes only, with NEW badges and reveal pulses.

**Exit check:** a low-end laptop or phone can survive wave 30 without the game changing its wave pacing or balance.

---

## v1.6 - Meta 2.0

**Status:** shipped as v1.6.0. The systems below are in the game; later v1.6.x patches stay in the fix-only lane.
**Goal:** give long-term players a reason to choose a path, not just buy the next multiplier.

**Player promise:** before the run, the player can point at a branch, a pact and a plan, and explain why this run starts differently.

### Scope

| System | Deliverable | Gate |
| --- | --- | --- |
| **Branch identity** | One-line identity for Offense, Defense and Utility; existing keystones keep their stats. | Each branch has at least one decision that is not just +X%. |
| **Capstone behaviours** | One behaviour per existing keystone, no new nodes. | All 8 behaviours are visible and testable in play. |
| **Rebirth sidegrades** | Four optional pacts, one active at a time, unlocked after the first rebirth. | Bonus and cost apply once per run and survive rebirth. |
| **Rebirth preview** | Explicit resets, keeps, current gain and next-point threshold. | Preview matches the real result. |
| **Achievements** | 20 goals in four groups; no power rewards. (v1.9 added 10 more for 30 total.) | Backfill is correct and idle time is not rewarded. |
| **Profile showcase** | Compact local profile: best wave, career totals, rebirths, discoveries, badges. | Readable on desktop and phone; no network requirement. |
| **Build presets** | Three slots storing purchase order, Auto-Pick priority and pact. | Save/load works without starting a run or spending Souls. |

### Slices

| Slice | Work | Done when |
| --- | --- | --- |
| 0. v1.5.2 patch | `--date` test override, Winterfest boundary tests, documentation fixes | Released while Winterfest is still live and the docs agree. |
| 1. Rebirth preview | Resets, keeps, point gain and next-point threshold | Preview matches a real rebirth on a test save. |
| 2. Meta foundation | Save fields, achievement data, backfill, profile screen | A v1.5.1 save loads with correct unlocks and no lost progress. |
| 3. Branch identity | Branch lines and eight keystone behaviours | Each behaviour is visible in a crowded wave. |
| 4. Pacts | Four sidegrades, selection UI, save persistence | Bonus and cost apply exactly once per run. |
| 5. Presets | Three slots, validation, buy controls | Presets survive restart and rebirth; loading never spends Souls. |

### Acceptance

- A returning player can explain their meta plan in one sentence.
- Each branch has at least one decision that is not just +X%.
- The rebirth screen lists resets, keeps, current gain and the next-point threshold before the player confirms.
- All 20 v1.6 achievements use active-play criteria; no idle or play-time goals. (The 30 in the game today all meet this.)
- A preset can be saved and loaded without starting a run or corrupting one.
- Old v1.5.1 saves load, backfill what is provable and keep every existing field.
- `--smoke`, `--meta`, `--date`, `--weapons`, `--simlong --seed <n>` and `--bench30` pass.
- No AFK build is optimal; no single card trivialises a boss.
- Wave-30 performance is no worse than the v1.5.1 baseline on the same hardware.

### Patch lane after v1.6

`v1.6.1` and later patches may fix:

- achievements that fail to unlock or backfill incorrectly;
- a pact or preset that spends Souls, corrupts a run or survives when it should not;
- rebirth preview text that disagrees with the real reset;
- a save migration bug or a crash on load;
- performance regressions or unreadable UI caused by the new systems.

A patch must not add a new pact, achievement group, preset slot, card or keystone. If the fix needs new content, it waits for v1.7 or a later named milestone.

### Risks

- **Power creep:** one behaviour per keystone adds eight effects. Tune each against the same wave-30 benchmark and remove any behaviour that makes a boss trivial.
- **Menu overload:** profile, achievements, pacts and presets can become four screens of noise. Keep profile and presets compact; reuse the Codex tab language.
- **Save drift:** every new field needs a default, a backfill rule and a test on a real v1.5.1 save.
- **Pact dominance:** test each pact with each branch. A pact that is always correct is a bug.

---

## v1.7 - Lobby & Access

**Status:** shipped as v1.7.0. Brief: [PLAN-v1.7.md](PLAN-v1.7.md).

**Goal:** make the game feel finished before it gets bigger.

The milestone was renamed from "Presentation & Access" to "Lobby & Access" when the front door became the centre of the release. The accessibility scope survived intact; the audio-layering and full-remapping rows moved to v1.8 because neither can ship honestly without an input/audio rewrite.

### Scope

| Area | Deliverable | Gate |
| --- | --- | --- |
| **Survivor Lobby** | Four panes, nav rail, keyboard paging, persistent briefing panel. | Delivered. Verified by `--lobby`. |
| **Skippable flourishes** | Banners become toasts when disabled and can be dismissed early. | Delivered. |
| **Reduced motion** | Master switch covering shake, snowfall and lobby drift. | Delivered; gameplay unchanged. |
| **Colourblind-safe signals** | Rarity tier text, `CRIT` labels, worded toggles. | Delivered. |
| **Text scaling** | 100 / 115 / 130% lobby text, saved. | Delivered. |
| **Audio mixes** | Loud / Standard / Quiet with real values and a saved preset name. | Delivered. |
| **Run history & goal** | Last five runs and the closest achievement on the RECORDS pane. | Delivered. |
| **High contrast** | One multiplier in the shared stylebox helpers thickens and brightens every panel, card and bar. | Delivered. |
| **UI sounds switch** | Menu blips can be silenced without touching the mixer. | Delivered. |
| **Lifetime records** | Time played, day streak and per-biome best waves, saved and charted on RECORDS. | Delivered. |
| **Comfort & Access** | The same switches, reachable mid-run from the pause settings. | Delivered. |
| **Balance pass** | Audit recorded, one evidenced change (blades can crit). | Delivered. |

### Acceptance

- Every pane is reachable by mouse and by keyboard.
- Every access switch is cosmetic: `compute_stats()` is identical with all of them on.
- No critical game state is communicated by colour alone.
- Wave-30 performance is no worse than v1.5.1 on the same hardware.
- Old saves load with the new keys backfilled.

### Deferred to v1.8

- Layered music intensity and boss stingers.
- Full keyboard / gamepad / touch remapping.
- Independent particle-density and flash controls (reduced motion is one master switch in v1.7).
- Phone safe-area insets and a dedicated one-handed layout.

### Patch lane after v1.7

v1.7.x patches fix audio glitches, input conflicts, layout clipping, motion/colour regressions and mobile performance. They do not add new panes, input modes or accessibility systems; those need a named milestone.

### Out of scope

- New cards, bosses, biomes or skill nodes.
- Online accounts, leaderboards and cloud saves (not planned; the target
  environment blocks online features).

---

## v1.8 - Winterfest Lobby

**Status:** shipped as v1.8.0.

**Goal:** make the front door feel like the season, and give a bad moment a floor.

Shipped:

- Winterfest palette across the whole lobby: spruce and gold chrome, a lit garland, an evergreen night backdrop, recoloured cards and nav rail.
- **Downed, not dead:** when Second Wind runs out, the survivor goes down on a 45 s bleed-out clock; a teammate can revive them. Only bleeding out ends the run.
- **Co-op removed:** the online party layer (relay, room codes, party overlay, world stream) is gone. Managed networks block WebSocket relays, so the game is local-only and fully offline.
- The internal survivor model and down/revive state remain; they are load-bearing even in solo.

**Exit check:** the lobby is seasonally coherent, downed/bleed-out behaves as specified, and no network code remains in the shipped game.

**Known follow-up for v1.9:** solo has no teammate to revive it, so the 45 s clock is a dead end. v1.9 replaces it with an 8 s Last Stand.

---

## v1.9 - The Descent

**Status:** shipped in v1.9.0. Patch v1.9.1 shipped the fix-only follow-up (see [PLAN-v1.9.1.md](PLAN-v1.9.1.md)). Brief: [PLAN-v1.9.md](PLAN-v1.9.md). Verification: the full harness matrix passes on the shipped build - `--smoke`, `--smokedeath`, `--boss`, `--descent`, `--gates` (wide and `--touch`), `--threat`, `--contract`, `--daily`, `--seedcheck` (including a same-seed crit stream), `--downed`, `--bench40`, `--bench30`, `--migration`, `--codex`, `--lobby`, `--meta`, `--profile`, `--gallery`, `--weapons`, `--sim`, `--simlong`, `--stress`, `--entityids` and `--combat`. Every damage decision (bullets, blades) now rolls on `sim_rng` rather than the global stream. v1.9.1 adds `--saveaudit`, `--dayclock` and `--boons`.

**Goal:** give a run a shape, a choice after every boss, and a clear worth reaching, without adding permanent power or a network dependency.

**Player promise:** "I took the Bone Orchard pact, survived the Bellkeeper, and cleared the Descent at Threat 3."

### Scope

| System | Deliverable | Gate |
| --- | --- | --- |
| **Acts & Gates** | Four Acts of ten waves; a paused three-route Gate after each boss; biome + Contract + Boon; Act IV clear at wave 40 with optional Endless continue. | `--descent` traverses all Acts, swaps biomes, never opens a Gate under a live boss, and reaches the clear. |
| **Contracts** | 10 run-scoped rules with visible tags and measurable multipliers; one safe route always available; no entity-cap raises. | `--contract <id>` proves each effect; results show the multiplier once. |
| **Threat** | Threat 0-10 selected before the run; unlock ladder; Souls multiplier; titles. No permanent power. | `--threat` proves selection, unlocks, modifiers and rewards. |
| **Daily Descent** | Local date-seeded fixed route, 1x, local best/streak, share code, no backend. | `--daily` proves the same date/build yields the same seed, route and Threat 2 every attempt, and that only the first completed attempt banks. |
| **Content** | 2 gate-only biomes (Bone Orchard, The Hive), 2 enemies (Censer, Stalker), 2 bosses (Bellkeeper, Hollow Sun), 8 cards, 2 evolutions, 2 synergies, 1 elite modifier (Frenzied), 10 achievements, **2 titles** (Bell March, Nightfall). | Gallery/boss/weapons harnesses pass; new content is readable in a crowded wave. |
| **Foundation** | Solo Last Stand; RNG stream separation; docs/version truth pass; dead-code cleanup with no behavior change. | `--downed`, `--seedcheck`; README/ROADMAP/Balance agree. |

### Slices

S0 Foundation/Last Stand, S1 deterministic RNG, S2 Acts/Gates, S3 Contracts/Boons, S4 Threat, S5 biomes/enemies, S6 bosses/cards/clear, S7 Daily, S8 UI/records/codex, S9 balance/perf/ship. Each slice and its gate is specified in the brief.

### Acceptance

- A normal Act IV clear is reachable at Threat 0; Threat 3 is a challenge; Threat 8 is for veterans.
- Every Gate offers three routes, at least one with no Contract; no softlock and no Gate under a live boss.
- Every Contract and Threat tier has a visible rule and a measurable effect; none raises entity caps.
- The Daily is deterministic on the same build/date, locks 1x, works offline and claims only a local record.
- Solo down is actionable within 8 seconds; no 45-second wait with no input.
- Old v1.8 saves load additively; history rows without the new fields render.
- Wave-30 performance matches v1.8; wave 40 has a written, measured budget.
- README, ROADMAP, `Balance.GAME_VERSION`, in-game version and export all say 1.9.0.

### Out of scope

- Online co-op, friends lists, leaderboards, accounts, cloud saves.
- New permanent progression, playable characters or weapon types.
- Save-schema rewrite, full remapping, localization, PvP.

### Risks

- **Scope:** three systems plus a content pack. The brief has a cut order; Daily and The Hive are the first cuts.
- **Late-game curve:** Act IV sits above the tested wave-30 HP curve; measure `--bench40` and tune before shipping an unreachable finale.
- **Determinism:** low-end caps change the simulation; the Daily is local-only for a reason. No online ladder claim.
- **Gate/pause bugs:** one advance path, boss guard, auto-pick only in harnesses.

---

## v2.0 - Living Game (offline)

**Status:** shipped in v2.0.0. Local Echo Ghosts and the optional offline run
modifiers were deferred by the cut path (v2.0.5 and v2.1.5). **Offline edition.**
**Goal:** make the game feel alive between runs using only local data: back up
and move a save, send someone a run as a code, play a Daily you missed, and race
the ghost of your best run.

**Constraint:** iboss-filtered networks block online features. This milestone
adds **no** accounts, backend, cloud saves, leaderboard, telemetry or third-party
SDK. The game must work with the network off; no feature may hide a network call.

**Player promise:** "I can back up my save, send a friend a challenge code, play
a Daily I missed, and race the ghost of my best run - all without an account."

### Scope

| Feature | Minimum version | Conditional rule |
| --- | --- | --- |
| **Save export/import** | **JSON (optionally base64-wrapped) with a `.bak` safety copy.** Download/upload on Web, file path on desktop. Version, checksum and an import preview. | Replaces cloud saves. Import is non-destructive: the current save is copied to `.bak` before anything is replaced. Local wins; a failed or tampered import changes nothing. |
| **Challenge Codes** | **A versioned text code carrying the deterministic seed, Threat, Pact and Gate route.** Copy/paste, import preview before starting. | No server and no code execution. Bad, old or tampered codes are rejected with a readable reason. Encoded fields must be legal for the current content version. |
| **Daily Archive UI** | **A local calendar of past UTC dates, each read-only.** Replay a prior Daily and see its local best. | Uses the v1.9 UTC date seed and the `?daily=` practice path. Archive runs are record-only: no repeat Souls. Future dates are not listed. |
| **Local Echo Ghosts** | **A lightweight best-run pace marker**: a translucent ghost that follows the best run's path and pace. | Headline flavour feature. The ghost has no collision, damage or AI and never touches the simulation. Five slots, capped storage; corrupt echoes are discarded, not repaired. |
| **Optional offline run modifiers** | One data-driven modifier active at a time, opt-in, visible before the run. | Offline rotation only. Must not leak outside its window or rewrite old event progress. Must not stack with Contracts/Threat into an unreadable pile. |
| **Local records ledger** | Personal bests by Daily, season and Threat; no global comparison. | The screen says "LOCAL RECORD"; it never implies a ladder. |

**Explicitly not in v2.0:** a skill-tree expansion, new cards, bosses or
pacts. Those are v2.1 and v2.2. v2.0 is bookkeeping and local tooling over the
v1.9 loop - if it changes how a run plays, it belongs in a later milestone.

### Slices

| Slice | Work | Done when |
| --- | --- | --- |
| 0. Re-baseline & offline audit | Read v1.9.1's "what landed / where it diverged"; grep for HTTP/WebSocket/telemetry; update this section. | DevTools shows no requests during boot, a run, the Daily and the Codex. |
| 1. Save export/import | JSON encode/decode, optional base64 wrapper, checksum, preview, `.bak` write, migration, rejection path. | A save exported on one profile imports on another without losing progress; a bad file leaves the original untouched. |
| 2. Challenge Codes | Encode seed + Threat + Pact + Gate route, version tag, checksum, decode, preview, rejection messages. | A code round-trips exactly; a tampered or old code fails cleanly and starts nothing. |
| 3. Daily Archive UI | Calendar of past UTC dates, read-only replay, per-day local best, no-repeat-reward guard. | A past date is playable read-only; no Souls are paid twice; today still behaves as in v1.9. |
| 4. Local Echo Ghosts | Sampling, compression, storage cap, ghost playback, toggle, corrupt-data guard. | A ghost follows the best run's path and pace, cannot collide or deal damage, and can be disabled. |
| 5. Offline run modifiers | Data, opt-in selection, pre-run preview, run hooks, Records line. | The modifier is visible before the run, applies exactly once, and never applies when not selected. |
| 6. Local records UI | Daily/season/Threat bests, Echo slots, archive and streak surfaces. | Every record is reachable without a network tab. |
| 7. Storage/performance/docs | Quota test, low-end test, offline matrix, README/ROADMAP/GAME-GUIDE/version pass. | The offline game is the v1.9 loop plus these local features. |

### Acceptance

- With the network off, every feature works. DevTools shows no runtime requests;
  there is no account, backend, cloud, ladder or telemetry path.
- Save export/import preserves a v1.9.1 save, previews the incoming profile and
  writes a `.bak` before replacing anything. A corrupt import is a no-op.
- A Challenge Code reproduces the same seed, Threat, Pact and Gate route; a
  tampered code is rejected without changing anything.
- The Daily Archive lists past UTC dates only, as read-only, and never pays
  repeat Souls.
- An Echo cannot collide, deal damage, spawn enemies or change the simulation.
  It is a visual recording, not a second player.
- Echo storage stays under the cap; the oldest slot is replaced, not silently
  dropped mid-run.
- Optional run modifiers default to OFF, are visible before the run, and cannot
  stack.
- A v1.9.1 save loads; new fields backfill; no network field is required.
- README, ROADMAP, GAME-GUIDE, `Balance.GAME_VERSION` and the in-game version agree.

### Out of scope

- **Any online feature:** accounts, backend, cloud saves, leaderboards, co-op,
  friends, matchmaking, PvP, chat, telemetry or third-party analytics.
- Full deterministic replay. Echo records a visual path; it does not re-simulate
  the run or guarantee cross-build equality.
- Real-time ghosts of other players or shared live worlds.
- Skill-tree expansion, new cards, bosses, evolutions or pacts (v2.1 / v2.2).
- A backend or web-hosted service of any kind.

If the network policy ever changes, online is a **separate future milestone**,
not a hidden dependency in v2.x.

### Open decisions (close before slice 1)

1. **Echo: path recording or full replay?** Recommendation: path recording. It
   is cheap, works across builds and does not need the simulation to be
   deterministic. A full replay is a developer tool, not a v2.0 promise.
2. **Echo storage: how many slots?** Recommendation: five slots, 2 MB total,
   compressed; replace the oldest. Measure a 40-minute run before locking it.
3. **Challenge codes: Daily only or custom runs?** Recommendation: custom seed +
   Threat + route, with a checksum and content version. Daily codes are a subset.
4. **Save export format: JSON or base64?** Recommendation: offer both - a plain
   JSON document with a checksum for inspection and a base64 wrapper for pasting
   into a chat window. Both decode to the same document.
5. **Archive depth: all dates or a window?** Recommendation: show 90 days, allow
   any past date through the picker. Routes are generated locally; records are
   small.
6. **Seasonal cadence: weekly or monthly?** Recommendation: one modifier per
   week, one season per quarter. Measure before adding more.

### Cut path

If v2.0 overruns, cut in this order. **Never cut item 0.**

| Order | Cut | Cost of cutting |
| --- | --- | --- |
| 0 | **Never cut:** save export/import, the offline audit, old-save compatibility. | Losing these loses progress. They are the reason the milestone exists. |
| 1 | Local records ledger | Smallest feature; the existing RECORDS pane already covers most of it. |
| 2 | Optional run modifiers | v2.1.5's Blood Moon would like them, so this pushes the modifier row into v2.1.5 - which ships without one if needed. |
| 3 | Challenge Codes | Nice to have; nothing else depends on it. |
| 4 | Daily Archive UI | The `?daily=` practice path already exists; the archive is the UI on top. |
| 5 | Local Echo Ghosts | **Last to cut, first to defer.** If Echo is the only thing left, ship v2.0 without it and make Echo the headline of v2.0.5. |

### Risks

- **Storage quota:** browser localStorage is finite. Cap Echo data, compress it
  and fail gracefully; never let a recording break a save.
- **Echo overhead:** sampling must not allocate per frame or touch the
  simulation. Profile a 200-body wave.
- **Import safety:** a save or code is untrusted input. Validate shape, version
  and checksum; never `eval`, never execute a filename.
- **Scope:** six features is a large milestone. Cut order: local ledger,
  challenge codes, seasonal modifiers, Echo. Do not cut the offline audit, save
  export/import or old-save compatibility.
- **No online bailout:** there is no server to fix a bad local record. Make the
  local UI honest about that.

---

## v2.1 - Deep Constellation

**Status:** shipped in v2.1.0. **Offline edition.** Depended on v2.0's save
export/import (shipped), which is the safety net a 140-node tree needs.
**Goal:** give the permanent tree a second dimension. The skill tree grew from
**3 branches to 5** - Offense, Defense, Utility, **Chaos** and **Descent** - to
**140 nodes / 1,006 ranks**, and buying it stopped being a click-fest.

**Player promise:** "The tree has depth I have not seen yet, and buying it is not
a click-fest." **Kept.**

### What shipped (v2.1.0)

- **Two new branches, 68 nodes.** Chaos (`c1`-`c34`, 355 ranks) and Descent
  (`s1`-`s34`, 357 ranks), each with an identity line, two keystones and a
  reason to exist that is not "more damage". Neither branch grants a single raw
  combat stat: Chaos pays in draft control (Luck, rerolls, banishes, chest and
  Golden odds) and wagers that cost HP, armor, regen or i-frames; Descent pays
  in run-structure Souls (per Act, at Threat, with a Contract), Boon power and
  Gate route rerolls.
- **The legacy 72 nodes are frozen.** `--tree` asserts their per-branch rank
  totals (107/89/98) and Souls-to-max (17,086 / 18,087 / 19,747 = 54,920) are
  untouched. No player lost Souls spent before v2.1.
- **Bulk buy (1x / 5x / Max).** `GameState.buy_skill_nodes()` spends exactly the
  sum of the individual rank costs and never overspends; 5x on a 3-rank node buys
  3, and Max with too few Souls buys what fits and says so. 1x is the default on
  a fresh save; the last choice is remembered in settings.
- **Quick navigation.** Five branch tabs (mouse, or keys `1`-`5`), per-branch
  rank bars, and `N` jumps to the next affordable node. Fog-of-war reveal still
  works with five branches.
- **Four new keystones**, each with a real behaviour: **WILD CARD** (every fourth
  card offered rolls one rarity tier higher), **CROOKED CROWN** (chests pay +25
  Souls), **DEEP DELVER** (every Gate passed pays +100 Souls), **GATE MASTER**
  (Gate Boons roll one tier higher).
- **Additive save.** New node ids live in the existing `skill_ranks` dict plus
  one settings key (`bulk_buy_mode`); `SAVE_VERSION` stays 2 and old ranks
  survive rebirth and migration.
- **Verification.** New `--tree` harness (budget, frozen legacy costs, parent
  integrity, fog-of-war, bulk-buy exactness, old-rank preservation, every new
  effect hook, and the five-tab screen building). The full suite passes.

The plan below is the record of what was scoped; the measured numbers above are
what shipped. See [PLAN-v2.1.md](PLAN-v2.1.md).

Revision 13 split this out of the old combined "Second Season & Deep
Constellation" milestone. The tree is permanent progression and the season is a
dated event; they share no code, no save fields and no gate. Shipping them
together only guaranteed that one would hold the other hostage. Blood Moon is
now **v2.1.5** and can start whenever the season framework is ready, whether or
not the tree has shipped.

### Scope

| Feature | Minimum version | Conditional rule |
| --- | --- | --- |
| **Two new branches** | **Chaos** and **Descent**, joining Offense, Defense and Utility. | Each branch needs an identity line, its own keystones and a reason to exist that is not "more damage". Chaos makes randomness a build (rerolls, Luck, card rarity, risk-for-reward); Descent ties to the Act/Gate/Contract/Threat layer. |
| **~140 nodes** | **3 branches x 24 (72) + 2 new branches** to roughly **140 nodes total**, with **1,000+ total upgrade ranks**. | Existing 72 nodes are not invalidated or re-costed in a way that steals spent Souls. New nodes extend; they do not rewrite. |
| **Bulk buy** | **1x / 5x / Max** per node, respecting the cost curve and available Souls. | Bulk buy spends exactly the sum of the individual costs and never overspends; if Souls run out mid-way it buys what it can afford and says so. |
| **Quick branch navigation** | Jump to a branch, jump to the next affordable node, see per-branch progress. | Every branch reachable by mouse and keyboard; the fog-of-war reveal still works with 5 branches. |
| **Progression budget** | Total Souls needed to finish the tree is measured, not guessed. | The full tree is a many-rebirth goal; no single rebirth can finish a branch. |

### Slices

| Slice | Work | Done when |
| --- | --- | --- |
| 0. Re-baseline | Read v2.0's "what landed / where it diverged"; lock the node budget and measure the current tree's total cost. | Node budget and the measured cost curve are written here before any node is authored. |
| 1. Tree data model | Widen to 5 branches, add Chaos/Descent node data, parents, costs, effects; extend the constellation layout. | All ~140 nodes load; fog-of-war and prerequisites work; old save ranks preserved. |
| 2. Chaos + Descent | Branch identities, unique effects, keystones, balance pass against the existing tree. | Neither branch is a must-buy and neither is dead weight; `--simlong` shows no AFK build. |
| 3. Bulk buy + navigation | 1x/5x/Max purchase, affordability handling, branch jump, per-branch progress. | Bulk buy spends exactly the sum; Max on an unaffordable node buys what fits. |
| 4. Verification/docs | Old saves, `--simlong`, performance at 200 bodies, README/ROADMAP/GAME-GUIDE. | Old ranks intact; the version agrees everywhere. |

### Acceptance

- **The existing 72 nodes keep their ranks, parents and costs.** No player loses
  Souls spent before v2.1.
- **Bulk buy never overspends and never silently buys a different node.** 5x on
  a 3-rank node buys 3. Max with too few Souls buys what fits and says so.
- **The 5-branch tree holds the performance budget.** The tree screen is a menu,
  so it must stay responsive with ~140 nodes and animated links.
- Neither new branch is a must-buy and neither is dead weight.
- A v2.1 save with Chaos/Descent ranks loads after a later patch without losing
  those ranks.
- A v1.9.1 or v2.0 save loads; new ranks backfill as zero.

### Cut path

**Never cut item 0.**

| Order | Cut | Cost of cutting |
| --- | --- | --- |
| 0 | **Never cut:** the existing 72 nodes keeping their ranks and costs; the bulk-buy exactness rule. | Losing either breaks a promise to a player or silently steals Souls. |
| 1 | Quick branch navigation | Bulk buy is the bigger usability win; navigation can follow. |
| 2 | One branch (Chaos **or** Descent) | A 4-branch tree is a coherent release. **Last resort** - a half-built branch is not shippable. If this happens, say so in the release note. |
| 3 | The whole milestone | Defer to v2.2. Nothing else depends on the tree shipping first. |

### Out of scope

- Any seasonal event. Blood Moon is **v2.1.5** and is independent of this release.
- A new rebirth tier, new pacts or new evolutions (v2.2 territory).
- Re-costing or pruning the existing 72 nodes to make room.
- **Any online feature.**

### Open decisions (close before slice 1)

1. **Chaos and Descent: what is their one-sentence identity?** Recommendation:
   Chaos manipulates the draft (rerolls, Luck, card rarity, risk-for-reward);
   Descent manipulates the run structure (Contract/Threat payoff, Gate rerolls,
   Act scaling). Neither should be a generic stat branch.
2. **The ~140 number: how exact?** Recommendation: 70 + 70. It is a target, not a
   contract; ship 140 or 136, but keep 1,000+ total ranks.
3. **Bulk buy default?** Recommendation: remember the last choice per run; 1x on
   first use so nobody mass-spends by accident.

### Risks

- **Power creep:** 70 new nodes and 1,000+ ranks can trivialise bosses. Tune
  against one wave-30 run and one boss run per branch; remove any effect that
  makes a boss trivial. The tree is a time sink, not a difficulty eraser.
- **Save growth:** ~140 node ranks are new save fields. They must merge into an
  old save without touching existing ranks, and survive rebirth's reset rules.
- **Cost curve:** bulk buy makes the cost curve far more visible. If the curve is
  wrong, 5x turns a grind into a rounding error. Measure total tree cost first.
- **Branch identity drift:** the easiest way to author 70 nodes is to make them
  all "+X%". Re-read each branch's identity line before writing every node.

---

## v2.1.5 - Blood Moon

**Status:** provisional. **Offline edition.** Depends on v2.0's optional run
modifiers. **Independent of v2.1** - it can ship before or after the tree.
**Goal:** prove seasons are a reusable system, not a Winterfest one-off, by
shipping a second event on a framework that is data, not a code fork.

**Player promise:** "There is another time of year to come back to, and it works
exactly like Winterfest does."

A `.5` release is a named milestone, not a patch: it adds a biome, bosses and
cards. It is numbered between v2.1 and v2.2 so the tree and the season can ship
in either order without renumbering anything already released.

### Scope

| Feature | Minimum version | Conditional rule |
| --- | --- | --- |
| **Season framework** | Reusable window, palette, biome, boss, cards, rewards and Codex tab in `seasonal.gd`. | One season active at a time; outside the window the content is hidden, not deleted. Winterfest is not rewritten if that risks its progress. |
| **Blood Moon** | **Crimson Mire** biome, **2 bosses**, **6 cards**, its own Codex tab. | Reuses the Bone Orchard palette and language. |
| **Seasonal modifier rotation** | The v2.0 modifier system rotates with the season; Winterfest and Blood Moon each have one. | Must not stack with Contracts/Threat into an unreadable pile; preview before the run. |
| **Season records** | Badge, countdown, best run per season, Codex completion. | No FOMO penalty; old badges remain. |

**Why Blood Moon:** the autumn event reuses Bone Orchard, which v1.9 already
ships with bones decor and ring hazards - cheaper than a wholly new art
direction. (An earlier plan suggested a spring "The Bloom" event reusing The
Hive. Blood Moon is the committed choice; The Bloom remains a candidate for a
later season.)

### Slices

| Slice | Work | Done when |
| --- | --- | --- |
| 0. Re-baseline | Read v2.0's "what landed / where it diverged"; lock the season date window. | Window written here before any content is authored. |
| 1. Season framework | Window data, active-season resolver, palette/biome/boss/card hooks, leak tests. | `--date` proves on/off boundaries; no event content appears outside the window. |
| 2. Blood Moon content | Crimson Mire, 2 bosses, 6 cards, gifts, event track, Codex tab. | A player can enter, meet both bosses, collect cards and finish the track without a dead end. |
| 3. Seasonal modifier | Data, preview, application, Records line. | The modifier applies once and is visible before the run. |
| 4. Season records | Badge, countdown, best run, completion, save backfill. | Old saves load; Winterfest progress is untouched. |
| 5. Verification/docs | `--date` matrix, old saves, offline, Codex, performance at 200 bodies, README/ROADMAP. | Winterfest still works; the new season works; the version agrees everywhere. |

### Acceptance

- The new season activates and deactivates on the documented local dates, with
  no leak into normal runs or the other season.
- Every season feature works with the network off; there is no online-only
  event path, login or download step.
- Winterfest still works exactly as before; its cards, bosses and gifts are not
  rewritten.
- The new boss is reachable in a normal event run and has a readable counter.
- The event track is completable without a no-life grind; no reward is power.
- A v1.9.1 or v2.0 save loads; season flags backfill; old badges remain.
- The season framework is data-driven enough that a third event is a data pack,
  not a code fork.

### Cut path

**Never cut item 0.**

| Order | Cut | Cost of cutting |
| --- | --- | --- |
| 0 | **Never cut:** the season date/leak tests; Winterfest working exactly as before. | A leak breaks normal runs; a Winterfest regression breaks a promise. |
| 1 | Blood Moon's second boss | One boss is a complete event; two is a luxury. |
| 2 | Two of the six Blood Moon cards | Six is the Winterfest standard; four still reads as an event. |
| 3 | Seasonal modifier rotation | The season still works without a modifier; it just feels less distinct. |
| 4 | Season records | Badges and best-run tracking can follow in v2.1.6. |

### Out of scope

- More than one new seasonal event (Blood Moon only; no second event).
- New skill nodes, pacts or evolutions (v2.1 / v2.2 territory).
- Live-service seasons, battle passes, paid cosmetics.
- **Any online feature:** accounts, cloud saves, seasonal leaderboards, event
  downloads or a login gate. The event must work offline.
- Rewriting Winterfest into the new framework if that risks its progress.

### Open decisions (close before slice 1)

1. **Blood Moon window?** Recommendation: October 1 - October 31 local time, the
   mirror of Winterfest's December 1 - January 6. Test both boundaries.
2. **Rewards: Souls, titles, or cosmetics?** Recommendation: Souls + badges +
   one title; no permanent stats.
3. **Does Blood Moon need v2.0's modifiers at all?** Recommendation: no. If v2.0
   cut the modifier system, ship Blood Moon without a modifier rather than
   blocking the season on it.

### Risks

- **Season bleed:** event content appearing in normal runs is the most likely
  bug. Test every boundary and every entry point.
- **Content cost:** a boss + six cards + biome art is a full milestone on its own.
- **Old progress:** Winterfest saves are a promise. Backfill, never rewrite.
- **FOMO:** if a player misses the window, the Codex should still show what they
  missed without punishing them. The Season Vault is the long-term answer; do not
  promise it early.
- **No online fallback:** if the season fails to activate locally, there is no
  server-side switch. Test the date resolver and both boundaries on a clean
  profile, not only with `--date`.

---

---

## v2.2 - The Arsenal

**Status:** provisional. **Offline edition.** Depends on v2.1's tree and season.
**Goal:** give finished builds somewhere to go - three more evolutions to chase,
two more pacts that change how a run is played, and an Endless ladder that keeps
paying past the Descent's clear.

**Player promise:** "There are builds I have not tried yet, pacts I want to
master, and a reason to keep going past wave 40."

### Provisional scope

| Feature | Minimum version | Conditional rule |
| --- | --- | --- |
| **Absolute Zero** (evolution) | A new cold-themed evolution built on the existing Frost Rounds / Cryo Nova line. | Must be a distinct payoff, not "more slow". Freeze or shatter or chain-chill. |
| **Carpet Bomb** (evolution) | A new explosion/saturation evolution built on Explosive Rounds / Cluster Payload. | Must not let one blast clear a wave; respect `EXPLOSION_MAX_TARGETS`. |
| **Breach Volley** (evolution) | A new piercing/armour-break evolution built on AP Rounds / Sunder Rounds. | Must not obsolete Railgun. Distinct identity or it does not ship. |
| **Reckless** (pact) | A damage-for-durability pact. | **Name decided in revision 13.** The pact is **RECKLESS**; the Offense tree node `o11` keeps "Glass Cannon". The pact name was changed because the node is shipped content with a saved id, while the pact is unbuilt. "Reckless" is verified free across all 72 tree nodes, 47 cards, 30 achievements and the 4 existing pacts. |
| **Harvester** (pact) | A soul/drop-focused pact with a real cost. | Must not double-dip with TYCOON, MIDAS TOUCH or Signal-based modifiers. |
| **Endless Milestones** | **Cursed Contracts every 10 waves past wave 40** (50, 60, 70 ...). | Each is opt-in at its Gate; a Cursed Contract stacks with a normal Contract and is visibly different. Escalation must be bounded so Endless stays winnable but never free. |

### Slices

| Slice | Work | Done when |
| --- | --- | --- |
| 0. Re-baseline | Read v2.1's "what landed / where it diverged"; survey existing evolutions and pacts; confirm the Reckless name is still free. | Every item here names its prerequisite cards or nodes. |
| 1. Evolutions | Three card definitions, prerequisites, effects, draft eligibility, Codex entries, art. | Each evolution is reachable in a real run and measurably distinct from its base line. |
| 2. Pacts | Two pact definitions, costs and bonuses, preview in next-run briefing, save handling. | Each pact is sourceless to win with and forces a real trade; one pact active at a time. |
| 3. Endless Milestones | Cursed Contract data, Gate integration past 40, escalation curve, Records markers. | A run past 40 meets a Cursed Contract every 10 waves, can decline it, and the record shows how deep it went. |
| 4. Balance | `--weapons` spread, `--simlong`, boss runs per build. | No new evolution or pact is dominant; no AFK build. |
| 5. Verification/docs | Codex, Codex tabs, saves, README/ROADMAP, version. | Old saves load; Codex counts agree; the version agrees everywhere. |

### Acceptance

- Three evolutions and two pacts exist with unique, readable identities; none
  duplicates an existing one.
- Cursed Contracts begin at wave 50, not 41, so the Descent clear stays clean.
- A Cursed Contract is always opt-in and always previewed.
- Old saves load; Codex entries for new content backfill as undiscovered.
- No new content breaks the wave-30 or wave-40 performance budget.

### Out of scope

- New biomes, new seasons, new enemies or new skill branches.
- Changing the Descent itself (waves 1-40).
- **Any online feature.**

### Cut path

| Order | Cut | Cost of cutting |
| --- | --- | --- |
| 0 | **Never cut:** the evolution balance pass. | An unbalanced evolution ships a dominant one. (The Glass Cannon name collision is already resolved: the pact is Reckless.) |
| 1 | Harvester pact | Two pacts is nice; one well-tuned pact is enough. |
| 2 | One evolution (the one closest to an existing line) | Two new evolutions still read as an Arsenal. |
| 3 | Cursed Contracts past wave 60 | The ladder can start at 50 and extend later. |
| 4 | Endless Milestones entirely | This is the only row that could move to v2.3; the evolutions and pacts are the milestone. |

### Risks

- **Redundancy:** three evolutions that are all "more damage in a cone" are a
  wasted milestone. Each one needs a sentence a player could repeat.
- **Endless power spiral:** Cursed Contracts that stack unboundedly will either
  be free or impossible. Cap the escalation curve and test at wave 60+.
- **Name collisions:** the Glass Cannon pact/node clash was caught in planning and
  fixed (the pact is now Reckless). Audit every new name against all 72 tree
  nodes, 47 cards, 30 achievements and 4 pacts before writing text. The pact
  button in `rebirth_menu.gd` renders the name in a half-width grid cell, so
  prefer one word.

---

## v2.3 - Mastery & Polish

**Status:** provisional. **Offline edition.** Final planned milestone.
**Goal:** make the game fully controllable, make its audio respond to what is
happening, and give long-term players something to be proud of that is not power.

**Player promise:** "I can play it my way with any controller, the music knows
when it matters, and my hardest clears are recognised."

### Provisional scope

| Feature | Minimum version | Conditional rule |
| --- | --- | --- |
| **Full keyboard/gamepad remapping** | Every action rebindable (move, draft 1-3, reroll, banish, heal skip, XP skip, Last Stand, pause, speed). Conflict detection, reset to default. | Persisted in the save; must not break the existing fixed bindings on first load. Touch layout is unaffected. |
| **Dynamic layered audio intensity** | Music layers in and out for bosses and Last Stand. | No new required audio files if possible; must not regress the Web audio unlock or loop guard. |
| **Zero-power Mastery badges and titles** | **Threat 10 per Pact**, **no-Evolution clears**, **7-day Daily streak**, and similar. | Badges grant NO power, ever. They are cosmetic and permanent, and survive rebirth. |

### Slices

| Slice | Work | Done when |
| --- | --- | --- |
| 1. Input remapping | Action map, rebinding UI, conflict handling, persistence, safe defaults. | Every action rebinds, survives a restart, and resets on demand. |
| 2. Layered audio | Layer data, mix cues for bosses and Last Stand, loop safety, Web unlock test. | Intensity changes are audible in a run and never stall the soundtrack. |
| 3. Mastery badges | Badge definitions, criteria checks, titles, profile grid, save backfill. | Every badge is earnable, displays with its own tier state, and grants nothing. |
| 4. Verification/docs | `--lobby`, `--profile`, `--boss`, save load, README/ROADMAP/GAME-GUIDE. | Access settings stay cosmetic; old saves load; the version agrees everywhere. |

### Acceptance

- Every gameplay action can be rebound, persisted and reset.
- Audio intensity rises and falls for bosses and Last Stand without breaking the
  loop guard.
- Every Mastery badge is provably zero-power: `compute_stats()` is identical with
  or without every badge earned.
- A Threat 10 clear per pact, a no-Evolution clear and a 7-day streak can each be
  earned and displayed.

### Out of scope

- Any online leaderboard, sharing or account-bound titles.
- Any badge that changes a stat.
- **Any online feature.**

### Cut path

| Order | Cut | Cost of cutting |
| --- | --- | --- |
| 0 | **Never cut:** the zero-power assertion on badges, safe default bindings. | Losing either breaks the access contract or the first launch. |
| 1 | Layered audio intensity | The most regress-prone item (Web audio broke twice). |
| 2 | Badge tiers beyond the three named | Threat 10 per pact, no-Evolution clears and the 7-day streak are the headline set. |
| 3 | Gamepad remapping (keyboard only) | Keyboard remapping is the larger audience on Web. |
| 4 | Mastery badges entirely | Remapping and audio are the "polish"; badges are the reward. |

### Risks

- **Remapping regressions:** a bad default map can make the game unplayable on
  first launch. Always ship safe defaults and test a clean profile.
- **Audio loops:** Web audio regressed twice before (v1.6.1, v1.6.2). Any change
  here must re-run the `--audio` gate.
- **Badge power creep:** "cosmetic" badges are the easiest place to leak power.
  Assert on `compute_stats()` in the harness, as the access settings already do.

---

## Patch lane

Patch releases are for stability, not surprise content.

### Allowed in a patch

1. Crashes, save loss and progression blockers.
2. Performance regressions at wave 20+.
3. Seasonal-window bugs, especially wrong dates or leaks outside the event.
4. Text, layout and control-hint fixes.
5. Small balance corrections that do not invalidate a run in progress.
6. Documentation and version-string corrections.

### Not allowed in a patch

- New cards, enemies, bosses, biomes, evolutions, synergies or skill nodes.
- A new pact, achievement group, preset slot or profile section.
- A change to the boss rotation or draft pool.
- A save-schema rewrite that cannot merge with an old save.

### Version sequence

| Version | Belongs to | Example content |
| --- | --- | --- |
| v1.6 | Meta 2.0 | Branch identity, capstone behaviours, pacts, achievements, profile, presets. |
| v1.6.1 | v1.6 | Fix an achievement that fails to backfill. |
| v1.6.2 | v1.6 | Fix a preset that spends Souls on load. |
| v1.6.3 | v1.6 | Fix a crash on a damaged v1.5.1 save. |
| v1.7 | Lobby & Access | Four-pane lobby, run history, reduced motion, signal mode, text scaling, audio mixes, high contrast, comfort settings. |
| v1.7.1 | v1.7 | Fix a remap or layout that does not persist. |
| v1.8 | Winterfest Lobby | Seasonal lobby reskin; down/bleed-out/revive; online party layer removed. |
| v1.8.1 | v1.8 | Fix a lobby layout or down/revive regression. |
| v1.9 | The Descent | Acts, Gates, Contracts, Threat ladder, local Daily, two biomes, two bosses, new cards. |
| v1.9.1 | v1.9 | Shipped: playtime double count, UTC Daily and day streak, Boon card drafts at their own rarity, Famine's Rare on the safe road. |
| v2.0 | Living Game (offline) | Save export/import, Challenge Codes, Daily Archive UI, Local Echo Ghosts, optional offline run modifiers. |
| v2.0.1 | v2.0 | Fix an Echo, archive, challenge-code or save-import regression. |
| v2.1 | Deep Constellation | Tree 3 → 5 branches (~140 nodes, 1,000+ ranks), bulk buy, branch navigation. |
| v2.1.x | v2.1 | Fix a node-cost, bulk-buy, save backfill or tree-layout regression. |
| v2.1.5 | Blood Moon | Season framework + Crimson Mire, 2 bosses, 6 cards, seasonal modifier, season records. |
| v2.1.6+ | v2.1.5 | Fix a season-boundary leak, event-layout or save-backfill regression. |
| v2.2 | The Arsenal | Absolute Zero, Carpet Bomb, Breach Volley; Reckless and Harvester pacts; Cursed Contracts in Endless. |
| v2.2.x | v2.2 | Fix an evolution, pact, Cursed Contract or Endless-pacing regression. |
| v2.3 | Mastery & Polish | Input remapping, layered audio intensity, zero-power Mastery badges and titles. |
| v2.3.x | v2.3 | Fix an input, audio, badge or layout regression. |

### Patch checklist

- Reproduce the bug on a `--test-save` profile.
- Fix the smallest cause, not the whole system.
- Run `--smoke`, the relevant manual path and a save load.
- Add or update the version string and release note.
- Confirm the patch did not change wave pacing, boss rotation or the draft pool.

---

## Release gates

Every named release must pass the same gate:

| Gate | Check | Expected |
| --- | --- | --- |
| **Loop** | A full run can start, draft, fight, die and reach the results screen. | No dead ends. |
| **Fairness** | No AFK build is optimal; no single card trivialises a boss. | Boss runs with each pact remain tense. |
| **Performance** | Wave 30 and the 200-zombie stress test are no worse than the current baseline; low-end mode still runs. | Same hardware, same settings. |
| **Readability** | New enemies and effects are identifiable within two seconds, with cues other than colour. | Play a crowded wave, not a test scene. |
| **Saves** | Old save + `.bak` fallback + defaults merge are tested. | Progress kept; never delete progress to fix a config bug. |
| **Platforms** | Web export boots from a local HTTP server; touch layout works; desktop input works. | One device per input class. |
| **Docs** | README, roadmap, version strings and the in-game version display agree. | No stale plan text. |
| **Scope** | One system, one polish pass, one verification run. | Small, testable slices. |

### Patch gate

A patch uses the same gates at a smaller scale: loop, saves, platforms, docs and the specific bug. It does not need a new fairness study unless the fix changes balance.

---

## Performance budget

The caps and guardrails are part of the design, not temporary debug settings:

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
- New content has to fit this budget. Measure with `--bench30` and `--stress` before promising it.
- The browser at wave 30 on 2x is the reference case, not an afterthought.

---

## Save compatibility policy

- Save schema is versioned; currently version 2 (`Balance.SAVE_VERSION`, as of v1.9). New fields bump this or merge additively; either way, an old save must load.
- New fields are merged with defaults, never assumed present.
- The previous successful save is kept as `.bak`; a malformed main file falls back to it.
- `--test-save` is for isolated testing and must never touch the real save.
- Rebirth may reset run progression, but it must not reset unlocks, career records, event discoveries, achievements, pacts, presets or settings.
- If a migration cannot be made safe, the update waits.

### v1.6 fields

| Field | Default | Purpose |
| --- | --- | --- |
| `achievements` | `[]` | Unlocked achievement ids. |
| `selected_pact` | `""` | One active pact id, or empty for none. |
| `presets` | three empty slots | Saved purchase order, Auto-Pick priority and pact. |
| `keystones_seen` | `[]` | First-keystone achievement history across rebirths. |
| `total_elites` | `0` | Career elite kills. |
| `bosses_seen` | `[]` | Per-boss first-defeat history across rebirths. |

All six merge into a v1.5.1 save without resetting it. Backfill only fills achievements whose criteria are provable from existing fields.

### v2.x fields (planned)

Every v2.x milestone adds save fields. The rule is the same as v1.6: additive,
defaulted, backfilled where provable, never a rewrite.

| Milestone | Field group | Default | Notes |
| --- | --- | --- | --- |
| v2.0 | `echoes` | `[]` | Capped at five slots; corrupt entries discarded on load, not repaired. |
| v2.0 | `daily_archive` | `{}` | Date key -> local best. Read-only replays; never pays repeat Souls. |
| v2.0 | `run_modifier` | `""` | The optional offline modifier, empty for none. |
| v2.1 | `skill_ranks` (extended) | existing ranks | Chaos and Descent ranks are new keys; existing 72 ranks are untouched. |
| v2.1.5 | `blood_moon` | `{}` | Event runs, gifts, bosses defeated, collection claimed. Mirrors the Winterfest block. |
| v2.2 | `cursed_depth` | `0` | Deepest Cursed Contract taken, for records and v2.3 badges. |
| v2.3 | `bindings` | defaults | Input map; a missing or invalid entry falls back to the default binding. |
| v2.3 | `mastery` | `[]` | Earned badge ids. Zero power: never read by `compute_stats()`. |

**Schema version:** bump `Balance.SAVE_VERSION` only when a field cannot be
merged additively. A bump requires a migration test on a real v1.9.1 save, and
v2.0's export/import is the recovery path if a migration goes wrong.

---

## Test harness

All commands run from the project root. Add `--test-save` to anything that could
touch real progress.

| Command or URL | What it proves | Expected |
| --- | --- | --- |
| `--smoke` | Parse, boot and full loop | `SMOKE_OK` |
| `--lobby` | Main-menu panes, settings and records | `LOBBY_OK` |
| `--meta` | Meta screens and save fields | `META_OK` |
| `--descent` | Four Acts, boss guard, clear and victory | `DESCENT_OK` |
| `--gates` | Gate routes, Contract/Boons, responsive layout | All routes reachable. |
| `--contract` / `--threat` / `--daily` / `--boons` | Descent rules, one system each | Each rule provable in isolation. |
| `--seedcheck` | Same-seed draft determinism | Identical offers for one seed. |
| `--downed` | Last Stand revive and failure clock | Revive within 8 s; second down fails. |
| `--date 2026-11-30` / `2026-12-01` / `2027-01-06` / `2027-01-07` | Winterfest boundaries | off / on / on / off |
| `--eventfest` / `--no-event` | Seasonal state forced on or off | Deterministic regardless of date. |
| `--weapons` | Weapon and evolution spread | No dominant weapon. |
| `--simlong --seed <n>` | Long-run balance | No AFK build. |
| `--bench30` or `?bench30=1` | Wave-30 browser performance | No worse than baseline. |
| `--bench40` | Saturated wave-40 body cap | Within the wave-40 budget. |
| `--stress` | 200-enemy stress | Stable frame time. |
| `--audio` | Soundtrack stream, bus, peak and loop wrap | Loops without stalling. |
| `--migration` | Old-save migration and defaults | v1 saves upgrade additively. |
| `--test-save` | Save isolation | Real save untouched. |

**Harnesses the v2.x milestones will need** (none exist yet):

| Milestone | New harness | Proves |
| --- | --- | --- |
| v2.0 | `--saveio` | Export/import round-trips; a corrupt import is a no-op; `.bak` is written first. |
| v2.0 | `--challenge` | A code round-trips seed/Threat/Pact/route; a tampered code is rejected. |
| v2.0 | `--archive` | Past UTC dates are read-only; no repeat Souls. |
| v2.1 | `--tree` | ~140 nodes load; bulk buy spends exactly the sum; old ranks preserved. |
| v2.1.5 | `--season` | Both seasons activate on their dates; no leak into normal runs or each other. |
| v2.2 | `--endless` | Cursed Contracts appear every 10 waves past 40 and are opt-in. |
| v2.3 | `--input` | Every action rebinds, persists and resets. |

---

## Version history

| Version | Theme | Status | Highlight |
| --- | --- | --- | --- |
| 1.0 | Launch | Shipped | Endless waves, drafts, Souls, rebirth, skill tree. |
| 1.1 | First Steps | Shipped | Tutorial, HOW TO PLAY, first-run flag, UI polish. |
| 1.2 | Build Craft | Shipped | Evolutions, behaviour upgrades, Build Codex, damage breakdown. |
| 1.3 | Bestiary | Shipped | New enemies, elite modifiers, Siege Warden, Ash Yard. |
| 1.4 | Frame Perfect | Shipped | Adaptive quality, batched rendering, weapon balance, Web settings. |
| 1.5 | Winterfest | Shipped | Frostfall, Krampus, Frost Monarch, event cards, gifts, credits. |
| 1.5.1 | Low-End & Deep Skills | Shipped | Low-end mode, 4600 arena, 72-node tree, constellation UI. |
| 1.5.2 | Winterfest wrap-up | Shipped patch | Date override, boundary tests, documentation fixes. |
| 1.6 | Meta 2.0 | Shipped | Branch identity, capstone behaviours, pacts, achievements, profile, presets. |
| 1.6.1, 1.6.2 | Patch lane | Shipped | Preset save fix, input guard. |
| 1.7 | Lobby & Access | Shipped | Survivor Lobby, run history, next-run briefing, reduced motion, signal mode, text scaling, audio mixes, skippable flourishes, high contrast, lifetime records, comfort settings, blade crit fix. |
| 1.7.x | Patch lane | Conditional | Fix-only releases for v1.7. |
| 1.8 | Winterfest Lobby | Shipped | Seasonal lobby reskin, down/bleed-out/revive, online party layer removed. |
| 1.8.x | Patch lane | Conditional | Fix-only releases for v1.8. |
| 1.9 | The Descent | Shipped | Four Acts, Gates, Contracts, Threat ladder, local Daily, two biomes, two bosses. |
| 1.9.x | Patch lane | Conditional | Fix-only releases for v1.9. |
| 2.0 | Living Game (offline) | Shipped (v2.0.0) | Save export/import (JSON/base64 + `.bak`), Challenge Codes, Daily Archive UI. Echo ghosts and offline modifiers deferred to v2.0.5 / v2.1.5. |
| 2.0.x | Patch lane | Conditional | Fix-only releases for v2.0. |
| 2.1 | Deep Constellation | Shipped (v2.1.0) | Tree 3 → 5 branches (140 nodes / 1,006 ranks), bulk buy, quick branch nav. Legacy 72 nodes frozen. |
| 2.1.x | Patch lane | Conditional | Fix-only releases for v2.1. |
| 2.1.5 | Blood Moon | Provisional | Season framework + Blood Moon (Crimson Mire, 2 bosses, 6 cards, seasonal modifier, season records). |
| 2.1.6+ | Patch lane | Conditional | Fix-only releases for v2.1.5. |
| 2.2 | The Arsenal | Provisional | Absolute Zero, Carpet Bomb, Breach Volley; Reckless and Harvester pacts; Endless Cursed Contracts. |
| 2.2.x | Patch lane | Conditional | Fix-only releases for v2.2. |
| 2.3 | Mastery & Polish | Provisional | Input remapping, layered audio intensity, zero-power Mastery badges and titles. |
| 2.3.x | Patch lane | Conditional | Fix-only releases for v2.3. |

---

## Open questions

> **Resolved in revision 13:** each milestone now has a written *Cut path*, a
> dependency order and a per-milestone ship gate. The questions below are the
> ones that remain genuinely open.

1. **How much offline "alive" is enough?** Echo ghosts, a Daily archive, challenge codes, save export/import and optional modifiers are five separate features. The v2.0 cut path answers the ordering; the open part is whether Echo earns its headline slot at all, or whether save export/import is the real feature.
2. **Is a path Echo worth it?** A ghost that follows recorded positions is cheap, build-tolerant and cannot cheat. A full replay is a developer tool. Do not build the expensive one unless the cheap one is boring.
3. **How much season is too much?** One event at a time, 6-8 weeks, one modifier. The moment seasons become a live-service calendar, the offline promise is at risk.
4. ~~**Is v2.1 one milestone or two?**~~ **Resolved in revision 13: two.** v2.1 is Deep Constellation (the tree); v2.1.5 is Blood Moon (the season). They share no code, save fields or gate, so neither can hold the other hostage.
5. **How much local storage is acceptable?** Echoes, archives and records compete with the save. Cap it, compress it and make deletion obvious; do not assume unlimited browser storage.
6. **How different should a daily run be?** One modifier is a shared puzzle; five modifiers is a different game.
7. **Where do the two new branches stop?** Chaos and Descent must not become "Offense with extra steps". Re-read their identity line before authoring every node in them.
8. **Are three more evolutions enough?** By v2.2 there will be seven evolutions for 35+ cards. If the draft cannot support that, prune or the Codex gets noisy.

---

## Related documents

- [README.md](README.md) - the full game manual and current systems reference.
- [PLAN-v1.4.md](PLAN-v1.4.md) - performance milestone plan.
- [PLAN-v1.5.md](PLAN-v1.5.md) - Winterfest milestone plan.
- [PLAN-v1.6.md](PLAN-v1.6.md) - Meta 2.0 milestone plan.
- [PLAN-v1.8.md](PLAN-v1.8.md) - archived party co-op plan; the online layer was removed in v1.8.0.
- [PLAN-v1.9.md](PLAN-v1.9.md) - The Descent milestone plan: Acts, Gates, Contracts, Threat, Daily and the content pack.
- [GAME-GUIDE.txt](GAME-GUIDE.txt) - the plain-text overview of the whole game as shipped, including its roadmap summary.
- v2.0 through v2.3 currently have **roadmap sections only**, not full briefs. All are offline by design; no online milestone is planned. Write each brief at the start of its milestone, so it can inherit what the previous release actually landed.
- Each brief should open by copying its roadmap section, closing every *Open decision* that blocks slice 1, and restating its *Cut path* unchanged. The cut path is agreed before the work starts, not negotiated when it overruns.

Dates are intentionally omitted. A milestone ships when it is readable, stable and fun, not when a calendar says so.
