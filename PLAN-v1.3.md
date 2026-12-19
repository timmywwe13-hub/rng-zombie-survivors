# v1.3 - Bestiary: build plan

Status: implemented and verified in v1.3. All 12 shipping ideas are in the build; `ROADMAP.md` is updated.

Verification: `--smoke`, `--sim`, `--simlong` (wave 40), `--combat` (every enemy type at wave 20),
`--gallery`, `--stress` (201 zombies), `--perf` (wave 31: 7.05 ms avg, 9.27 ms p95), and a Web
release export all complete without script errors. Save migration is covered by
`SaveManager._merge_with_defaults()`; the discovery list defaults to the base roster.

## Goal

Each wave teaches one answer. A new enemy is readable within two seconds, and a first-time player can name its counter.

## The 15 ideas

These are the 15 new things to add to the game. Twelve ship in v1.3; three are deliberately staged so the content release stays shippable.

| # | Idea | Player-facing | Ships in |
| --- | --- | --- | --- |
| 1 | **Bulwark** | Shielded front. Flank it, orbit it, or blast it. | 1.3 |
| 2 | **Burrower** | Dives under, telegraphs with a dust ring, erupts beside you. | 1.3 |
| 3 | **Shrieker** | Hastes the horde until you kill it. Priority target. | 1.3 |
| 4 | **Volatile** elite | Explodes on death. Do not kill it in your face. | 1.3 |
| 5 | **Hive** elite | Splits into runners when it dies. | 1.3 |
| 6 | **Plated** elite | Carries a Bulwark plate; same flank rule. | 1.3 |
| 7 | **Siege Warden** | Boss 2. Telegraphed ember lanes cut the arena. | 1.3 |
| 8 | **Ash Yard** | Warm biome with timed ember vents. | 1.3 |
| 9 | **Bestiary tab** | Silhouettes, counters, and discovery state. | 1.3 |
| 10 | **New-enemy callout** | One-line tell the first time a species appears. | 1.3 |
| 11 | **Sunder Rounds** | Card that pierces shields and punishes armor. | 1.3 |
| 12 | **Boss intro card** | Name plus a one-line tell for each boss. | 1.3 |
| 13 | **Discovery rewards** | First kill of a species pays a small soul bounty. | 1.3.x |
| 14 | **Apex modifiers** | After wave 30, elites can roll two modifiers. | 1.3.x |
| 15 | **Dash** | Short i-frame dodge on a cooldown. | 1.4 |

Why these: every v1.3 idea adds a readable enemy, gives it a counter, or makes the counter legible. Ideas 13-15 are economy, long-run scaling, and mobility. They are good, but they do not belong in a bestiary content release.

## What the code already gives us

- Enemy stats are data-driven in `Balance.ZOMBIE_TYPES`, but behavior is still keyed by string: `type_key == 'spitter'`, `'exploder'`, `'boss'`, `'golden'` in `scripts/game/zombie.gd`.
- Zombie art is one baked atlas quad. `autoload/art_cache.gd` has a fixed `ZOMBIE_VARIANTS` list; `zombie_region()` returns an empty rect for a type that is not in it, and `zombie.gd::_draw()` silently returns. A new enemy with no atlas entry is invisible.
- `scripts/game/bullet.gd` passes the travel direction into `take_damage(..., hit_dir)`, which is exactly what a frontal shield needs. It ignores the return value, so a blocked hit needs its own flag.
- Bullets find targets through `game.query_zombies`. Auto-aim and chain use `get_nearest_zombie*`. Orbit, shockwave, and explosions iterate the grid directly. An untargetable state must be enforced in all of them, not just in one query.
- The boss is hardwired: `is_boss` is `type_key == 'boss'`, the banner text is fixed in `game.gd`, and there is one `boss_ref`.
- Pooling already exists for zombies, bullets, gems, souls, and damage numbers. The performance pass should profile before adding another pool.
- The debug harness is broken: `scripts/debug/capture.gd` dispatches `--gallery` and `--stress` to `_gallery` and `_stress`, but neither function exists.
- `export_presets.cfg` already has a Web preset (`build/web/index.html`, `variant/thread_support=false`). The 60 FPS web target is testable; do not plan around threads.
- `SaveManager._merge_with_defaults()` adds new keys to old saves. A new array key is safe, but a default of `[]` would show every enemy as undiscovered to veterans. Seed the default with the base roster instead.

## Release shape

