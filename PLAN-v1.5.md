# v1.5 - Winterfest

**Status:** shipped in the local build (2026-12-02).
**Patch:** v1.5.1 (2026-12-02) adds low-end device mode, a 4600 x 4600 arena,
30 new skill nodes, and a progressive-reveal skill tree UI.
**Theme:** a live Christmas event that changes the menu, the map, the draft, the boss
rotation, the audio, and the codex - without breaking normal runs or old saves.

## Player-facing content

| Piece | What it does |
| --- | --- |
| **Winterfest window** | Live December 1 - January 6 (local time). The menu pill, event hub and HUD show the countdown. |
| **Frostfall Village** | Event-only snow biome: pines, gift piles, lanterns, snow patches, snowfall overlay, Santa hats on some zombies, and Icefall vents. |
| **Krampus** | Event boss at waves 10/50. Ground slam plus a pack call that spawns extra zombies. 1,900 HP. |
| **Frost Monarch** | Event boss at waves 20/60. Crossing ice lanes, a three-shot fan volley, and a close frost nova. 2,300 HP. |
| **6 event cards** | Candy Cane Rounds, Snowball Arsenal, Jingle Bell Blades, Gift of Giving, Frostbite Tips, Holiday Spirit. Two stacks each. |
| **Winter gifts** | Event runs drop wrapped gift chests; each pays bonus Souls and counts toward the event profile. |
| **Collection rewards** | First 3 unique event cards: +120 Souls. First defeat of each event boss: +80 Souls. |
| **Codex tab** | WINTERFEST tab shows card collection, event boss badges, reward state, and off-season state. |
| **Credits & Links** | Game link support, original-score credit and the bundled soundtrack row. |
| **Winter score** | A separate 92 BPM music-box/sleigh-bell loop composed in-engine; the normal loop returns off-season. |

## Event rules

- The event is **date-gated**. `--event` and `--no-event` are test-only overrides.
- Event cards are filtered out of normal drafts when the event is off, and the
  WINTERFEST codex tab clearly marks them **OFF SEASON**.
- Normal Play during the window still works; it can naturally roll Frostfall and
  still uses the event boss rotation. **ENTER FROSTFALL** guarantees the event map.
- Frostfall is separate from the existing **Frostline** biome.
- Event rewards are one-time profile rewards, not per-run currency printers.
- Old saves merge `event_cards_found` and `winterfest` without resetting progress.

## Files that carry the event

| File | Role |
| --- | --- |
| `data/seasonal.gd` | Date window, countdown, event title, biome lookup, test overrides. |
| `data/credits.gd` | Game-link constants and the bundled music credit. **Edit this when links arrive.** |
| `data/balance.gd` | Event bosses, Frostfall biome, event boss rotation. |
| `data/upgrade_database.gd` | Six event cards and the off-season eligibility filter. |
| `autoload/save_manager.gd` | Event save fields and the `--test-save` isolation option. |
| `autoload/game_state.gd` | Event run state, card/boss/gift tracking, end-run rewards. |
| `scripts/game/game.gd` | Event boss selection, gift chests, snowfall, event notices. |
| `scripts/game/zombie.gd` | Krampus and Frost Monarch behavior; Santa hats. |
| `scripts/game/entity_art.gd` | Procedural Krampus / Frost Monarch silhouettes. |
| `scripts/game/arena.gd` | Frostfall decorations and palette. |
| `scripts/game/hazard_field.gd` | Icefall vent telegraph and eruption. |
| `scripts/ui/event_overlay.gd` | Winterfest hub and **ENTER FROSTFALL** flow. |
| `scripts/ui/credits_overlay.gd` | Credits & Links panel. |
| `scripts/ui/codex_overlay.gd` | Fourth codex tab. |
| `autoload/audio_manager.gd` | Winter score and seasonal switching. |
| `scripts/ui/snowfall.gd` | Mouse-transparent snowfall overlay. |

## Adding the game links

Open `data/credits.gd` and fill in only the links that are actually supplied:

```gdscript
const GAME_URL := "https://..." # primary build
const MIRROR_URL := "https://..." # optional mirror build
```

Both buttons open the Surge builds in the OS browser on desktop and with `window.open`
on Web. The soundtrack is a single bundled file, `audio/conner_game.mp3`, credited through
`MUSIC_TITLE` / `MUSIC_ARTIST`; there is no online player to configure.

## Verification

Run from `C:\Users\Conner\Downloads\rng-game` with the Godot 4.7.2 console build.

| Check | Command | Expected |
| --- | --- | --- |
| Parse / boot | `--headless -- --smoke --test-save` | `SMOKE_OK`, no script errors |
| Event live | `--headless -- --eventfest --test-save` | event active, Frostfall, Krampus + Frost Monarch, 6 cards, rewards |
| Menu flow | `--headless -- --eventmenu --test-save` | hub opens, ENTER FROSTFALL loads `Game` in `frostfall` |
| Event off | `--headless -- --smoke --no-event --test-save` | a non-event biome (never Frostfall), event cards filtered |
| Off-season hub | `--headless -- --no-event --eventmenu --test-save` | ENTER button disabled, off-season lock |
| Visuals | `--resolution 1280x720 -- --capture` | menu, hub, credits, codex, run, death, meta screens |
| Bosses | `--resolution 1280x720 -- --boss` | Warden, Krampus, Frost Monarch screens + HP banners |

`--test-save` redirects writes to `user://rng_zombie_survivors_test_save.json`; delete
that file after testing so it cannot be confused with the real profile.

The Web export needs no post-processing: the game's audio is bundled inside the PCK, so
`--export-release` output can be deployed as-is.

## Deliberately deferred

- Bundled third-party audio files. The current loop is original and safe to ship.
- Event leaderboards or online claims; v1.5 stays local-only.
- Seasonal variants for every biome. Frostfall is the one event map.
- A permanent event pass / shop. Rewards are one-time collection milestones.

## Design guardrails

1. The event must be legible without reading a tooltip: snow, gifts, red/green accents,
   distinct boss silhouettes, and a visible countdown.
2. Off-season must be clean: no event cards in drafts, no snowfall, no event biome.
3. New bosses must have a dodge answer: Krampus telegraphs his slam, the Monarch telegraphs
   lanes and fans; both leave gaps.
4. Do not silently rewrite a save. New keys merge into existing profiles.
5. Test with `--test-save`; never write harness progress into the real save.
