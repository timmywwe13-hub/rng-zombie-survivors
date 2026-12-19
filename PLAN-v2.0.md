# PLAN v2.0.0 - Living Game (offline)

**Version:** 2.0.0 (milestone release after [v1.9.2](PLAN-v1.9.2.md))
**Status:** shipped
**Lane:** the v2.0 milestone, offline edition. No accounts, backend, cloud saves,
leaderboards, telemetry or third-party SDK. The game works with the network off.

## Why this milestone

v1.9 made the loop good. v2.0 makes the game feel alive *between* runs using only
local data: back up and move a save, send someone a run as a code, play a Daily you
missed, and see your own records - all without an account.

The full v2.0 brief in [ROADMAP.md](ROADMAP.md) lists six features. This release
ships the four that are bookkeeping and local tooling over the v1.9 loop and
defers the two the roadmap itself marks as cuttable, so the milestone lands as a
coherent whole instead of a half-finished six.

## What shipped

| Slice | Feature | Where |
| --- | --- | --- |
| 0 | Offline audit | The game code has no HTTP/WebSocket/telemetry path; the only network touch is a user-initiated `OS.shell_open` for the credits link. |
| 1 | **Save export/import** | `SaveManager.export_text()` / `preview_import()` / `apply_import()`; `data/living_game.gd` holds the format, checksum and validation. |
| 2 | **Challenge Codes** | `data/living_game.gd` `encode_code()` / `decode_code()`; `GameState.forced_code` applies seed / Threat / Pact / biome to the next run. |
| 3 | **Daily Archive** | `descent.daily_archive` in the save, written by `record_run_history()`; the overlay lists past UTC dates and replays one read-only. |
| 6 | **Local records** | The archive carries the per-date local bests; RECORDS already carries the lifetime and per-biome bests. The screen says LOCAL RECORD and implies no ladder. |

The player-facing door is one new lobby card, **LIVING GAME** on the RECORDS pane,
opening `scripts/ui/living_game_overlay.gd` with three sections: BACKUP, CHALLENGE
CODES and DAILY ARCHIVE.

### Save export/import

- Export is a checksummed JSON document (`format: rz-save`, `version`, `saved_at`,
  `checksum`, `save`), optionally base64-wrapped for pasting into a chat window.
  Both forms decode to the same document.
- The checksum is FNV-1a over a **canonical** form of the payload in which every
  number - int or float - is rendered at one fixed precision. This matters:
  Godot's JSON parser hands an integer literal back as a float, so checksumming raw
  JSON would call an untouched save "edited". Booleans and nil get explicit branches
  because `String()` has no bool overload.
- Import is non-destructive. `preview_import()` validates shape, version and
  checksum and touches nothing. `apply_import()` replaces the save only after the
  same checks pass, and `save_game()` copies the old file to `.bak` before it
  overwrites. A corrupt, tampered, wrong-version or garbage input is a readable
  rejection and a no-op.
- An imported v1.9 save loads: it is merged against the current defaults so new
  fields (the archive) backfill and unknown keys survive.

### Challenge Codes

- A code is `RZS2-<base64url payload>-<checksum>` carrying `v`, `seed`, `threat`,
  `pact`, `biome`. Base64 is case-sensitive, so the decoder never upper-cases the
  payload; only the prefix is matched.
- A decoded code is validated against the content this build knows (pact ids, biome
  ids) and the Threat is capped at what the save has actually unlocked.
- `GameState.forced_code` is consumed once by `start_run()`: it owns the seed, the
  Threat and the opening biome, then is cleared. An ordinary run never sees it.
- A tampered, mistyped, unknown-version or garbage code is rejected with a readable
  reason and starts nothing.

### Daily Archive

- `record_run_history()` writes `descent.daily_archive[date]` for any finished run
  that carried a Daily date. It only raises the local bests (wave, act, souls,
  cleared) and an attempt count; it never lowers a best and never pays Souls, so a
  replay is record-only by construction.
- The archive lists the past 90 UTC dates, newest first. Future dates are never
  listed. Replaying a date uses the existing `?daily=` practice path.

## Deferred (per the roadmap cut path)

- **Local Echo Ghosts** (slice 4). The roadmap marks Echo "last to cut, first to
  defer" and sanctions shipping v2.0 without it. It is the headline of v2.0.5.
- **Optional offline run modifiers** (slice 5). Cut order 2; v2.1.5's Blood Moon
  wants them, so they move there rather than shipping half-built.

Neither deferred feature touches the save schema or the run loop, so neither blocks
anything already shipped.

## Contract with v1.9

- Wave pacing, boss rotation, draft pool, Threat numbers and Contracts are
  untouched.
- Save schema stays version 2; the only addition is `descent.daily_archive`, which
  backfills on load and is dropped if malformed.
- No network field is required and no feature hides a network call.
- A v1.9 save loads; a v2.0 save loads on a v1.9 build except for the archive,
  which an older build ignores.

## Verification

- `--living`: export round-trips in both forms, tampering and garbage are rejected,
  codes round-trip and reject bad input, archive bests are monotonic and no future
  date is listed.
- `--lobby`, `--smoke`, `--downed`, `--migration` re-run clean on this tree.
- Deployed web build exported from this tree to `littleguy22.surge.sh`.