- **v1.3:** ideas 1-12. Theme: Bestiary.
- **v1.3.x:** ideas 13-14. Theme: rewards and long-run mutations.
- **v1.4:** idea 15. Dash belongs with the input/accessibility work already planned for v1.4.

## Slices

Each slice is one system plus one verification run. New content must stay within 10% of the Slice 0 frame time at wave 30.

### Slice 0 - Harness and baseline (no gameplay)

Files: `scripts/debug/capture.gd`, `scripts/game/game.gd`.

1. Implement `_gallery()` and `_stress()`, or remove their dispatch. Prefer implementing:
   - `_gallery`: spawn every `ZOMBIE_TYPES` entry, normal and elite, at fixed positions; add a `debug_spawn_enemy(type, elite)` hook; screenshot each row at 1x and 3x.
   - `_stress`: fill to `ZOMBIE_CAP` and `BULLET_CAP`, run 20 s at 4x, print `STRESS_RESULT` with counts and frame time.
2. Extend `_perf()` to print a fixed-seed sample at waves 10, 20, and 30: `Performance.TIME_PROCESS`, `RENDER_TOTAL_DRAW_CALLS_IN_FRAME`, node count, zombies, bullets, and FPS.
3. Add `--seed=N` handling in `game.gd::_ready()` before `randomize()` so runs are comparable.
4. Record the baseline numbers in this file. Note: perf must run in a window. `--headless` has no renderer and its FPS is meaningless.

Verify: `--gallery` and `--stress` exit 0; baseline table filled in.

### Slice 1 - Data-driven enemy behavior (no new content)

Files: `data/balance.gd`, `scripts/game/zombie.gd`, `scripts/game/game.gd`.

1. Add to each `ZOMBIE_TYPES` entry: `behavior` (`chase`, `ranged`, `exploder`, `boss`, `golden`, `support`, `burrow`), `targetable`, `shield_arc`, `is_boss`, `counter`.
2. Replace string checks in `zombie.gd` with `data.behavior` / `data.is_boss`. Keep `shape` and color lookup unchanged.
3. In `game.gd`, derive the boss banner from `data.name` instead of the literal `BOSS: ALPHA BRUTE`.
4. Verify behavior parity with a fixed seed: `--sim` produces the same wave, kills, level, and evolutions before and after.

Verify: same-seed `--sim` diff is empty.

### Slice 2 - Bulwark and Sunder Rounds

Files: `autoload/art_cache.gd`, `scripts/game/entity_art.gd`, `data/balance.gd`, `scripts/game/zombie.gd`, `scripts/game/bullet.gd`, `data/upgrade_database.gd`, `autoload/game_state.gd`.

1. Add `bulwark` normal and elite to `ZOMBIE_VARIANTS`; add `_draw_bulwark` and a `zombie_shape` case. Broad body, bright front plate.
2. Data: 90 HP, 46 speed, 12 damage, 7 XP, 25 radius, steel-blue, `from_wave 6`, `shield_arc: 2.0` radians, counter text `Flank it - the front plate eats bullets.`
3. In `zombie.gd`, track `facing` from movement. In `_take_damage_internal`, block a `source == 'bullet'` hit when `hit_dir.dot(facing) <= -cos(arc * 0.5)`. Set `blocked_this_hit`, emit a `blocked` spark signal, and skip damage and status.
4. In `bullet.gd`, if `z.blocked_this_hit`, skip burn, slow, explosive, and chain, then retire. A blocked bullet is consumed; that is the point.
5. Draw the front plate as an arc rotated to `facing`, with a brighter flash on block. The atlas body stays a single quad.
6. `Sunder Rounds`: add `sunder` to `BASE_STATS` and `compute_stats`, plus a card with `sunder_add: 0.25`. Any stack ignores the shield arc and adds `(1 + sunder)` damage to shielded enemies. Add a `format_effect` label and put it in the auto-pick list.

Verify: gallery row; a scripted test hits a Bulwark from the front (0 damage, spark) and from the side (damage); sim runs clean.

### Slice 3 - Burrower

Files: `autoload/art_cache.gd`, `scripts/game/entity_art.gd`, `data/balance.gd`, `scripts/game/zombie.gd`, `scripts/game/game.gd`, `scripts/game/bullet.gd`.

