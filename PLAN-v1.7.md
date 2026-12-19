# v1.7 - Lobby & Access

**Status:** shipped as v1.7.0.
**Builds on:** v1.6.2 - Meta 2.0
**Roadmap:** [ROADMAP.md](ROADMAP.md) revision 6
**Theme:** the game should be pleasant to sit in before the first wave, and usable by everyone who can play it.
**Player promise:** the front door explains what your next run will be, and every switch that makes the game comfortable is one click from that front door.
**Release naming:** v1.7 is the named milestone. v1.7.1 and later are fix-only patches and may not add content.

---

## 1. Goals and success

### Goals

1. **Replace the menu, not repaint it.** A lobby with four panes, a persistent briefing rail and a side panel that answers "what happens if I press Play?".
2. **Access is a first-class feature.** Reduced motion, colourblind-safe signal mode, text scaling and audio mixes are shipped surfaces with saves, not a README paragraph.
3. **The lobby remembers.** Recent runs, the closest achievement and the next-run forecast are on screen before the run starts.
4. **Nothing new to shoot.** No new cards, enemies, bosses or biomes. v1.7 is presentation and access over the existing game.
5. **Balance is untouched by comfort.** Every access switch is provably cosmetic.

### Success criteria

- The main scene is a four-pane lobby with keyboard paging and a live side panel. Verified by `--lobby`.
- Eighteen new player-facing things ship (listed in section 2).
- Reduced motion actually stops shake, snowfall and lobby drift, not just a checkbox.
- Signal mode removes colour-only meaning from draft cards, damage numbers and lobby toggles.
- Text scales 100 / 115 / 130% and survives a restart.
- Three audio mixes write real volume values and persist their name.
- The last five runs are recorded, saved, and shown newest-first.
- Access settings change **zero** gameplay stats. Asserted in `--lobby`.

### Out of scope

- No new weapons, evolutions, enemies, bosses, biomes, pacts or skill nodes.
- No controller remapping, no full colourblind palettes, no screen reader.
- No online anything. The lobby is local and offline like the rest of the game.

---

## 2. What shipped (eighteen things)

| # | Feature | Where |
|---|---------|-------|
| 1 | **Survivor Lobby** - nav rail, four in-place panes, page hotkeys | `main_menu.gd` |
| 2 | **Next Run briefing panel** - souls, RP, pact, first boss, start level, rerolls/banishes | `GameState.next_run_briefing()` |
| 3 | **Run history** - last five runs, newest first, saved | `GameState.record_run_history()` |
| 4 | **Closest-goal readout** - the achievement you are nearest to, with a bar | `GameState.closest_goal()` |
| 5 | **Reduced Motion** - master switch for shake, snowfall and lobby drift | `GameState.reduced_motion()` |
| 6 | **Signal Mode** - tier text on cards, `CRIT` on damage numbers, worded toggles | `GameState.signal_mode()` |
| 7 | **Text scaling** - 100 / 115 / 130% for lobby titles and subtitles | `GameState.ui_text_scale()` |
| 8 | **Audio mixes** - Loud / Standard / Quiet, real values | `GameState.apply_audio_preset()` |
| 9 | **Skippable flourishes** - banners become toasts, dismissable early | `hud.gd` |
| 10 | **Quick-access chips** - Motion / Signal / Text on the play page | `main_menu.gd` |
| 11 | **Keyboard lobby** - `1`-`4` panes, `TAB` cycles, `C` codex, focus ring | `main_menu.gd` |
| 12 | **Balance audit + orbit crit fix** - see section 6 | `player.gd`, `capture.gd` |
| 13 | **High Contrast** - one multiplier thickens every panel, card, pill and bar in the lobby, HUD and overlays | `ui_kit.gd`, `game_state.gd` |
| 14 | **UI sounds switch** - menu blips and page ticks can be silenced without touching the mixer | `main_menu.gd` |
| 15 | **Per-biome bests** - the highest wave reached in each biome, saved and charted on RECORDS | `GameState.biome_bests()` |
| 16 | **Time played** - lifetime clock across every finished run | `GameState.playtime_string()` |
| 17 | **Day streak** - consecutive days with a finished run, date-guarded so ten runs still count once | `GameState.day_streak()` |
| 18 | **Comfort & Access section** - the same switches, reachable mid-run from the pause settings | `settings_menu.gd` |

**Second wave (13-18)** landed after the first pass proved the lobby shape. Every one of them is presentation or bookkeeping over existing systems: no new cards, enemies or numbers. The two records features write on run end inside `record_run_history()`, which is the one function every finished run passes through, so there is no second code path to drift.

