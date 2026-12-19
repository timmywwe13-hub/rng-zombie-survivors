# PLAN v2.1.0 - Deep Constellation

**Version:** 2.1.0 (milestone release after [v2.0.0](PLAN-v2.0.md))
**Status:** shipped
**Lane:** the v2.1 milestone, offline edition. The skill tree grows from 3
branches to 5; buying it stops being a click-fest. No seasonal event (that is
v2.1.5), no new pacts or evolutions (that is v2.2), no online anything.

## Why this milestone

v1.5.1 grew the tree from 42 to 72 nodes and gave it fog-of-war. Seven seasons
later the tree is the shallowest system in the game: 294 total ranks, one
click-fest per rank, and three branches that all say "more stat". v2.1 gives
the permanent tree a second dimension:

- **Two new branches** - **Chaos** (manipulate the draft: luck, rarity,
  chests, goldens, rerolls, banishes, and wagers that trade survivability for
  payout) and **Descent** (master the run structure: Acts, Gates, Contracts
  and Threats pay you back; Boons grow; Gate routes can be rerolled).
- **~140 nodes and 1,000+ ranks** - the new branches are deliberately
  rank-dense ladders, which is exactly why bulk buy ships in the same release.
- **Bulk buy (1x / 5x / Max)** - spends exactly the sum of the individual rank
  costs, never overspends, and says so when Souls run out mid-way.
- **Quick branch navigation** - 5 tabs by mouse and keys 1-5, a
  next-affordable-node jump, and per-branch progress on every tab.

**Player promise:** "The tree has depth I have not seen yet, and buying it is
not a click-fest."

## Slice 0 - Re-baseline (measured, locked before any node was authored)

The current tree, measured from `data/skill_tree_database.gd` on the v2.0.0
tree (1.0x cost multiplier, 1.35x growth per rank):

| Measure | v2.0.0 tree |
| --- | ---: |
| Nodes | 72 (24 per branch) |
| Total ranks | 294 (Offense 107, Defense 89, Utility 98) |
| Souls to max | ~54,920 (~43,900 at the Eternal Memory floor) |

**The arithmetic that shapes this milestone:** the existing 72 nodes keep
their ranks, parents and costs (acceptance, item 0 of the cut path). 294
ranks are fixed. To keep the "1,000+ total ranks" promise, the two new
branches must contribute ~706 ranks across ~68 nodes - an average of ~10.4
ranks per node. The v1.x tree averages 4.1. So:

- **The new branches are rank-dense ladders.** Most nodes carry 12-15 ranks
  of small per-rank effects instead of a few ranks of big ones. Keystones stay
  1 rank; a handful of capstone nodes carry 2-4.
- **Bulk buy is the unlock, not a convenience.** A 14-rank ladder is one
  Max click, not fourteen. This is the pairing the milestone is named for.
- **The full tree becomes a many-rebirth goal.** Measured per-branch cost is
  recorded below after authoring; no single rebirth finishes a branch.

**Node budget (locked, measured):** 72 existing + 34 Chaos (`c1`-`c34`) + 34
Descent (`s1`-`s34`) = **140 nodes**, **1,006 total ranks** (294 existing +
355 Chaos + 357 Descent). Souls to max: ~51,753 (Chaos) + ~50,829 (Descent)
on top of the 54,920 legacy total - a ~157,500-Soul full tree, which is the
many-rebirth goal the milestone asks for. Asserted by the `--tree` harness.

## Open decisions (closed before slice 1)

1. **Chaos and Descent identity.** Closed with the roadmap recommendation:
   **Chaos** manipulates the draft - rerolls, banishes, Luck, chest and
   Golden odds, and risk-for-reward wagers that trade HP, armor, regen or
   i-frames for Souls and XP. **Descent** manipulates the run structure -
   per-Act Soul payouts, Threat and Contract paybacks, Boon power, and Gate
   route rerolls. Neither is a generic stat branch: no node in either branch
   grants raw damage, fire rate or HP.
2. **The ~140 number.** Closed at exactly **140** (72 + 34 + 34), with
   **1,006 ranks** - above the 1,000 floor with a measured margin, not a
   rounded-up guess.
