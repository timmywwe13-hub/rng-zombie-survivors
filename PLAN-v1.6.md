# v1.6 - Meta 2.0

**Status:** shipped as v1.6.0 (2026-12-03); this is the historical build brief for Meta 2.0.
**Builds on:** v1.5.2 - Performance
**Roadmap:** [ROADMAP.md](ROADMAP.md) revision 4
**Theme:** give long-term players a reason to choose a path, not just buy the next multiplier.
**Player promise:** before the run, the player can point at a branch, a pact and a plan, and explain why this run starts differently.
**Release naming:** v1.6 is the named milestone. v1.6.1, v1.6.2 and later are fix-only patches. A patch never adds content.

---

## 1. Goals and success

### Goals

1. **Choice over raw multiplier.** Each branch gets a clear identity and one keystone behaviour that changes how the run is played.
2. **A legible meta layer.** Rebirth preview, achievements, profile and presets explain themselves without a wiki.
3. **A reason to return.** A returning player should have a plan before the first wave, not just a larger damage number.
4. **No content bloat.** No new cards, enemies, bosses, biomes or skill nodes. v1.6 makes the existing 72-node tree and 12 rebirth upgrades easier to understand and harder to exhaust.
5. **Keep the promises.** Old saves load, the 200/110 enemy caps hold, the browser stays playable, and nothing is deleted to fix a config bug.

### Success criteria

- Eight of eight keystones have a visible, testable behaviour, not only a stat line.
- Each branch has at least one decision that is not just +X%.
- Four pacts exist; one can be active; each has a clear bonus and a real cost.
- The rebirth preview lists resets, keeps, current gain and the next-point threshold, and matches the real result.
- Twenty achievements are earnable through active play; none reward idle time.
- A player can save and load three build presets without starting a run or spending Souls.
- Every old v1.5.1 save loads with correct backfill and no lost progress.
- `--smoke`, `--meta`, `--date`, `--weapons`, `--simlong --seed <n>` and `--bench30` pass.
- Wave-30 performance is no worse than the v1.5.1 baseline on the same hardware.
- README and roadmap facts match the code and the version display.

### Out of scope

- New cards, enemies, bosses, biomes, evolutions, synergies or skill nodes.
- A fourth skill branch.
- Changing the draft pool, boss rotation or 200/110 caps.
- Accounts, cloud saves, leaderboards, daily runs or seasonal modifiers (v2.0).
- Audio, remapping, reduced motion, colourblind modes and the phone/tablet pass (v1.7).
- Paid currency, ads, telemetry, auto-battling or offline progression.

---

## 2. Player-facing design

### 2.1 Branch identity

The three existing branches stay. Each gets a one-line identity and a distinct answer to the question: what does this branch let me survive that I could not survive before?

| Branch | Identity | Player-facing line | What it is not |
| --- | --- | --- | --- |
| **Offense** | Kill faster, crit harder, end the wave before it reaches you. | **OFFENSE - Kill faster. Crit harder. End the wave before it reaches you.** | Not a second defense branch; it should not heal or shield. |
| **Defense** | Trade damage for time; one more mistake is survivable. | **DEFENSE - Trade damage for time. Shields, healing, and one more mistake.** | Not a damage branch; its power is time and recovery. |
| **Utility** | Turn the run into resources, choices and control. | **UTILITY - Turn the run into resources. More Souls, more picks, more control.** | Not a pure damage branch; its power is economy and options. |

Implementation:

- Add a branch identity string to `data/skill_tree_database.gd` (one per branch). The current tab header shows it above the constellation, without a new screen.
- Keep the existing branch colours and icon language; the identity line is text, not a new art requirement.
- Do not add another branch tab. The 3 x 24 structure and 8 keystones stay.
- The branch line is always visible; it does not need a hover or a tooltip.
- At 1280 x 720 it fits on one line; at phone width it wraps to at most two lines and never pushes the tree below the fold.

### 2.2 Capstone behaviours

All eight keystones already exist and can be bought. v1.6 adds one behaviour to each keystone. The base stat effects stay unchanged. Behaviours are additive, not exclusive, and do not require a new node.