### The bug pass before release

Every defect below was found and fixed while verifying the eighteen features, and every one of them has a check in the `--lobby` harness so it cannot come back quietly.

| Defect | Cause | Fix |
| --- | --- | --- |
| One OPTIONS card painted past the content column | `size` assigned before `custom_minimum_size`, so Godot clamped it to the 320px build width | Minimum assigned first at all four sizing sites; the harness fails on any card that spills |
| RECORDS showed one run fewer than was recorded | The pane cached the history and only refreshed it on page switches | The history is re-read at draw time |
| Menu text size in the pause settings did nothing at 100% | The cycle expression mapped 1.0 to 1.0 | Ascends 100 -> 115 -> 130 -> 100, and the harness presses the real button |
| UI sounds switch only silenced the lobby | Sixteen call sites each checked the setting | The gate moved into `AudioManager.play()`, the choke point every screen uses |
| High contrast did not reach open screens | `get_theme()` cached one Theme object built with the old contrast | `UiKit.refresh_theme()` rebuilds that same object in place |
| TAB and 1-4 left focus on a hidden card | `_set_page()` never moved focus | Keyboard paging focuses the first card of the pane it opens |
| The options footer always claimed motion was reduced | The default sentence was the reduced-motion one | `_options_note()` covers all four switch combinations |
| A hand-edited save could crash RECORDS | `int()` on a non-numeric JSON value | `_to_int()` coercion on every stored number the pane reads |

### The sizing fix found during the second wave

Cards were positioned with `size = ...` before `custom_minimum_size = ...`. Godot clamps an assigned `size` up to the current minimum, so a card that was built at 320x78 kept that width on the first layout pass while its neighbours shrank: the OPTIONS pane drew one card 90px past the content column. Setting the minimum first fixes it. The `--lobby` overflow assertion now catches the whole class of bug, and all four sizing sites are ordered minimum-then-size.

---

## 3. The lobby

### Shape

```
top bar        logo - title - version / save state
rail (172px)   1 PLAY  2 PREP  3 RECORDS  4 OPTIONS  + profile, credits
content         page header, then a card grid per pane
side panel      NEXT RUN briefing, then NEXT GOAL, then the event tile
footer          key hints
```

### Panes

- **PLAY** - hero Play card; How to Play; Build Codex; a Motion / Signal / Text chip row; the run-loop strip; last run.
- **PREP** - hero Begin Run card; Skill Tree; Rebirth & Pacts; Winterfest; How to Play; a three-tile run forecast.
- **RECORDS** - career grid, the five-run history table, Profile and Codex cards.
- **OPTIONS** - three audio mixes across the top, then toggles, then All Settings / Credits / Quit.

### Rules

- The side panel is **cached**. `next_run_briefing()` calls `compute_stats()`; it refreshes on `meta_changed`, `settings_changed` and `pact_changed`, never per frame.
- A card exists once and declares its pages. Switching pane toggles `visible`; it never rebuilds nodes.
- `_layout()` early-returns unless the design size changed or `_dirty` is set, so resizing is the only thing that pays layout cost.
- `buttons[0]` remains the primary Play button; the capture harness depends on it.
- Compact layout (touch or a small viewport) stacks the cards and drops the rail and side panel.

---

## 4. Access design

### Reduced motion

One switch, three consumers:

- `player.gd` - camera shake is forced to zero, over and above the shake slider.
- `snowfall.gd` - the winter overlay hides itself.
- `main_menu.gd` - the drifting spores freeze in place rather than disappearing, so the lobby still looks alive.

### Signal mode

Nothing may be carried by colour alone:

- Draft cards print `TIER n/5` next to the rarity pips.
- Damage numbers print `CRIT` instead of `!`.
- Lobby toggles read `ON` / `OFF` in text and in colour.

### Text scaling and audio

- Scaling applies to lobby card titles and subtitles through a `Title` / `Subtitle` node contract, clamped to 1.0-1.3.
- Quiet is music 0.32 / sfx 0.60, Loud is 0.75 / 1.00, Standard is the `Balance` defaults. The preset name is saved so the lobby can print `SELECTED`.

---

## 5. Save shape

Additive only. `_merge_with_defaults` backfills every old save.

```gdscript
{
  "run_history": [],          # up to 5 objects, newest first
  "total_chests_opened": 0,
  "biome_bests": {},          # biome id -> highest wave, normalised keys
  "total_play_seconds": 0,
  "day_streak": 0,
  "last_play_day": "",
  "settings": {
    "reduced_motion": false,
    "signal_mode": false,
    "ui_scale": 1.0,
    "flourishes": true,
    "audio_preset": "standard",
    "high_contrast": false,
    "ui_sounds": true,
  },
}
```