3. **Bulk buy default.** Closed: the tree screen carries a 1x / 5x / Max
   selector; **1x is the default on a fresh save** so nobody mass-spends by
   accident, and the last choice is remembered in settings (per profile, not
   per run - the tree is only reachable between runs anyway).

## Scope

| Feature | Where it lands |
| --- | --- |
| Two new branches | `data/skill_tree_database.gd`: `BRANCH_COLORS/NAMES/IDENTITY` + 68 nodes; `BRANCH_ORDER` const; `build_order()` no longer hardcodes three branches. |
| Chaos effects | New effect keys `chest_pct`, `golden_pct` (stat outputs `chest_chance_pct`, `golden_chance_pct`, read by the chest and golden rolls in `game.gd`); everything else reuses existing keys (`luck_add`, `rerolls_add`, `banishes_add`, `free_card_add`, `soul_gain_pct`, `xp_gain_pct`) and trade-offs against `max_hp_pct`, `armor_add`, `regen_add`, `invincibility_add`. |
| Descent effects | New keys `act_soul_pct`, `threat_soul_pct`, `contract_soul_pct` (read in `GameState.souls_multiplier()`), `boon_pct` (scales the souls/heal/max_hp Boon values in `apply_boon()`), `route_rerolls_add` (a run-scoped counter that powers a REROLL ROUTES button on the Gate overlay). |
| Keystones | Two per new branch, each with a real behaviour like the v1.6 eight: **WILD CARD** (every fourth card offered rolls one rarity tier higher), **CROOKED CROWN** (chests pay +25 bonus Souls), **DEEP DELVER** (every Gate passed pays +100 Souls), **GATE MASTER** (Gate Boons roll one tier higher). |
| Bulk buy | `GameState.buy_skill_nodes(id, amount)` - amount 5, or -1 for Max; spends exactly the sum of individual rank costs; clamps to max rank; buys what fits when Souls run short and says so. UI: a 1x/5x/MAX selector on the tree canvas, `B` cycles it, the detail card previews the bulk cost. |
| Navigation | Five tabs (mouse + keys 1-5), per-branch rank bars on every tab, `N` jumps to the next affordable node (cheapest revealed, unmaxed, affordable; cycles). |
| Save | Additive only: new node ids live in the existing `skill_ranks` dict; `settings.bulk_buy_mode` backfills from defaults. `SAVE_VERSION` stays 2. |
| Harness | New `--tree`: node/rank budgets, the 72 legacy nodes provably untouched, parent integrity, fog-of-war, bulk-buy exactness (5x on a 3-rank node buys 3; Max with too few Souls buys what fits), old ranks preserved, and every new effect hook probed. |
| Docs/version | `Balance.GAME_VERSION` 2.1.0, README, ROADMAP (revision 14), GAME-GUIDE, flag tables. |

## Contract with v2.0

- The existing 72 nodes keep their ranks, parents and costs. No player loses
  Souls spent before v2.1.
- Save schema stays version 2; the only additions are node ids inside the
  existing `skill_ranks` dict and one settings key, both additive.
- Wave pacing, boss rotation, draft pool, Threat numbers, Contracts, Gates and
  Boons are otherwise untouched. The Gate gains a reroll button that only
  exists when the tree grants one; Dailies never show it.
- No network field, no online path.

## Slices

| Slice | Work | Done when |
| --- | --- | --- |
| 0. Re-baseline | Measure the v2.0 tree; lock the node budget. | Numbers above are measured, not guessed. Done. |
| 1. Tree data model | 5 branches, 68 new nodes, layout, `build_order()` fix. | All 140 nodes load; fog-of-war and prerequisites work; old save ranks preserved. |
| 2. Chaos + Descent | Effect hooks (chests, goldens, souls multiplier, boons, gate rerolls), 4 keystone behaviours, identity lines. | Every new key is read somewhere in a run; neither branch is a must-buy stat pile. |
| 3. Bulk buy + navigation | 1x/5x/Max, affordability handling, 5-tab navigation, next-affordable jump. | Bulk buy spends exactly the sum; Max on an unaffordable node buys what fits and says so. |
| 4. Verification/docs | `--tree`, suite registration, old saves, `--simlong`, README/ROADMAP/GAME-GUIDE, version. | Old ranks intact; the version agrees everywhere. |