| Keystone | Trigger | Behaviour | Limits and interactions | Feedback | Test |
| --- | --- | --- | --- | --- | --- |
| **APEX PREDATOR** | Damage an elite or boss. | +20% final damage against that target. | Applies once per hit. Does not double-dip on an event boss that is also an elite. No effect on normal zombies. | Detail card line; existing damage numbers carry the result. | `--meta` stat check; a boss run shows the bonus without changing normal kills. |
| **EXTINCTION** | A direct critical hit kills a zombie. | A small blast at the corpse: 95-unit radius, damage equal to 50% of the killing hit. | Blast cannot crit and cannot chain another blast. At most 8 blasts per physics frame; excess is suppressed, not queued. Damage-over-time kills do not trigger it. | Small ring and sound; no text spam. | Crowd test: chain is impossible, frame time stays inside budget. |
| **BASTION** | A wave is cleared. | Restore up to 20 shield. | Only if shield capacity is above 0. Never heals above the shield cap. Does not grant shield to a build with no shield source. | Shield bar pulses once. | Test with and without FORTRESS; no shield appears from zero capacity. |
| **BLOODBOUND** | Healing would exceed max HP. | Convert the overheal into shield, up to 30. | Shield does not decay. Cap is 30. No conversion while the shield is already at cap. Works with lifesteal, pickups and wave-clear healing. | Shield bar changes colour while the overheal shield is active. | Heal at full HP with lifesteal; confirm 30 cap and no overflow. |
| **FORTRESS** | A hit reduces shield from above 0 to 0. | Pulse: 180-unit radius, pushes zombies away, no damage. | Only an actual depletion triggers it. Once per 0.75 s. Does not trigger if the shield was already 0. | Ring and sound; the push is visible in the horde. | Multi-hit test: one pulse per break, not one per damage instance. |
| **TYCOON** | The player skips a draft. | Skip heal and skip XP are each increased by 50% of their base value: 20% -> 30% max HP, 25% -> 37.5% of the next level. | Applies only to skip buttons. Does not affect rerolls or banishes. | Both buttons show the actual values. | Compare the heal/XP before and after the keystone. |
| **MIDAS TOUCH** | A Golden Zombie spawns. | Its escape timer becomes 10 s instead of 7 s. | Only the timer changes. No speed, distance or reward change. | Golden timer ring and detail card line. | `--meta` or a golden run confirms 10 s. |
| **DYNASTY** | The first level-up draft of a run is offered. | That offer uses chest rarity weights. | Includes rerolls of that same offer. Does not affect free starting cards. Later drafts return to normal weights. Auto-Pick uses the same chest weights for that offer. | A `CHEST ODDS` tag on the first offer. | Deterministic seed test; reroll keeps chest odds; second draft does not. |

Rules common to all eight:

- The base stat effects are unchanged; the behaviour is a second line in the keystone detail card.
- No behaviour changes enemy HP or damage globally, and none changes wave pacing.
- No behaviour adds a new card, enemy, boss or node.
- Behaviour tuning numbers are proposals until a wave-30 run and a boss run confirm they are not dominant.
- If a behaviour cannot be explained in one sentence in the detail card, cut it rather than adding a tutorial.

### 2.3 Rebirth sidegrades

Pacts are optional sidegrades chosen before a run. They add a bonus and a cost; they never add raw power for free.

| Pact | Bonus | Cost | Notes |
| --- | --- | --- | --- |
| **Armory Pact** | Start the run with one chest-quality card choice. | Give up all starting rerolls and banishes. | Includes starting sources from the tree and upgrades. Rerolls and banishes earned during the run still apply. The choice uses the normal draft UI and pauses like any draft. |
| **Nomad Pact** | Each wave clear heals 15% max HP. | All HP regeneration is set to 0 for the run. | Applies after the wave counter advances. Regeneration cards remain in the pool but show `SUPPRESSED BY NOMAD`; they do not silently do nothing. Does not affect lifesteal, pickups or BLOODBOUND. |
| **Gambler Pact** | +20 Luck. | Level-up drafts show 2 cards instead of 3. | Chest and event offers keep their own choice count. Free starting cards are unchanged. Auto-Pick still works with 2 choices. |
| **Hunter Pact** | Elites can appear from wave 2. | The safe early waves are gone. | Elite modifiers still gate by their normal waves, so a wave-2 elite only has the modifiers available at wave 2. Rewards are unchanged. |

Unlock and selection:

- Pacts unlock after the first successful rebirth.
- Existing saves with at least one rebirth unlock immediately; no extra migration dialog.
- Exactly one pact or `None` may be active.
- Selection happens outside a run, on the rebirth/meta screen. A pact cannot be changed mid-run.
- A pact is free to select and persists through rebirth. It is a rule change, not a currency purchase.
- If a loaded save contains an unknown or locked pact id, clear it to `None` and keep the rest of the save.
- If a pact id is valid but the player has no rebirth, do not apply it; the UI shows the lock and the reason.

