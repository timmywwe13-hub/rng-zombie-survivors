# PLAN v1.9.1 - Descent Fixes

**Version:** 1.9.1 (patch release for [v1.9.0 - The Descent](PLAN-v1.9.md))
**Status:** shipped
**Lane:** fix-only, per the ROADMAP patch policy. No new cards, enemies, bosses,
biomes, Contracts, Threats, achievements or settings. No save-schema change.

## Why a patch

v1.9.0 shipped with a full green harness matrix, but the matrix only covered the
paths it exercised. This pass re-read the Descent's own code - save bookkeeping,
the Daily clock, Boons and the Gate promise - and turned each defect into a
reproducing harness check, then fixed the smallest cause.

## Bugs found and fixed

| # | Bug | Cause | Fix | Check |
| --- | --- | --- | --- | --- |
| 1 | Time played grew twice as fast as the run. | `end_run()` added `run.elapsed` to `total_play_seconds`, then `record_run_history()` added the same value again. | `end_run()` no longer writes the total; `record_run_history()` is the only writer and computes `total_play_time() + spent` from the stored value. | `--saveaudit` (`play_seconds` matches the run history sum after one run). |
| 2 | The Daily, its attempts and the day streak disagreed. | `DailyRun.today()` is UTC; `_touch_day()` used the local date string; `_daily_begin`/`_daily_finish` used wall-clock dates instead of the run's date. | `_touch_day()` reads `DailyRun.today()`; the Daily record and its attempts key on the run's own `daily_date`; `_daily_finish()` refuses to write to a record whose date is not the run's. | `--dayclock` (a UTC rollover mid-run still finishes into the right day; the streak never resets on a backwards clock). |
| 3 | A future `?daily=` date played as today's Daily with its Souls. | Only "past" dates were checked. | `DailyRun.is_future()`; `start_run()` drops a future date and falls back to today's Daily. | `--dayclock` (`tomorrow` is refused, today's Daily is served). |
| 4 | A "Free Rare Card" Boon paid an Epic card. | The tier-3 Boon carried `value: 3`, and `RARITY_NAMES` is Common 0, Uncommon 1, Rare 2, Epic 3. | `card_rare` is `value: 2`; `DescentDatabase.rarity_for_boon()` / `boon_name_for_rarity()` are the single conversion. | `--boons` (`rare=2`). |
| 5 | A card Boon never showed a card. | `apply_boon()` rolled the card and applied it silently inside the Gate choice. | `GameState` no longer applies the card; `Game._claim_boon_card()` queues a real draft at the Boon's rarity, and `_queue_free_cards()` shows it on the next quiet beat titled `FREE RARE CARD`. | `--boons` (one pending draft, no immediate card, offer title, every offer card Rare). |
| 6 | Famine's Rare card could be lost for the rest of the run. | `_build_gate_options()` cleared `rare_gate_pending` when the offer was *built*, but the Boon sits on the risky route, which the player may walk past. | The flag is cleared only when the Gate carrying it is taken (`Game._gate_promise_taken()`). | `--gates`, `--boons`. |
| 7 | A paid card could be dropped on the wave transition. | The draft was queued before `_setup_wave()`, whose banner can pull the offer queue forward and clear it. | `_queue_free_cards()` runs after `_setup_wave()`. | `--boons` (draft survives the choice), `--smoke`. |
| 8 | The HUD's wave number and the kill quota described different waves. | The quota tracker was written by `Game._setup_wave()` with the party-scaled quota, while the wave itself and its quota were written by `GameState.set_wave()` with the solo quota; a party count scale above 1 split the two. | `GameState.wave_quota_for()` is the single source of truth: `set_wave()` writes the wave and its quota together, and `_setup_wave()` only reads the run. | `--playtest` (`wave=N kills=k/quota` on every frame; the HUD and the run agree within 0.5 s). |
| 9 | A retry could inherit the last run's tallies. | `start_run()` built the new run on top of whatever the previous one had left in the party tallies and per-player run dicts. | `_reset_run_state()` clears the tallies, pending damage and each player's run before the new run is built. | `--playtest --playtest-die-at-wave 3` (three lives in a row, each starting on its starting wave with 0 kills, full quota and full HP). |
| 10 | No automated way to play the game as a person does. | Every harness teleports the camera or scripts a scenario; none walked, drafted and retried through real input. | `--playtest` bot (`scripts/debug/playtest_bot.gd`): real move actions, real key events for drafts, Gates, Last Stand and RETRY. | `--playtest`, and its stress mode for the death/retry path. |

## Contract with v1.9.0

- Wave pacing, boss rotation and the draft pool are untouched.
- Save schema is still 2; no key was added or removed.
- Contract and Threat numbers are unchanged.
- The only gameplay change is that a Boon pays a card the player drafts, at the
  rarity the Boon promises, and that Famine's promise can no longer evaporate.
- Wave 1 in a solo run is still 10 kills; the quota is unchanged, it is only
  computed in one place now.

## Verification

Full matrix, `tests/run_v19.ps1` (30 checks), including the four folded in here:
`--saveaudit`, `--dayclock`, `--boons`, and the playtest bot (`--playtest`
normally, and in stress mode where each of three lives ends in a real death and
RETRY is pressed from the results screen).

Run a subset by name, space separated:

```powershell
powershell -File tests\run_v19.ps1 -Only "smoke waveplaytest retryplaytest"
```

Each test's full log is in `tests/v19_<name>.log`, and every result line is also
appended to `tests/v19_results.txt`.