1. Atlas variants and draw: low, wide body with heavy claws.
2. Data: 40 HP, 120 speed, 10 damage, 6 XP, 18 radius, `from_wave 9`, `burrow_time 1.2`, `erupt_radius 70`, `erupt_damage 18`, `burrow_cooldown 4.0`.
3. State machine: surface chase, burrow on cooldown when within 240 px, move under the player while `targetable = false`, dust ripple telegraph for 0.35 s, erupt with damage and a ring. Surface again on a cooldown.
4. Enforce untargetable in one place plus every consumer: `take_damage` early-out, both `get_nearest_zombie*` helpers skip it, `_refresh_player_target` drops it, bullets skip it, and orbit/shockwave/explosion/chain skip it. Add one shared `is_targetable(z)` helper rather than six copies.

Verify: a harness asserts no damage from bullet, explosion, orbit, chain, or shockwave while burrowed; the dust ring is visible before the eruption; sim clean.

### Slice 4 - Elite modifiers

Files: `data/balance.gd`, `scripts/game/zombie.gd`, `scripts/game/game.gd`.

1. Add `ELITE_MODIFIERS` data: `volatile` (from wave 11), `hive` (14), `plated` (16). One modifier per elite, one roll after the elite roll, max 6 modified spawns per wave.
2. `zombie.modifier` plus a drawn marker unique by shape, not color alone: volatile spikes, hive hex ring, plated front plate.
3. Volatile death calls the existing exploder blast path with modifier numbers. Hive spawns 2 non-elite runners before the dying zombie returns to the pool, respects `alive_cap`, and marks them `no_souls`. Plated reuses the shield arc.
4. Clear the per-wave modifier counter in `_setup_wave`.

Verify: `--mods` forces each modifier; kill 50 modified elites in a stress run with no pooled-node errors; sim clean.

### Slice 5 - Shrieker

Files: same art and data files, `scripts/game/zombie.gd`, `scripts/game/game.gd`, `autoload/audio_manager.gd`.

1. Data: 35 HP, 70 speed, 0 contact damage, 16 radius, `from_wave 13`, `behavior: support`, `aura_radius 280`, `aura_haste 0.35`.
2. It keeps its distance, pulses a ring on a 0.5 s tick, and grants nearby zombies `haste_timer`/`haste_amount`. `effective_speed()` multiplies by it. A scream every 6 s calls a small pack.
3. Add a short shriek cue via the existing `_synth` helper; do not add an audio asset.

Verify: sim with Shriekers forced on; the horde clear time increases measurably, and killing the Shrieker removes the buff.

### Slice 6 - Siege Warden and boss intro

Files: `data/balance.gd`, `scripts/game/zombie.gd`, `scripts/game/game.gd`, `scripts/ui/hud.gd`, new `scripts/game/hazard_field.gd`.

1. `BOSS_ROTATION := ['boss', 'warden']`; slot is `wave / BOSS_EVERY_WAVES`; Alpha Brute at 10/30, Siege Warden at 20/40. Generalize `_spawn_boss`, `boss_ref`, and the banner.
2. Warden data: 2600 HP, 45 speed, 22 damage, 220 XP, 58 radius, `is_boss: true`, `behavior: boss_warden`.
3. Warden pattern: every 7 s, two telegraphed ember lanes through the player, 1.5 s warning, 3 s active, cap 2. Damage ticks twice per second. This needs a small `HazardField` node (lanes plus biome vents), instantiated from `game.gd` so no scene edit is needed.
4. Boss intro: banner with the boss name plus a one-line tell toast (`Ember lanes: step out of the glow`). This is idea 12 and is a HUD-only change.

Verify: `debug_spawn_boss` for both bosses; gallery screenshot; perf versus Slice 0.

### Slice 7 - Ash Yard

Files: `data/balance.gd`, `autoload/game_state.gd`, `scripts/game/arena.gd`, `scripts/game/hazard_field.gd`, `scripts/game/game.gd`.

1. `BIOMES` data with one alternate palette: ash floor tint, warm border, ember accent.
2. `GameState.start_run()` picks `run['biome']` once per run. Arena reads it for border and tint. If a tint reads muddy, bake a second arena tile instead of stacking overlays.
3. Six fixed vent positions per run, 1 s ring telegraph, 0.6 s active, 6 s cycle. Vents start at wave 4 and are capped at six. Reuse `HazardField` from Slice 6.

Verify: palette screenshot; perf with vents active; vents never spawn under the player start.

### Slice 8 - Bestiary and first-sight callout

Files: `autoload/save_manager.gd`, `autoload/game_state.gd`, `scripts/game/game.gd`, `scripts/ui/codex_overlay.gd`.