Interaction notes:

- **Armory + TYCOON/MIDAS:** starting rerolls/banishes are 0; mid-run gains still work. The chest-quality choice is the compensation.
- **Nomad + BLOODBOUND:** wave-clear healing can overheal into shield, capped at 30. This is intended.
- **Nomad + FORTRESS:** shield depletion still pulses; regeneration remains suppressed.
- **Gambler + free cards:** a free card is still a free card; only the level-up offer size changes.
- **Gambler + DYNASTY:** the first chest-odds offer has 2 cards, not 3. Chest and event offers are unchanged.
- **Hunter + event:** event boss schedule is unchanged; only elite spawn eligibility moves earlier.

### 2.4 Rebirth preview

The current preview shows life Souls, best wave, gain, resets and some keeps. v1.6 makes it complete and adds the next-point threshold.

Gain formula, unchanged:

`gain = max(1, floor((life_souls / 50.0)^0.6 + life_best_wave / 12.0))`

The preview must show, before confirmation:

1. **Current life:** life Souls and life best wave.
2. **This rebirth:** `+N` rebirth points, using the exact same function the real rebirth uses.
3. **Next point:** the smallest life Souls at the current best wave, or the smallest best wave at the current life Souls, that would raise the gain by one. Show both options; either one is enough.
4. **Resets:** current Souls, skill ranks, life Souls, life best wave, and the active run.
5. **Keeps:** rebirth points and purchased rebirth upgrades, unlocks (`rebirth`, `speed5`, `auto_pick`), achievements, pacts, presets, settings, career stats, discoveries, Winterfest progress and credits.

UI:

- Keep the existing rebirth menu. Do not add a second screen.
- Two columns: `RESETS` and `KEEPS`, using the existing list style.
- Put `NEXT POINT` directly under `THIS REBIRTH`, with one line per option and a note that either is enough.
- If the player is already at the next point, show `NEXT POINT READY` instead of a negative requirement.
- Round requirement values up; never show a number that would not actually reach the next point.
- If a run is active, show the existing `FINISH THE RUN FIRST` state and disable the button.
- If rebirth is locked, show the wave requirement; do not show a preview that looks actionable.

Edge cases:

- The preview is read-only; opening it never spends Souls or changes the save.
- Confirm uses `do_rebirth()`; the preview must call the same gain function, not a duplicate formula.
- Rebirth gain is at least 1, so the preview never shows `+0`.
- After rebirth, the preview refreshes to the new life state and the next threshold.
- The active pact remains selected after rebirth; presets and achievements remain.

Test: with `--test-save`, record preview values, call rebirth, and compare `gain`, reset fields and kept fields. Fail the test if they differ.

### 2.5 Achievements

Twenty achievements in four groups. They are goals and badges only: no Souls, no stats, no unlocks, no power.

| Group | ID | Name | Criterion | Backfill from existing save |
| --- | --- | --- | --- | --- |
| Combat | `boss_first` | First Blood | Defeat any boss. | `total_bosses >= 1` |
| Combat | `elite_25` | Elite Hunter | Defeat 25 elites across all runs. | No; new `total_elites` field. |
| Combat | `golden_5` | Gold Rush | Defeat 5 Golden Zombies. | `total_golden >= 5` |
| Combat | `alpha_down` | Brute Force | Defeat the Alpha Brute. | No; new `bosses_seen` history. |
| Combat | `warden_down` | Siegebreaker | Defeat the Siege Warden. | No; new `bosses_seen` history. |
| Build | `evo_first` | Evolution | Take any weapon evolution. | `discovered_evolutions` non-empty. |
| Build | `evo_all` | Four Forms | Take all four evolutions. | `discovered_evolutions` has all 4. |
| Build | `synergy_first` | Combo | Discover any synergy. | `discovered_synergies` non-empty. |
| Build | `synergy_all` | Perfect Build | Discover all eight synergies. | `discovered_synergies` has all 8. |
| Build | `keystone_first` | Keystone | Own any keystone. | Current `skill_ranks` if a keystone is owned; also persist `keystones_seen`. |
| Survival | `wave_10` | Wave Ten | Reach wave 10. | `highest_wave >= 10` |
| Survival | `wave_20` | Wave Twenty | Reach wave 20. | `highest_wave >= 20` |
| Survival | `wave_30` | Wave Thirty | Reach wave 30. | `highest_wave >= 30` |
| Survival | `wave_40` | Wave Forty | Reach wave 40. | `highest_wave >= 40` |
| Survival | `wave_60` | Wave Sixty | Reach wave 60. | `highest_wave >= 60` |
| Discovery | `bestiary_base` | Field Guide | Discover all 11 base bestiary entries (8 standard + Golden + Alpha + Warden). | `discovered_enemies` contains all 11. |
| Discovery | `event_cards_3` | Winter Curios | Collect 3 unique Winterfest cards. | `event_cards_found` has at least 3. |
| Discovery | `event_cards_6` | Full Collection | Collect all 6 Winterfest cards. | `event_cards_found` has all 6. |
| Discovery | `event_bosses_both` | Season's End | Defeat both event bosses (Krampus and Frost Monarch). | `winterfest.bosses` contains both. |
| Discovery | `event_collection` | Winterfest Complete | Claim the 3-unique-card Winterfest collection reward. | `winterfest.collection_claimed` |

