# PLAN v1.9.2 - Last Stand & Lobby Fixes

**Version:** 1.9.2 (patch release for [v1.9.1 - Descent Fixes](PLAN-v1.9.1.md))
**Status:** in progress
**Lane:** fix-only, per the ROADMAP patch policy. No new cards, enemies, bosses,
biomes, Contracts, Threats, achievements or settings. No save-schema change.

## Why a patch

Three defects surfaced after v1.9.1 shipped, and none of them is new content:

1. A solo run could become **unwinnable and unlosable** at the same time. Taking a
   Last Stand left the survivor's body believing it was still on the floor, which
   froze the one timer that would have let the run end.
2. The lobby's **Threat card looked like a dead button** for most of a save's life.
3. The lobby's copy was riddled with **mojibake** - every middle dot rendered as
   `Â·`.

Each one is a defect in something that was already on screen, which is exactly
what the patch lane is for.

## Bugs found and fixed

| # | Bug | Cause | Fix | Check |
| --- | --- | --- | --- | --- |
| 1 | After a Last Stand the run could never end: no results screen, no return to the lobby, and the survivor could not be hit again. | `GameState.activate_last_stand()` cleared the *run's* `downed` flag but never raised `player_revived`. The body carries its own `downed` flag and clears it only on that signal, so it stayed in the downed branch of `_physics_process`: no movement, no firing, and - because that branch is the only place the invincibility timer is ticked - the timer never fell below `Balance.LAST_STAND_INVULN`. `try_take_damage()` returns false while that timer is above zero, so nothing could ever kill the survivor and `party_wiped()` was never reached. | `activate_last_stand()` now emits `player_revived`, the same signal `revive_player()` raises. | `--downed`, extended with `body_still_downed`, `invincible_timer_frozen` and `body_cannot_be_hit`. Verified reproducing: with the emit removed the check fails on the first two. |
| 2 | Clicking the PREP pane's THREAT card appeared to do nothing. | The card is the difficulty picker, and its tiers unlock only by clearing Act IV at the previous tier. On a save with `threat_unlocked: 0` there is nothing to switch to, and the blocked click raised `GameState.notification` - which only the in-run HUD draws. The lobby never renders that signal, so the click produced no visible response at all. | A blocked click now writes the reason onto the card's own subtitle (`CLEAR ACT IV AT T0 TO UNLOCK T1`, or `T10 IS THE HIGHEST THREAT`) for 2.4 s, and the card carries a tooltip describing the ladder. | `--lobby`. |
| 3 | Every middle dot in the lobby rendered as `Â·`. | `scripts/ui/main_menu.gd` stored the character double-encoded: the bytes for `·` (`C2 B7`) had been written as the UTF-8 encoding of `Â·` (`C3 82 C2 B7`). 29 occurrences. | Replaced with a real `·`. The whole tree was then byte-scanned for the double-encoded prefixes (`C3 82`, `C3 A2`, `C3 83`, `C3 B0`): no other text file is affected, and the only remaining hits are random bytes inside PNG/MP3/WebP binaries. | `--lobby` (the pane copy renders), plus the byte scan. |

## Contract with v1.9.1

- Wave pacing, boss rotation and the draft pool are untouched.
- Save schema is still 2; no key was added or removed.
- Contract and Threat numbers are unchanged.
- Last Stand still costs the one charge, restores 30% HP and grants two seconds of
  invulnerability. Only the body's stuck state changed; the reward is identical.
- The Threat ladder is unchanged. The card now explains itself; it does not unlock
  anything early.
- The only gameplay change is defect 1: a run that used to be able to hang can now
  end.

## Verification

- `--downed` (extended), `--lobby`, `--smokedeath`.
- Full matrix: `tests/run_v19.ps1`.
- Deployed web build exported from this tree to `littleguy22.surge.sh`.