A history entry is `{wave, souls, biome, time, level, cause, bosses, stamp}`. `_sanitize_history()` caps the list at five, drops non-dictionaries and coerces every field, so a hand-edited save cannot break the RECORDS pane.

---

## 6. Balance

### Audit

`--weapons --test-save` measures per-source damage share for four builds. Findings:

- Ranged sources are healthy in a maxed build: burn ~31%, chain ~29%, bullet ~21%, explosive ~19%.
- Orbit sat at roughly **1%** of a maxed build while being **80-96%** of a blade-only build. Root cause: blades were the only damage source that could not crit, so they fell off a cliff exactly when crit stats came online.
- The harness itself was lying about melee weapons: it spawned dummies on the 790px ring, outside every blade radius. Fixed by placing them inside weapon reach.

### Change

1. **Orbit blades can crit.** `player.gd` rolls `crit_chance` / `crit_mult` for the blade tick, matching every other damage source. The evolved Sawblade is unchanged in radius and multiplayer, so its ceiling is intact; the mid-game floor rises.

No spawn rate, HP curve, XP curve or soul value was changed in v1.7. The measured spread did not justify it, and a patch is the wrong place to guess.

---

## 7. Verification

```
godot --headless --path . -- --lobby   --test-save   # LOBBY_OK
godot --headless --path . -- --smoke   --test-save   # SMOKE_OK
godot --headless --path . -- --meta    --test-save   # META_OK
godot --headless --path . -- --date                  # seasonal
godot --headless --path . -- --weapons --test-save   # per-source dps
godot --headless --path . -- --capture               # screenshots
```

`--lobby` checks: every pane shows cards, no card paints past the content column, hotkeys route through the same setter, toggles persist, text scale walks 100 -> 115 -> 130 -> 100, quiet mix writes 0.32, history caps at five and survives a save round-trip, biome bests and lifetime time survive a save round-trip, high contrast raises and then restores the shared multiplier, the in-run settings screen builds with a Comfort & Access section whose two cycling rows update both the setting and their own label, the briefing is populated, and **no access setting moves a gameplay stat**.

### Release gate

- `LOBBY_OK`, `SMOKE_OK`, `META_OK` on a clean save and on an old save.
- The lobby renders at 1280x720 and stacks on touch.
- Version string agrees across `balance.gd`, the lobby top bar, README and ROADMAP.

---

## 8. Risks

| Risk | Mitigation |
|------|------------|
| The briefing calls `compute_stats()` every frame | Cached; refreshed only on meta/settings/pact changes |
| A rebuilt menu breaks the capture harness | `buttons[0]` contract kept; `--lobby` covers the new surface |
| Text scaling breaks card layouts | Clamped to 1.3 and only applied to two label roles |
| Access switches quietly buff the player | Asserted by comparing `compute_stats()` before and after |
| History grows without bound | Capped at five in both write and sanitise paths |

---

## 9. Files changed

- `scripts/ui/main_menu.gd` - rewritten as the lobby
- `scripts/debug/capture.gd` - `--lobby` harness, honest weapon dummies
- `autoload/game_state.gd` - history, biome bests, lifetime time, day streak, briefing, goal, access getters, audio presets
- `autoload/save_manager.gd` - new defaults, `_sanitize_history()`
- `scripts/ui/ui_kit.gd` - `contrast` multiplier shared by `box()` and `_sb()`
- `scripts/ui/settings_menu.gd` - Comfort & Access section, `_choice_row()`
- `data/balance.gd` - version 1.7.0
- `scripts/game/player.gd` - shake respects reduced motion, blades crit
- `scripts/game/damage_number.gd` - `CRIT` in signal mode
- `scripts/ui/upgrade_card.gd` - `TIER n/5` in signal mode
- `scripts/ui/hud.gd` - flourishes toggle, `skip_banner()`
- `scripts/ui/snowfall.gd` - hidden under reduced motion
- `project.godot`, `README.md`, `ROADMAP.md`

---

## 10. Definition of done

- Eighteen features shipped and listed above.
- Four panes, keyboard navigation, side panel and quick chips all live.
- `LOBBY_OK`, `SMOKE_OK` and `META_OK` pass on a clean and an old save.
- Balance audit recorded; the one evidenced change is in.
- README, ROADMAP and version strings agree at 1.7.0.