Backfill rules:

- Backfill only achievements whose criteria are provable from existing save fields.
- Backfill on first load after the update, once, and write the result.
- Do not show twenty toasts during backfill. Show one summary badge (`N ACHIEVEMENTS UNLOCKED`) and let the profile list them.
- During play, queue achievement toasts one at a time; each lasts about 2.5 s and never blocks input.
- If several achievements unlock in the same frame, coalesce them into one toast per 1.5 s, not a stack of overlapping banners.
- Unknown achievement ids in a save are preserved or ignored, never treated as corruption.
- Achievements survive rebirth. None are reset by rebirth.

New tracking fields:

| Field | Default | Written when | Purpose |
| --- | --- | --- | --- |
| `achievements` | `[]` | An achievement unlocks or backfill runs | Unlocked ids. |
| `total_elites` | `0` | An elite dies | Career elite kills for `elite_25`. |
| `bosses_seen` | `[]` | A boss dies | Per-boss first defeats across rebirths. |
| `keystones_seen` | `[]` | A keystone is bought | First-keystone achievement history across rebirths. |

`register_kill()` already receives `elite`, `boss` and `golden`; use it to increment `total_elites` and record `bosses_seen` by type. Do not add a per-frame achievement scan.

### 2.6 Profile showcase

One compact local profile, opened from the main menu. It is a showcase, not a progression system.

Sections:

1. **Header:** `PROFILE`, active pact or `NO PACT`, and total achievement count.
2. **Career:** best wave, total runs, total kills, total bosses, total Golden Zombies, total Souls earned, total play time.
3. **Meta:** rebirth count, rebirth points, tree nodes owned / 72, keystones owned / 8, achievements / 20.
4. **Discovery:** bestiary / 11, evolutions / 4, synergies / 8, Winterfest cards / 6, event bosses / 2, collection claimed.
5. **Badges:** a 4 x 5 grid. Locked entries show `???` and the criterion text; unlocked entries show the name and a short description.

Rules:

- Local only; no account, network, telemetry or leaderboard.
- Read-only. Opening the profile never changes progression.
- Use the save data that already exists plus the v1.6 fields; do not add a second progression store.
- Layout: two columns on desktop, one column with compact rows on phone. The badge grid may scroll if it must, but the top four sections stay visible.
- No colour-only state: locked/unlocked uses text and a shape, not only grey vs gold.
- Profile values refresh when the screen opens; no per-frame polling.

### 2.7 Build presets

Three slots. A preset is a plan, not a save-state cheat.

Stored per slot:

| Field | Meaning |
| --- | --- |
| `name` | Optional label; default `SLOT 1`, `SLOT 2`, `SLOT 3`. |
| `order` | Skill node ids in intended purchase order. |
| `auto_pick` | Auto-Pick priority list. |
| `pact` | Selected pact id, or empty. |

UI:

- Add a `PRESETS` panel inside the skill tree or as a compact overlay opened from it; do not add a fourth main-menu page.
- Three slot cards, each showing name, node count, pact and a one-line summary.
- Buttons: `SAVE`, `LOAD`, `CLEAR`. Overwrite and clear ask for confirmation.
- `SAVE` stores the current plan, Auto-Pick priority and selected pact. It does not store currency, ranks, achievements or run state.
- `LOAD` applies the plan outside a run. It never buys a node and never spends Souls.
- Loading outside a run is allowed with 0 Souls; the plan simply waits.
- While a run is active, `SAVE`/`LOAD` are disabled with `FINISH THE RUN FIRST`.