1. `SaveManager.DEFAULTS['discovered_enemies']` starts as the base roster: walker, runner, tank, spitter, exploder, boss, golden. Old saves merge to the same base; nothing is lost and veterans do not see an empty book.
2. In `_create_zombie`, if the type is not in the list, append it, save on a short debounce (not per spawn), and show `NEW: BULWARK - FLANK IT` for 1.2 s. Also record modifiers and the Warden under their own ids.
3. Codex becomes three tabs: SYNERGIES, EVOLUTIONS, BESTIARY. Update the label array, `tab` clamp, `_set_tab` clamp, and keyboard tab logic (the current code assumes two tabs). Undiscovered entries are silhouettes with `???`; discovered entries show name, counter line, and first-seen wave.
4. Keep the Bestiary read-only. Discovery rewards (idea 13) stay in v1.3.x.

Verify: load an old save; base roster is discovered and no progress changes; capture the tab; a new type appears exactly once.

### Slice 9 - Performance pass

Files: measured, not guessed.

1. Profile first. Likely costs: `zombies.find` on every death, `bullets.find` on every retire, `grid.query_circle` allocations, the separation pass, per-zombie HP bars, and elite auras.
2. Targets: 60 FPS at wave 30 at 1x and 3x on desktop; 60 FPS on the Web export at 1x. Since the Web preset has `thread_support=false`, do not rely on worker threads.
3. Keep new content under 10% added frame time at wave 30. If a slice breaks the budget, cut its FX or spawn weight before adding a pool.

Verify: before/after table against Slice 0.

### Slice 10 - Ship

1. Bump `project.godot` `config/version` and `Balance.GAME_VERSION` to `1.3`. The menu already reads `Balance.GAME_VERSION`.
2. Update `ROADMAP.md`: mark v1.3 shipped, set the current release header, move v1.4 up.
3. Run `--sim`, `--simlong`, `--perf`, `--gallery`, `--stress`; export Web; check an old save.
4. Keep the `Capture` autoload. It is inert without a flag; removing it would break the harness.

Verify: all harnesses exit 0; no new errors in the log; save loads.

## Wave schedule

| Wave | New thing | Tell |
| --- | --- | --- |
| 4 | Ash Yard vents (if biome rolled) | Orange ring on the floor |
| 6 | Bulwark | Wide body, bright front plate |
| 9 | Burrower | Dust ripple, then a ring |
| 11 | Volatile elite | Spiked aura |
| 13 | Shrieker | Pulsing ring, horde speeds up |
| 14 | Hive elite | Hex ring |
| 16 | Plated elite | Front plate on an elite |
| 20 | Siege Warden | Boss bar, ember lanes |
| 30+ | Apex modifiers (1.3.x) | Two marker rings |

## Commands

Use the Godot 4.7 binary, not whatever `godot` resolves to.

```
<godot4.7> --path . -- --gallery
<godot4.7> --path . -- --perf --seed=1234
<godot4.7> --path . -- --stress
<godot4.7> --path . -- --sim
<godot4.7> --path . -- --simlong
<godot4.7> --headless --path . -- --sim   # logic only, no perf
```

## Risks and guards

- **Invisible enemy:** a new type without an atlas variant draws nothing and logs nothing. Add a startup assert that every `ZOMBIE_TYPES` key has a variant.
- **Untargetable leaks:** one missed path means bullets vanish into a buried Burrower. Central helper plus the harness test above.
- **Boss hardcodes:** the Alpha's slam is boss-shaped. The Warden needs its own behavior branch, not a copy with new numbers.
- **Death-time spawns:** Hive children must spawn before the dying zombie is returned to the pool.
- **Save write spam:** discovery must not `save()` on every spawn.
- **Wrong perf environment:** headless FPS is not a render measurement.
- **Atlas width:** 19 variants at 144 px is 2736 px wide. Fine for GL, but check the Web texture limit when adding more.

## Cut line

If the schedule slips, cut in this order and move the item to v1.3.x:

1. Shrieker (idea 3). The bestiary still has four new enemies.
2. Sunder Rounds (idea 11). Flanking is the primary Bulwark answer.
3. Boss intro card (idea 12). The banner name is still required; the tell line is not.

Do not cut: Bulwark, Burrower, the three modifiers, the Warden, Ash Yard, the Bestiary, or the save migration. Those are the release.

## Defaults chosen

- Warden at wave 20, alternating with Alpha Brute every 10 waves.
- Bestiary ships in v1.3.
- Ash Yard is chosen per run.
- Dash waits for v1.4.
- Apex and discovery rewards are v1.3.x.

Change any default before Slice 2 starts; after that, the wave schedule is wired into balance data.