## Acceptance

- **The existing 72 nodes keep their ranks, parents and costs.** Asserted by
  `--tree` against the locked per-branch rank totals (107/89/98) and the
  measured 54,920-Soul max cost.
- **Bulk buy never overspends and never silently buys a different node.**
  5x on a 3-rank node buys 3. Max with too few Souls buys what fits and says
  so. Asserted by `--tree`.
- **The 5-branch tree holds the performance budget.** The tree screen is a
  menu; 140 nodes across 5 tabs with animated links stays responsive (the
  screen only ever draws one branch at a time, as before).
- Neither new branch is a must-buy and neither is dead weight: no node in
  either grants raw combat stats; both are payout/draft branches with real
  trade-offs (Chaos wagers cost HP, armor, regen or i-frames).
- A v2.1 save with Chaos/Descent ranks loads after a later patch without
  losing those ranks (the `--migration` harness covers the additive path).
- A v1.9.1 or v2.0 save loads; new ranks backfill as zero.

## Cut path (restated unchanged from the roadmap)

**Never cut item 0.**

| Order | Cut | Cost of cutting |
| --- | --- | --- |
| 0 | **Never cut:** the existing 72 nodes keeping their ranks and costs; the bulk-buy exactness rule. | Losing either breaks a promise to a player or silently steals Souls. |
| 1 | Quick branch navigation | Bulk buy is the bigger usability win; navigation can follow. |
| 2 | One branch (Chaos **or** Descent) | A 4-branch tree is a coherent release. **Last resort** - a half-built branch is not shippable. If this happens, say so in the release note. |
| 3 | The whole milestone | Defer to v2.2. Nothing else depends on the tree shipping first. |

## Out of scope

- Any seasonal event. Blood Moon is **v2.1.5** and is independent of this release.
- A new rebirth tier, new pacts or new evolutions (v2.2 territory).
- Re-costing or pruning the existing 72 nodes to make room.
- **Any online feature.**

## Risks

- **Power creep:** the payout keys multiply into end-of-run Souls. Mitigation:
  no combat stats in either branch; per-rank values tuned so a maxed Descent
  branch pays roughly a Threat-5-to-8 equivalent at a full clear, not more;
  `--simlong` and `--weapons` re-run clean.
- **Save growth:** 68 new node ids merge into `skill_ranks` additively; the
  `--migration` and `--meta` harnesses prove old ranks survive.
- **Cost curve:** bulk buy makes the curve visible. Measured per-branch totals
  are recorded below and asserted by `--tree`, so a future re-cost cannot
  drift silently.
- **Branch identity drift:** re-read the identity line before authoring every
  node - the 1,000+ rank budget rewards ladders, and ladders tempt you into
  "+X% damage" everywhere. Neither branch grants a single combat stat.

## Measured budgets (filled by slice 1, asserted by `--tree`)

| Branch | Nodes | Ranks | Souls to max (1.0x) |
| --- | ---: | ---: | ---: |
| Offense (legacy) | 24 | 107 | 17,086 |
| Defense (legacy) | 24 | 89 | 18,087 |
| Utility (legacy) | 24 | 98 | 19,747 |
| Chaos | 34 | 355 | 51,753 |
| Descent | 34 | 357 | 50,829 |
| **Total** | **140** | **1,006** | **157,502** |

Payout ceiling check (why the branch does not trivialise the endgame), summed
over every maxed Descent rank: ~+105% Souls per Act cleared at a full 4-Act
clear, ~+45% at Threat 1+, ~+45% while a Contract is active, times the
branch's ~+148% flat Soul gain - strong, but it is *currency*, not combat
power, and it only compounds for a player who first spent ~51,000 Souls on the
branch. Neither branch grants a single damage, fire-rate, HP or armor-boosting
stat, so no boss run gets easier from the tree alone.