Buy controls:

- `BUY NEXT` buys the next valid, unowned node in the preset order. One press, one purchase. It stops and reports if the node is unaffordable or its parent is missing.
- `BUY AFFORDABLE` buys nodes from the order while they are valid and affordable. It stops at the first unaffordable or invalid node; it does not skip ahead.
- Neither control buys rerolls, banishes, cards or pacts.
- `BUY AFFORDABLE` is a player action, not an auto-buy loop; it does not run every frame and does not survive closing the screen.

Validation:

- Drop unknown node ids.
- Drop nodes whose parent is not owned and not earlier in the order.
- Drop duplicate ids.
- If `auto_pick` is empty or unknown, fall back to the game default priority.
- If `pact` is locked or unknown, store `None` and show a warning; do not block the load.
- Loading a preset never resets the current tree. It sets the plan; the player still spends Souls to follow it.

Persistence:

- `presets` is an array of three dictionaries in the save.
- Old saves get three empty slots through the defaults merge.
- A corrupt slot is skipped; the other slots still load.
- Presets survive rebirth, restart and version updates.

---

## 3. Rules and edge cases

| Rule | Behaviour |
| --- | --- |
| Pacts unlock | After the first successful rebirth; existing saves with `rebirth_count >= 1` unlock immediately. |
| One pact | Selecting a pact replaces the old one; `None` is always available. |
| Pact change | Outside a run only. |
| Pact persistence | Survives rebirth and restart; unknown/locked ids clear to `None`. |
| Achievement backfill | Once on first load; only provable criteria; no toast spam. |
| Achievement resets | Never reset by rebirth or patch. |
| Preset load | Outside a run only; never spends; never buys. |
| Preset save | Stores plan, priority and pact only. |
| Rebirth preview | Read-only; same gain function as the real rebirth. |
| Rebirth confirm | Uses the real reset; preview cannot disagree. |
| Save migration | Additive keys; defaults merge; `.bak` fallback; no silent deletion. |
| Version display | `Balance.GAME_VERSION` shows `1.6.0` for the milestone; patches use `1.6.1`, `1.6.2`, etc. |

Specific interactions:

- Buying a keystone writes `keystones_seen`; this is the only achievement that needs a purchase hook, not a kill hook.
- `bosses_seen` records boss type ids; event bosses are recorded by the existing event boss path and also count for `event_bosses_both`.
- `total_elites` increments only for elite kills, not boss kills that are also elite. Do not double-count.
- A Golden Zombie escape does not count as a defeat and does not advance `golden_5`.
- A wave-60 achievement uses `highest_wave`, which already persists; no new wave stat is needed.
- If an old save has 11 base bestiary entries but no event fields, only the base achievement backfills; event achievements wait for play.

---

## 4. Technical design

### Data

| File | Change |
| --- | --- |
| `data/balance.gd` | New behaviour constants, achievement thresholds, pact values, preset limits; `GAME_VERSION = "1.6.0"` at release. |
| `data/skill_tree_database.gd` | Add branch identity lines and keystone behaviour metadata. Keep all 72 nodes and every existing stat. |
| `data/rebirth_database.gd` | Add the four pact ids, names, descriptions, bonus/cost text and validation rules; keep the 12 upgrades unchanged. |
| `data/achievement_database.gd` (new) | 20 definitions: id, group, name, criterion text, backfill rule, hidden flag. |
| `data/seasonal.gd` | Add a test-only date override path for `--date`; do not change the real window. |
| `autoload/game_state.gd` | Achievement checks, pact get/set, preset validation, rebirth preview data, new tracking fields. |
| `autoload/save_manager.gd` | Add defaults for achievements, pacts, presets, `total_elites`, `bosses_seen`, `keystones_seen`; keep schema v1 additive. |
| `scripts/game/player.gd` | Apply pact and keystone behaviours that belong to the player (overheal, shield break, regen suppression). |
| `scripts/game/game.gd` | Wave-clear effects, first-draft chest odds, skip values, pact run setup. |
| `scripts/game/zombie.gd` | Golden escape timer, elite spawn eligibility, elite death tracking hooks. |
| `scripts/ui/skill_tree.gd` | Branch identity header, keystone behaviour line, preset panel, buy controls. |
| `scripts/ui/rebirth_menu.gd` | Full preview: resets, keeps, next point, active pact. |
| `scripts/ui/main_menu.gd` | Profile entry point and pact state summary. |
| `scripts/ui/level_up.gd` | Gambler 2-card offer, DYNASTY chest-odds tag, Armory starting choice. |
| `scripts/ui/codex_overlay.gd` | Achievement/profile cross-links; keep Winterfest tab always present. |
| `scripts/ui/` new profile/preset scripts | Compact profile and preset panel; reuse existing panel style. |
| `scripts/debug/capture.gd` | `--meta` harness, `--date` hook, save/reload checks. |
| `project.godot` | Register any new autoload; bump display version if present. |
| `README.md`, `ROADMAP.md`, `PLAN-v1.6.md`, `PLAN-v1.5.md` | Documentation and version corrections. |

### Save shape

Keep schema version 1. Add only keys with defaults:

```json
{
  "achievements": [],
  "selected_pact": "",
  "presets": [{}, {}, {}],
  "total_elites": 0,
  "bosses_seen": [],
  "keystones_seen": []
}
```

Rules:

- `selected_pact` is a string; empty means `None`.
- `presets` is exactly three slots; a missing or extra slot is repaired, never trusted.
- Arrays are de-duplicated on load.
- Old saves receive defaults through `_merge_with_defaults`; do not renumber to schema 2 for an additive change.
- If a save is malformed, try `.bak`; if that fails, start fresh only after preserving the damaged file for diagnosis. Never silently delete progress.
- `--test-save` remains the only safe way to test migrations.

### APIs and signals

Suggested surface; names may change to match existing style:

- `GameState.achievement_unlocked(id) -> bool`
- `GameState.unlock_achievement(id) -> bool` (writes save, emits once)
- `GameState.check_achievements(source) -> Array` (event-driven; no per-frame call)
- `GameState.selected_pact() -> String` / `GameState.set_pact(id) -> Dictionary`
- `GameState.pact_available(id) -> bool`
- `GameState.save_preset(slot, order, auto_pick, pact) -> Dictionary`
- `GameState.load_preset(slot) -> Dictionary` (validated copy, never buys)
- `GameState.rebirth_preview() -> Dictionary`
- Signals: `achievement_unlocked(id)`, `pact_changed(id)`, `presets_changed()`.

All mutation goes through `GameState`; UI reads validated data and never edits `SaveManager.data` directly.

### Performance

- Achievement checks are event-driven: kill, wave clear, draft pick, purchase, load. No per-frame scan.
- Profile and preset panels draw only while open; no always-on labels.
- Cap the EXTINCTION blast at 8 per physics frame; use the existing spatial grid for the 95-unit query.
- FORTRESS uses one radius query and applies knockback; no damage pass, no new particle system per zombie.
- Pact effects change stats and rules, not entity counts. The 200/110 and 400/160 caps stay.
- Do not add a new per-frame allocation, physics body or draw pass for the meta layer.

---

## 5. Delivery slices

Each slice is one system, one polish pass and one verification run. A slice does not begin until the previous exit check passes.

| Slice | Work | Exit check |
| --- | --- | --- |
| **0. v1.5.2 patch** | `--date` test override, Winterfest boundary tests, README/roadmap/PLAN-v1.5 corrections, boss-rotation and Golden-escape documentation fixes. | Tests pass while Winterfest is live; docs agree; no v1.6 content. |
| **1. Rebirth preview** | Shared gain function, resets/keeps, next-point threshold, active-run and locked states. | Preview matches real rebirth on `--test-save`; no spending. |
| **2. Meta foundation** | Save fields, achievement database, backfill, profile, toasts. | v1.5.1 save loads with correct backfill; 20 achievements list; no power rewards. |
| **3. Branch identity** | Branch lines, eight keystone behaviours, detail-card text, feedback. | Each branch has a non-stat decision; all eight behaviours visible; wave-30 perf holds. |
| **4. Pacts** | Four pacts, unlock rule, selection UI, interactions, persistence. | Bonus and cost apply once per run; old saves unlock correctly; invalid ids clear. |
| **5. Presets** | Three slots, validation, save/load, BUY NEXT/BUY AFFORDABLE, confirmations. | Presets survive restart/rebirth; loading never spends; corrupt slot skips only itself. |

Slice 0 is a patch and may ship separately. Slices 1-5 form v1.6; do not call v1.6 done until all five pass and the release gate is checked.

---

## 6. Verification

### Commands

| Command or URL | What it proves | Expected |
| --- | --- | --- |
| `godot --headless --path . -- --smoke --test-save` | Parse, boot, full loop | `SMOKE_OK` |
| `godot --headless --path . -- --meta --test-save` | Meta fields, preview, pacts, presets, achievements | `META_OK` |
| `--date 2026-11-30` / `--date 2026-12-01` / `--date 2027-01-06` / `--date 2027-01-07` | Winterfest boundaries | off / on / on / off |
| `--weapons` | Weapon and evolution spread | No dominant weapon. |
| `--simlong --seed <n>` | Long-run balance | No AFK build. |
| `--bench30` or `?bench30=1` | Wave-30 browser performance | No worse than baseline. |
| `--stress` | 200-enemy stress | Stable frame time. |
| `--eventfest` / `--smoke --no-event` | Seasonal state | v1.5 behaviour unchanged. |
| `--test-save` | Save isolation | Real save untouched. |

### Save matrix

Test each of these with `--test-save`:

1. Fresh save -> defaults -> one run -> reload.
2. v1.5.1 save with no rebirth -> no pacts; achievements backfill only what is provable.
3. v1.5.1 save with one rebirth -> pacts unlocked; existing discoveries and stats preserved.
4. Save with an unknown pact id -> `None`; no crash, no lost fields.
5. Save with a corrupt preset slot -> other slots load; no crash.
6. Main save malformed, `.bak` valid -> `.bak` loads; the player is told.
7. Rebirth -> preview, reset and keeps match; achievements/pacts/presets survive.
8. Patch simulation: add the new fields to an old save, load, save, reload -> no drift.

### Manual checks

- Read the branch header and the eight keystone cards at 1280 x 720 and at phone width.
- Trigger each behaviour once in a real run; confirm the feedback is visible without covering the horde.
- Save and load a preset in the menu; confirm no Souls are spent and the plan is identical after restart.
- Open the profile, then return; no frame-rate drop while it is closed.
- Mute the game and confirm no new v1.6 state depends on audio.
- Play one full run with each pact; confirm the cost is felt and the bonus is worth it.

### Release gate

- Loop, fairness, performance, readability, saves, platforms, docs and scope pass.
- `Balance.GAME_VERSION` is `1.6.0`; README, roadmap and in-game display agree.
- `PLAN-v1.5.md` no longer claims Krampus at 10/30 or Frost at 20/40.
- README no longer says the off-season event hub/tab disappears cleanly.
- README no longer says the Golden Zombie escapes after 7 seconds or 850 distance.

---

## 7. Risks and mitigations

| Risk | Why it matters | Mitigation |
| --- | --- | --- |
| Power creep | Eight keystone behaviours can trivialise bosses. | Tune against one wave-30 and one boss run per branch; remove any behaviour that makes a boss trivial. |
| Menu overload | Profile, achievements, pacts and presets can become four screens of noise. | Keep profile and presets compact; reuse Codex language; no fourth main-menu page. |
| Save drift | New fields can fail to merge or backfill. | Add defaults, test real v1.5.1 saves, keep `.bak`, never renumber for an additive change. |
| Achievement farming | Bad criteria reward idle time or exploits. | Use active-play criteria only; no play-time or AFK goals. |
| Pact dominance | One pact can become always correct. | Test each pact with each branch; a pact that is always right is a bug. |
| EXTINCTION frame spikes | Many crit kills can create many blasts. | Cap 8 blasts per physics frame; no chain; measure with `--stress`. |
| Preset confusion | Players may think `LOAD` buys the plan. | Copy says `LOAD PLAN - DOES NOT BUY`; loading never spends; no auto-loop. |
| Backfill spam | Twenty toasts can bury the HUD. | One summary toast on backfill; queue during play; coalesce same-frame unlocks. |

---

## 8. Patch lane v1.6.1+

Patch releases are fix-only. Allowed:

- an achievement that fails to unlock or backfills incorrectly;
- a pact or preset that spends Souls, corrupts a run or persists when it should not;
- rebirth preview text that disagrees with the real reset;
- save migration bugs, crashes on load, or `.bak` failures;
- performance regressions and unreadable UI caused by the new systems;
- text, layout and control-hint fixes.

Not allowed:

- new pacts, achievements, preset slots, cards, bosses, biomes or skill nodes;
- boss rotation or draft pool changes;
- a save-schema rewrite that cannot merge;
- a balance change that invalidates an active run.

Version sequence after v1.6: `v1.6.1`, `v1.6.2`, `v1.6.3`, and so on. Never reuse a number. If a fix needs new content, it waits for v1.7 or a later named milestone.

---

## 9. Open questions

1. **Are all eight behaviours worth their complexity?** Cut any that cannot be explained in one sentence in the detail card.
2. **Is `+20%` the right APEX value?** Start there; adjust with a boss run, not with a spreadsheet alone.
3. **Should DYNASTY rerolls keep chest odds?** The plan says yes for the first offer; confirm it is readable and not exploitable.
4. **Does Nomad suppress regeneration cards or hide them?** Plan: keep them, mark them `SUPPRESSED`, and let the player decide.
5. **Should the profile badge grid scroll or paginate?** Scroll only if the top four sections stay visible.
6. **Is three preset slots enough?** Start with three; more slots become bookkeeping without a stronger plan.
7. **Should achievements be hidden until earned?** Names can be visible; criteria can be visible; no secret achievements in v1.6.

---

## 10. Files likely to change

| File | Likely change |
| --- | --- |
| `data/balance.gd` | Constants, thresholds, version string. |
| `data/skill_tree_database.gd` | Branch identity, keystone behaviour text/metadata. |
| `data/rebirth_database.gd` | Pacts and descriptions. |
| `data/achievement_database.gd` (new) | 20 achievement definitions. |
| `data/seasonal.gd` | `--date` test hook; real window unchanged. |
| `autoload/game_state.gd` | Checks, preview, pacts, presets, save fields. |
| `autoload/save_manager.gd` | Defaults merge and migration guards. |
| `scripts/game/player.gd` | Player-owned pact/keystone effects. |
| `scripts/game/game.gd` | Run setup, wave-clear effects, first draft, skips. |
| `scripts/game/zombie.gd` | Golden timer, elite eligibility, boss/elite death tracking. |
| `scripts/ui/skill_tree.gd` | Branch header, behaviour line, presets, buy controls. |
| `scripts/ui/rebirth_menu.gd` | Full preview and pact selection. |
| `scripts/ui/main_menu.gd` | Profile entry, pact summary. |
| `scripts/ui/level_up.gd` | Gambler/DYNASTY/Armory offers. |
| `scripts/ui/codex_overlay.gd` | Achievement/profile links; seasonal tab always present. |
| `scripts/ui/profile_overlay.gd` (new) | Compact profile and badge grid. |
| `scripts/ui/preset_panel.gd` (new) | Three slots, save/load/clear, buy controls. |
| `scripts/debug/capture.gd` | `--meta`, `--date`, migration checks. |
| `project.godot` | Autoload and display version if needed. |
| `README.md`, `ROADMAP.md`, `PLAN-v1.6.md`, `PLAN-v1.5.md` | Documentation, links and corrections. |

---

## 11. Documentation fixes in this milestone

Slice 0, not v1.6 content:

- **Winterfest date window is December 1 - January 6 local time.** The off-season event hub and WINTERFEST tab remain visible; the hub's `ENTER FROSTFALL` button is disabled and reads `RETURNS DEC 1`; the tab reads `OFF SEASON`. README corrected; it no longer says they disappear cleanly.
- **Golden Zombie escapes after 7 seconds.** `escape_distance: 850.0` exists in balance data but is not used by `zombie.gd`; do not document a distance rule as if it were live.
- **All eight base keystones already exist in v1.5.1.** v1.6 adds behaviours; it does not add the keystones.
- **Pacts unlock after the first successful rebirth.** Existing saves with at least one rebirth unlock immediately; no extra dialog is required.
- **Armory is a chest-quality card choice, not a literal draft object.** Wording should match the chest card offer.
- **BLOODBOUND and FORTRESS trigger wording must match the code.** BLOODBOUND is overheal up to a 30-point shield; FORTRESS triggers when a hit depletes the shield, not merely when the shield is hit.
- **Boss rotation and wave tables in README and plan must agree with `data/balance.gd`.** Use the exact rotation stated at the top of this plan.

---

## 12. Definition of done

v1.6 is done when:

1. A returning player can explain branch, pact and plan in one sentence.
2. Each branch has at least one non-stat decision; all eight behaviours are visible and testable.
3. All four pacts work, are saved, and have a real cost.
4. The rebirth preview matches the real result, including the next point.
5. All 20 achievements unlock correctly; backfill does not spam or invent progress.
6. Three presets save and load without spending or corrupting.
7. Old saves load; no progress is silently lost.
8. Wave-30 performance is no worse than v1.5.1; low-end mode still works.
9. `--smoke`, `--meta`, `--date`, `--weapons`, `--simlong` and `--bench30` pass.
10. README, roadmap, plan and version display agree.
