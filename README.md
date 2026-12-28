# RNG Zombie Survivors

**Version 2.5.1 - The Arsenal**

RNG Zombie Survivors is a fast, top-down survival game built around random upgrade cards, weapon evolutions, permanent Soul upgrades and rebirth. You move, the gun aims and fires itself, and every level-up turns into a choice between three random cards. The run is now a four-Act Descent: clear wave 40 to win, take a Gate route and Contract after each boss, or keep going into Endless. The Arsenal adds three evolutions (Absolute Zero, Carpet Bomb, Breach Volley), two pacts (RECKLESS, Harvester) and Endless Cursed Contracts every 10 waves past 40. Souls you bank make the next run stronger. The game is fully playable offline; an optional online layer adds a global Daily/Descent ladder, cloud save backup and two-player Party Co-op through Supabase.

A browser build is published at [rng-zombie-survivors.surge.sh](https://rng-zombie-survivors.surge.sh/) with a mirror at [littleguy22.surge.sh](https://littleguy22.surge.sh/). Links live in `data/credits.gd` and can change without a code change.

---

## Contents

- [At a glance](#at-a-glance)
- [Controls](#controls)
- [The run loop](#the-run-loop)
- [Waves and difficulty](#waves-and-difficulty)
- [XP, levels and the card draft](#xp-levels-and-the-card-draft)
- [Cards, rarities and build-craft](#cards-rarities-and-build-craft)
- [Evolutions and synergies](#evolutions-and-synergies)
- [Enemies, elites and bosses](#enemies-elites-and-bosses)
- [Biomes and hazards](#biomes-and-hazards)
- [Souls, the skill tree and rebirth](#souls-the-skill-tree-and-rebirth)
- [Pacts and Endless Cursed Contracts](#pacts-and-endless-cursed-contracts)
- [Seasonal events](#seasonal-events)
- [Settings and accessibility](#settings-and-accessibility)
- [Saving and progress](#saving-and-progress)
- [Online leaderboards and cloud save](#online-leaderboards-and-cloud-save)
- [Party Co-op (two players)](#party-co-op-two-players)
- [How the project is built](#how-the-project-is-built)
- [Running, testing and exporting](#running-testing-and-exporting)
- [Update history](#update-history)
- [Credits](#credits)

---

## At a glance

| | |
| --- | --- |
| **Release** | v2.5.1 - The Arsenal |
| **Engine** | Godot 4.7, GDScript |
| **Renderer** | GL Compatibility |
| **Targets** | Web export (`build/web/`), desktop builds from the same project, touch/mobile layout |
| **Viewport** | 1280 x 720 design resolution, canvas-items stretch |
| **Arena** | 9200 x 9200 world units (v2.2, doubled from 4600 for two-player co-op) |
| **Save** | JSON schema 2 in the Godot user-data folder, with a `.bak` fallback |
| **Session** | Four Acts x 10 waves. Clear wave 40, then bank or continue Endless, where a Cursed Contract is offered at every Gate from wave 50 on. Death ends the run. |
| **Online** | Optional Supabase layer: global Daily / all-time Descent ladder, cloud save backup and two-player Party Co-op rooms. Offline play is unaffected. |

The game is deliberately data-driven: almost every number lives in `data/balance.gd`, the draft pool in `data/upgrade_database.gd`, the permanent tree in `data/skill_tree_database.gd`, the prestige shop in `data/rebirth_database.gd`, and the seasonal window in `data/seasonal.gd`.

---

## Controls

| Action | Keyboard / gamepad | Touch |
| --- | --- | --- |
| Move | `WASD`, arrow keys, or left stick | Drag anywhere in the play area; a floating stick appears under your thumb |
| Aim and shoot | Automatic - the gun targets the nearest zombie in range and fires on cooldown | Automatic |
| Pick a draft card | `1`, `2`, `3`, or click/tap a card; gamepad UI focus works on the draft panel | Tap a card |
| Reroll a draft | `R` or the reroll button | Tap the reroll button |
| Banish a draft card | `B` or the banish button | Tap the banish button |
| Skip for healing | `H` or the heal button | Tap the heal button |
| Skip for XP | `X` or the XP button | Tap the XP button |
| Pause | `ESC` | Pause button |
| Cycle game speed | `T` (1x / 2x / 3x / 5x, if unlocked) | Speed button |

Notes:

- There is no mouse aim and no manual fire. Positioning is the skill: dodge the telegraphed attacks and keep the horde in the gun's range.
- The 5x speed option is unlocked permanently by the **Temporal Rush** rebirth upgrade. `T` cycles through the speeds you own. In co-op the host's clock is shared: either player's press changes the speed for both.
- In the skill tree, switching branch tabs rebuilds the visible-node cache for that branch (fixes a blank DESCENT tab).
- Touch controls can also be forced on in Settings for testing the mobile layout on desktop.
- Pause and menus freeze the run. The draft pauses the game too, so choosing a card is never timed.

---

## The run loop

1. Start a run from the main menu. A biome is rolled once for the whole run (Frostfall Village and Crimson Mire are event-only).
2. Zombies spawn in a ring around the player. Your weapon auto-targets and auto-fires.
3. Kills fill a wave quota. When the quota is met the HUD shows **WAVE CLEAR**, and after about one second the next wave starts.
4. Dead zombies drop XP gems. Filling the XP bar pauses the game and offers three cards; pick one, and the run continues.
5. Every 10th wave is a boss. Bosses use telegraphed attacks and drop a chest (or event gifts during a live season).
6. Touching a zombie or a hostile hazard deals damage and starts a short invincibility window. Armor, shields, regeneration and revives extend the run.
7. When HP reaches zero the run ends and the results screen shows the wave, kills, boss/golden counts, the damage breakdown and the Souls earned.
8. Spend Souls on the permanent skill tree, buy rebirth upgrades with Rebirth Points, then start again.

---

## Waves and difficulty

### Wave pacing

- **Wave quota:** `10 + 5 x (wave - 1)` kills. Wave 1 needs 10, wave 10 needs 55, wave 20 needs 105, wave 30 needs 155.
- **Spawn interval:** starts at 1.6 seconds, shrinks by 5.5% per wave, and is clamped at 0.24 seconds. Later waves also queue more spawns per tick (`1 + wave / 10`).
- **Live body cap:** `30 + 6 x wave`, hard-capped at 200 zombies (110 in low-end mode). The cap is a performance budget, not a difficulty change - spawn pacing, HP and damage scaling are untouched.
- **Bullet cap:** 400 projectiles (160 in low-end mode). Gem and Soul merges keep pickup populations bounded.

### Scaling formulas

| Stat | Scaling |
| --- | --- |
| Zombie HP | +12% compounding per wave through wave 20, then +19% per wave after wave 20 |
| Zombie speed | +1.5% per wave, capped at +60% |
| Zombie damage | +7% compounding per wave |
| Elite chance | Starts at wave 5: 2.5% + 0.4% per wave past 5, capped at 25% |
| Elite stats | 3x HP, 2x XP, 3x Souls, 1.18x radius |
| Elite modifiers | 42% chance on eligible elites from wave 11, max 6 per wave |
| Boss cadence | Every 10 waves (wave 10, 20, 30, ...) |
| Golden Zombie | 0.5% chance per normal spawn; only one alive at a time |

Elites can roll one modifier: **Volatile** (from wave 11, explodes on death), **Hive** (from wave 14, splits into runners), or **Plated** (from wave 16, front shield). The modifier is telegraphed by a colored ring and a tag.

### Boss rotation

Outside an event: `Alpha Brute -> Siege Warden -> Bellkeeper -> Hollow Sun` (then Endless cycles `Alpha Brute -> Siege Warden -> Bellkeeper`).

During Winterfest: `Krampus -> Frost Monarch -> Bellkeeper -> Hollow Sun`.

During Blood Moon: `Sanguine Stag -> Mire Sovereign -> Bellkeeper -> Hollow Sun`.

So an event run meets the season's two bosses at waves 10 and 20, then shares the Bellkeeper and Hollow Sun finale at waves 30 and 40.

---

## XP, levels and the card draft

### XP

- XP is stored as a number, not a pickup count. The bar requirement is `floor(6 x 1.19^(level - 1))`; leveling compounds quickly, so later levels are meaningful decisions rather than a stream of free cards.
- XP gems come in three tiers: **small** (1 XP), **medium** (3 XP) and **large** (8 XP). If the field is crowded, new drops merge into existing gems; gems beyond the draw-cull range (1500 units, 1100 in low-end mode) are not drawn and may merge instead.
- The base pickup radius is 70. **Greedy Pull** adds 26 per stack, **Magnetism** adds 10 per skill-tree rank, and gems home toward the player at 950 speed.
- Level-ups queue. If several levels arrive at once, the game shows the next draft immediately after the previous one.
- A head start (from **Born Ready** or **Head Start**) applies its levels silently: you begin at that level with free Common upgrades already granted.

### Offer rules

- Every level offers **3 cards** from the eligible pool. A card is eligible if it is not banished, has not hit its max stacks, its prerequisite upgrades are owned, and (for event cards) the card's season is live.
- **Rarity** is rolled per offered card. Base weights are Common 60, Uncommon 25, Rare 10, Epic 4, Legendary 1. Each rarity has a power multiplier: 1.0x, 1.5x, 2.25x, 3.5x, 6.0x. A Legendary Hollow Points gives +18 damage instead of the Common +3.
- **Luck** shifts those weights upward for higher rarities. Per point of Luck the high-rarity weights are multiplied by about +4% (Uncommon), +7% (Rare), +10% (Epic) and +15% (Legendary).
- **Chest drafts** are boosted: rarity weights are multiplied by 0.35 / 1 / 2 / 3.5 / 6 from Common to Legendary, so a chest card is far more likely to be Rare or better. Chests also pay bonus Souls.
- **Rerolls and banishes** start at 2 and 1. You earn +1 reroll at wave 5 and +1 banish at wave 10, once each per run. Banished cards are removed from the draft pool for the rest of that run.
- **Skip options:** skip for **20% max HP** restored, or skip for **25% of a level's XP**. Skipping does not consume a card stack.
- **Auto-Pick** (unlocked by the Auto-Pilot rebirth upgrade) drafts the highest-priority card automatically after a 0.35 second delay. The priority list is editable in Settings. The default order starts damage, fire rate, max HP, extra projectile, armor.

---

## Cards, rarities and build-craft

There are **27 base cards**, **8 Descent cards**, **9 evolution cards** (4 base-line, 2 Descent and 3 Arsenal), **6 Winterfest cards** and **6 Blood Moon cards** - 56 draft entries in all. Base cards can appear at any rarity; evolution cards are always shown as gold EVOLUTION cards and are limited to one copy. Event cards only enter the draft while their season is live.

### Base card pool

Effect values are per stack at Common rarity. Higher rarity multiplies the effect by the rarity power multiplier.

| Card | Max stacks | Effect per stack | Offer weight |
| --- | ---: | --- | ---: |
| Hollow Points | 999 | +3 damage | 100 |
| Hair Trigger | 20 | +9% fire rate | 92 |
| Split Barrel | 3 | +1 projectile | 30 |
| AP Rounds | 6 | +1 pierce | 52 |
| Sunder Rounds | 4 | +1 sunder; breaks frontal shields and adds shield damage | 30 |
| Weak Spot | 10 | +3.5% crit chance | 70 |
| Heavy Impact | 12 | +18% crit damage | 64 |
| Hot Load | 10 | +10% bullet speed | 44 |
| Long Eye | 10 | +8% range | 44 |
| Thick Blood | 999 | +20 max HP | 80 |
| Scab Tissue | 15 | +0.4 HP per second regeneration | 58 |
| Light Feet | 10 | +6% move speed | 55 |
| Greedy Pull | 10 | +26 pickup radius | 50 |
| Quick Study | 12 | +12% XP gain | 58 |
| Lucky Charm | 12 | +3 Luck | 48 |
| Scrap Plate | 12 | +2 Armor | 55 |
| Explosive Rounds | 5 | +0.4 explosion power | 28 |
| Ricochet | 5 | +1 ricochet | 34 |
| Bloodthirst | 10 | +0.3 HP healed per kill | 40 |
| Frost Rounds | 6 | +8% slow on hit | 42 |
| Incendiary | 10 | +3 burn damage per second (plus a fraction of hit damage) | 42 |
| Chain Lightning | 5 | +0.2 chain rate (roughly one arc every 5 weapon hits) | 34 |
| Second Wind | 2 | +1 revive | 16 |
| Orbit Blades | 6 | +1 orbiting blade | 30 |
| Shockwave | 6 | +0.4 shockwave power | 30 |
| Cluster Payload | 2 | +1 bomblet when explosions split | 22 |
| Cryo Nova | 3 | Hits chill nearby zombies | 26 |

### Caps and floors that matter

| Stat | Cap |
| --- | --- |
| Fire rate | 20 shots per second |
| Projectiles | 12 |
| Pierce | 10 |
| Damage reduction | 80% |
| Slow | 85% |
| Chain rate | 90% (an arc at most every two hits) |
| Invincibility window | improves with skills, floored at 0.1 seconds |
| Move speed | floored at 40 |

### Damage resolution

Shot damage is built from base damage plus flat damage, multiplied by percentage damage, then rolled for crit (base 5% chance, 2x multiplier). Armor subtracts flat damage from incoming hits before percentage damage reduction. Shields absorb damage first and do not regenerate on their own; Shield cards and skills add to the starting shield pool. Lifesteal heals on kill, and Second Wind consumes a revive instead of ending the run.

On-hit effects can stack: burn applies damage over time, slow reduces movement, chain lightning arcs to nearby targets, explosive rounds create blasts, ricochet bounces bullets, orbit blades circle the player, shockwaves pulse outward, cluster splits explosions into bomblets, and cryo chills nearby zombies. These are the ingredients for the evolutions and synergies below.

---

## Evolutions and synergies

### Weapon evolutions

Evolution cards appear gold in the draft once their prerequisite stacks are owned. Each can be taken once.

| Evolution | Requires | Payoff |
| --- | --- | --- |
| **Inferno Engine** | Incendiary x3 + Explosive Rounds x2 | Explosions become infernos: +25% blast radius, +55% burn tick damage, +0.8 explosion power and +10 burn. |
| **Sawblade** | Orbit Blades x4 + Ricochet x1 | Orbit blades become a sawblade; +1 orbit blade. |
| **Railgun** | AP Rounds x3 + Hot Load x3 | Shots pierce 8 targets and gain +18% damage and bullet speed, plus +14 damage, +2 pierce and +35% bullet speed. |
| **Storm Engine** | Chain Lightning x2 + Shockwave x2 | Shockwave pulses chain twice, with +15% chain rate, +1 shockwave power and +0.15 chain. |
| **Absolute Zero** | Frost Rounds x3 + Cryo Nova x2 | 4 cold hits within 3 seconds freeze a zombie for 1.4 seconds (no move, no attack); frozen zombies take +25% damage and shatter on death for 75% of the last hit in a 120 radius, up to 6 targets. Bosses instead take a 35% slow for 1.5 seconds (same 4 hits within 3 seconds). Also +1 cryo and +8% slow. |
| **Carpet Bomb** | Explosive Rounds x3 + Cluster Payload x2 | Every explosion scatters 4 delayed bomblets (0.12 second stagger, 45% radius, 28% damage, 85% offset); at most 10 bomblets wait at once and depth-1 blasts still respect the explosion target cap. Also +0.5 explosion power and +1 cluster. |
| **Breach Volley** | AP Rounds x3 + Sunder Rounds x2 | Each shot becomes 3 bolts in a 5-degree fan at 38% damage, +1 pierce, 85% range and 95% speed. Hits mark the target: +15% damage taken for 2 seconds and its shield arc is broken for 2.5 seconds. Also +1 pierce and +1 sunder. |

### Synergies

Synergies are automatic: own both listed upgrades and the bonus applies for the rest of the run. Discovered recipes are saved to the Build Codex.

| Synergy | Recipe | Bonus |
| --- | --- | --- |
| **Inferno Rounds** | Incendiary + Explosive Rounds | Explosions ignite; +40% explosion damage |
| **Railbounce** | AP Rounds + Ricochet | +1 pierce and +1 ricochet |
| **Executioner** | Weak Spot + Heavy Impact | Critical hits deal an extra 50% damage |
| **Storm Surge** | Chain Lightning + Shockwave | Shockwave pulses can chain lightning |
| **Glacier Pulse** | Frost Rounds + Shockwave | Shockwaves chill what they touch; +12% slow |
| **Swarm Lord** | Orbit Blades + Split Barrel | +1 projectile and +1 orbiting blade |
| **Bone Armor** | Bloodthirst + Scrap Plate | +3 Armor and +0.4 HP per kill |
| **Solar Flare** | Incendiary + Second Wind | +10% damage and +6 burn |

### Build Codex

The Build Codex is the collection board, opened from the main menu or the results screen. It has seven tabs: **SYNERGIES**, **EVOLUTIONS**, **BESTIARY**, **WINTERFEST**, **BLOOD MOON**, **AWARDS** and **DESCENT**. Locked entries show their missing prerequisites or silhouette instead of the effect. Discovery state is permanent and merges into old saves.

---

## Enemies, elites and bosses

### Bestiary

All values are base values at the enemy's debut wave, before wave scaling. The Bestiary in-game keeps owned discoveries.

| Enemy | Debut | HP | Speed | Contact damage | Behavior and counter |
| --- | ---: | ---: | ---: | ---: | --- |
| Walker | 1 | 20 | 60 | 8 | Baseline chaser. Keep moving. |
| Runner | 3 | 12 | 140 | 5 | Arrives in packs of 3-5. Fragile and fast; sidestep the pack. |
| Tank | 6 | 120 | 40 | 15 | Slow and durable. Walk around it or burn it down. |
| Bulwark | 6 | 95 | 44 | 14 | Front shield arc. Flank it or use Sunder Rounds. |
| Spitter | 8 | 25 | 50 | 6 | Ranged; fires a 10-damage projectile every 2.1 seconds, range 600, prefers about 310 distance. Close the gap or strafe. |
| Burrower | 9 | 38 | 118 | 10 | Burrows for 1.15 seconds, then erupts for 16 damage in a 72 radius. The dust ring marks the eruption. |
| Exploder | 12 | 30 | 90 | 6 | Detonates on contact for 30 damage in a 115 radius. Kill it at range. |
| Shrieker | 13 | 34 | 72 | 0 | Support: +35% haste aura in a 280 radius and calls a pack of 3 runners every 6 seconds. Kill it first. |
| Golden Zombie | any | 220 | 155 | 0 | Flees, escapes after 7 seconds. Guaranteed Soul drop; worth +150 Souls in results. Find it and kill it fast. |

### Bosses

| Boss | Slot | Base HP | Contact | Attack pattern |
| --- | --- | ---: | ---: | --- |
| **Alpha Brute** | Normal waves 10, 30, 50... | 1500 | 20 | Slam every 4.2 seconds: 1 second telegraph, 35 damage, 155 radius, can't start within 70 units. Step out of the red ring. |
| **Siege Warden** | Normal waves 20, 40, 60... | 1800 | 22 | Ember lanes every 7 seconds: 1.5 second telegraph, 3 second duration, 16 damage, 120 width, up to 2 lanes. Step out of the glow. |
| **Krampus** | Winterfest slot 1 (wave 10, then 50...) | 1900 | 24 | Ground slam plus a pack call: summons 4 runners every 8 seconds. Dodge the slam, then clear the gremlins. |
| **Frost Monarch** | Winterfest slot 2 (wave 20, then 60...) | 2300 | 26 | Ice lanes (6.5 second cooldown, 1.4 second telegraph, 2.6 second duration, 18 damage, 110 width, up to 2 lanes), a 3-shot fan volley every 5.2 seconds at 280 projectile speed, and a close-range frost nova. Strafe the lanes and volley, then close in. |
| **Sanguine Stag** | Blood Moon slot 1 (wave 10, then 50...) | 1950 | 24 | Antler lanes (6 second cooldown, 1.1 second telegraph, 2.4 second duration, 16 damage, 100 width) plus a pack call: summons 3 runners every 9 seconds. Sidestep the lanes, then thin the runners. |
| **Mire Sovereign** | Blood Moon slot 2 (wave 20, then 60...) | 2350 | 26 | A player-centred blood ring (6 second cooldown, 1.2 second telegraph, 1.1 second expand, 230 radius, 40 band, 20 damage), a 5-shot fan volley every 4.8 seconds at 300 projectile speed, and 2 stalkers every 11 seconds. Below half health it speeds up, widens the volley to 7 and calls 3 stalkers. Leave the ring, weave the volley, break the stalkers. |
| **Bellkeeper** | Waves 30, 70... | 2600 | 22 | Toll rings (6.5 second cooldown, 1.15 second telegraph, 60 inner / 540 outer, 42 band, 22 damage) and 3 censers every 12 seconds. Stand in the bell's quiet centre, then break the censers. |
| **Hollow Sun** | Wave 40, then Endless | 4200 | 28 | Three expanding rings (5.2 second cooldown, 18 damage each), a spinning solar volley (4.5 second cooldown, 5 shots, 12 damage) and stalker summons every 10 seconds. Read the pinwheel, then step between the volley. |

Bosses spawn at the start of their wave and always drop a chest (or event gifts during a live season). Their first defeat during a live season also pays a one-time **+80 Souls** reward.

### Elite modifiers

Elites are larger, tougher zombies that appear from wave 5. From wave 11, an eligible elite has a 42% chance to roll one modifier; the chance applies to at most 6 modified spawns per wave.

| Modifier | From wave | Rule |
| --- | ---: | --- |
| **Volatile** | 11 | Explodes on death for 26 damage in a 105 radius. Don't kill it in your face. |
| **Hive** | 14 | Splits into 2 runners on death. Make room. |
| **Plated** | 16 | Front shield plate with a 2.4 radian arc. Flank it or break it with Sunder Rounds. |

---

## Biomes and hazards

The biome is chosen once at the start of a run and does not change. Hazards are data-driven timed vents rather than scene nodes.

| Biome | Weight | Flavor | Hazard |
| --- | ---: | --- | --- |
| **Frostline** | 70 | Cold blue floor and border; the default arena. | None |
| **Ash Yard** | 30 | Warm ember palette. | Ember vents: 6 vents, one every 6 seconds, 1 second telegraph, 0.6 seconds active, 14 damage, 62 radius. |
| **Frostfall Village** | 60 (Winterfest only) | Snow, pines, gift piles, lanterns, Santa hats and a festive palette. | Icefall vents: 6 vents, every 5.8 seconds, 1.05 second telegraph, 0.55 seconds active, 16 damage, 66 radius. |
| **Crimson Mire** | 60 (Blood Moon only) | Bone-white trees, bones and a red wash; reuses Bone Orchard's palette and language. | Bone rings: 3 totems, 16 damage, 1.25 second telegraph, 1.6 second expand, 34 band. |

Ash Yard and Frostfall vents are telegraphed with a glowing ring before they fire. Standing in the ring when it triggers deals damage; there is no knockback, so you can walk out.

During Winterfest, all three biomes are in the pool (70 + 30 + 60 = 160 weight), so a naturally rolled event run has a 37.5% chance of Frostfall Village. **ENTER FROSTFALL** from the event hub forces a guaranteed Frostfall run. During Blood Moon the same three-biome pool gives Crimson Mire the same 37.5% chance, and **ENTER CRIMSON MIRE** forces a guaranteed Crimson Mire run.

---

## Souls, the skill tree and rebirth

### Earning Souls

Souls are the permanent currency. During a run you collect Soul drops; at the end you are also paid for progress.

- **Soul pickup chance:** 5% per normal kill, plus 0.15% per Luck, capped at 65%.
- **Soul pickup value:** `max(1, round(1 + 0.03 x wave))`.
- **Chest chance:** 0.8% per normal non-elite kill, plus 0.04% per Luck, with at most 6 chests alive. Chests pay bonus Souls and a boosted draft.
- **Golden Zombie:** guaranteed Soul drop and +150 Souls in the results.
- **Bosses:** +60 Souls in the results, plus a chest or event gift.

At the end of a run:

```text
subtotal = wave x 10 + kills x 0.25 + bosses x 60 + golden x 150
total    = floor(subtotal x soul_gain_multiplier + souls_collected_during_run)
```

`soul_gain_multiplier` comes from cards, skills and rebirth upgrades. Souls picked up during the run are added after the multiplier, so they are not multiplied twice. The results screen breaks down wave, kill, boss, golden and drop Souls.

### Skill tree

The skill tree is the Soul sink: **5 branches - Offense, Defense, Utility, Chaos and Descent - for 140 nodes and 1,000+ ranks**, with **12 keystones**. It is bought with Souls, persists between runs, and resets on rebirth. The v1.5.1 tree (72 nodes across three branches) is frozen: those ranks, parents and costs are a promise, and v2.1 only extends it.

- Nodes have ranks, a base cost, and a cost that grows by about 1.35x per rank owned.
- A node can only be bought if its parent requirements are met. The board uses **fog-of-war**: only roots and children of owned nodes are visible. Buying a node reveals its children with a NEW marker and an animated pulse.
- Branch progress and a discovery counter are shown on the tree screen. A detail card shows the effect per rank and the next rank's cost.
- **Bulk buy:** a 1x / 5x / Max selector (click a segment, or press `B`) buys several ranks at once. It spends exactly the sum of the individual rank costs and never overspends; if Souls run out mid-stack it buys what fits and says so. 1x is the default on a fresh save.
- **Navigation:** five branch tabs (mouse, or keys `1`-`5`), per-branch rank bars, and `N` jumps to the next affordable node.
- **Eternal Memory** (rebirth) reduces skill costs by 5% per rank, down to a 20% floor.

**Offense (24):** Sharpened Rounds (10), Rapid Fire (8), Steady Aim (8), Bonebreaker (8), Twin Barrels (2), Penetrator (3), Overpressure (8), Long Barrel (8), Demolitionist (3), Eagle Eye (5), Glass Cannon (3), Overclock (5), Marksman (5), APEX PREDATOR (1, keystone), Chemical Rounds (5), Cluster Warhead (2), Toxic Bloom (4), Plaguebringer (1), Cold Bore (5), Rail Momentum (2), Singularity (3), Warlord (5), Soul Piercer (2), EXTINCTION (1, keystone).

**Defense (24):** Vitality (10), Regeneration (8), Plating (8), Resilience (6), Barrier (5), Leech (5), Second Wind (1), Thick Skin (5), Bulwark (3), Bloodlust (4), Undying (1), Fortify (5), Aegis (3), BASTION (1, keystone), Vampiric Aura (5), Crimson Feast (2), Pain Conduit (5), Sanguine Shield (3), BLOODBOUND (1, keystone), Undying II (1), Eternal (1), Titan (3), Juggernaut (2), FORTRESS (1, keystone).

**Utility (24):** Greed (10), Scholarship (8), Magnetism (8), Extra Reroll (3), Banishment (2), Fortunate (8), Fleet Footed (8), Hoarder (5), Head Start (4), Free Choice (1), Vacuum (1), Fortune's Favor (5), Soul Harvest (5), TYCOON (1, keystone), Golden Touch (5), Midas (3), Soul Furnace (5), Legacy (2), Jackpot (3), Windrunner (5), Loaded Dice (2), MIDAS TOUCH (1, keystone), Fast Forward (2), DYNASTY (1, keystone).

**Chaos (34, v2.1):** makes randomness a weapon - rerolls, Luck, chest and Golden odds, and wagers that trade HP, armor, regen or i-frames for Souls and XP. No node grants a raw combat stat. Snake Eyes (12), Four-Leaf Charm (12), Chest Watcher (13), Gilded Scent (13), Lucky Streak (13), Treasure Tide (13), Golden Hour (13), Fortune's Coil (14), Whispering Die (13), Serpent's Eye (13), Double or Nothing (4), WILD CARD (1, keystone), Quick Thinker (14), Tuition (13), Second Thoughts (3), Banishing Act (3), Cold Read (14), Loaded Deck (13), Card Counter (14), Bonus Offer (2), Wild Guess (14), House Edge (13), CROOKED CROWN (1, keystone), Wagered Blood (14), Thin Vessel (13), Bleeding Bluff (13), Short Odds (4), All In (14), Dice with Death (13), Fool's Ledger (3), High Rollers (13), Widow's Wager (14), Last Chip (2), Owed in Full (14).

**Descent (34, v2.1):** master the run structure - every Act, Gate, Contract and Threat pays you back; Boons grow; Gate routes can be rerolled. No node grants a raw combat stat. Descent Initiate (12), Salvage Rites (12), Deep Pockets (13), Act Breaker (12), Bone Count (13), Grave Tithe (13), Vault Marrow (14), Descent Dividend (13), Interest Accrued (4), Final Tally (13), The Long Road Down (3), DEEP DELVER (1, keystone), Gate Scout (12), Route Reader (2), Boon Haggle (13), Fine Print (13), Gate Fee (12), Threshold Key (2), Roadwarden (13), Safe House (13), Switchback (13), Gatekeeper's Cut (14), GATE MASTER (1, keystone), Threat Reader (13), Contract Scrivener (13), Risk Auditor (13), Bounty Board (12), Peril Payroll (14), Iron Contract (13), Debt Collector (4), Peril's Ledger (13), The Last Descent (14), Sealed Accord (3), Abyssal Due (14).

### Keystones

| Keystone | Branch | Cost | Effect |
| --- | --- | ---: | --- |
| **APEX PREDATOR** | Offense | 1200 | +25% damage, +15% fire rate, +1 projectile, +25% crit damage |
| **EXTINCTION** | Offense | 2500 | +35% damage, +20% fire rate, +1 projectile, +50% crit damage |
| **BASTION** | Defense | 1200 | +30% max HP, +8 Armor, +1 revive |
| **BLOODBOUND** | Defense | 2000 | +50% lifesteal, +8% damage reduction, +10% max HP |
| **FORTRESS** | Defense | 2500 | +30% max HP, +10 Armor, +50 shield |
| **TYCOON** | Utility | 1200 | +50% Souls, +25% XP, +2 rerolls, +2 starting levels |
| **MIDAS TOUCH** | Utility | 2500 | +40% Souls, +25% XP, +2 rerolls |
| **DYNASTY** | Utility | 2500 | Start 2 levels higher, +1 free card, +10 Luck |
| **WILD CARD** | Chaos | 1500 | +8 Luck, +30% chest and Golden chance, +1 reroll. Every fourth card offered rolls one rarity tier higher. |
| **CROOKED CROWN** | Chaos | 1600 | +2 rerolls, +1 banish, +6 Luck, +15% Souls. Chests you open pay +25 bonus Souls. |
| **DEEP DELVER** | Descent | 1600 | +1.2% Souls per Act cleared, +12% Souls. Every Gate you pass pays +100 bonus Souls. |
| **GATE MASTER** | Descent | 1500 | +1 Gate route reroll, +4% Boon power, +0.6% Souls per Act. Boons at your Gates roll one tier higher. |

### Rebirth

Rebirth is the prestige layer. It unlocks permanently once your **highest wave reaches 15**. You can only rebirth from the results screen or main menu after a run has ended.

Prestige points are calculated from your life totals:

```text
gain = max(1, floor((life_souls / 50)^0.6 + life_best_wave / 12))
```

Rebirth **resets** Souls, all skill-tree ranks, life Souls and life best wave. It **keeps** Rebirth Points, rebirth upgrades, unlock flags, discoveries, career totals, settings and the career best wave. In short: the tree is the season, the rebirth shop is the account.

### Rebirth shop

Bought with Rebirth Points; prices grow per rank as shown.

| Upgrade | Effect per rank | Max rank | Base cost | Cost growth |
| --- | --- | ---: | ---: | ---: |
| **Primal Fury** | +8% damage in every future run | 10 | 1 | 1.50x |
| **Ancestral Vigor** | +8% max HP | 10 | 1 | 1.50x |
| **Old Knowledge** | +10% XP gain | 10 | 1 | 1.50x |
| **Soul Conduit** | +10% Souls from every source | 10 | 1 | 1.50x |
| **Born Ready** | Start each run 1 level higher with a free upgrade | 10 | 2 | 1.55x |
| **Deep Start** | Start each run 1 wave higher (riskier, faster) | 10 | 3 | 1.60x |
| **Fate Twister** | +1 starting reroll | 5 | 2 | 1.70x |
| **Eternal Memory** | Skill-tree nodes cost 5% less | 8 | 2 | 1.60x |
| **Favored by Chaos** | +5 Luck | 10 | 1 | 1.55x |
| **Precision Ancestry** | +3% crit chance and +8% crit damage | 8 | 2 | 1.60x |
| **Temporal Rush** | Unlocks the 5x game speed option | 1 | 4 | 2.00x |
| **Auto-Pilot** | Unlocks Auto-Pick and its priority list | 1 | 3 | 2.00x |

The UI also shows a combined global multiplier (damage, HP, XP and Souls products) for display and comparison.

---

## Pacts and Endless Cursed Contracts

### Pacts

Pacts unlock after the first rebirth. One pact is active at a time, and each pairs a real bonus with a real cost for the whole run. The active pact and its bonus and cost lines are shown in the next-run briefing before you start.

| Pact | Bonus | Cost |
| --- | --- | --- |
| **BERSERKER** | +35% damage | -20% max HP |
| **WINDRUNNER** | +25% move speed | -15% fire rate |
| **SOULBOUND** | +50% Souls, +1 reroll | -25% XP gain |
| **BULWARK** | +40% max HP, +4 armor | -20% move speed, -10% damage |
| **RECKLESS** | +60% damage, +20% fire rate | -40% max HP, -30% healing |
| **HARVESTER** | +6% Soul drop chance, +1 Soul per drop | -20% damage, -15% max HP |

RECKLESS's healing penalty applies to every heal and regeneration tick (floored at 20% of normal healing). HARVESTER's drop bonus is additive on the Soul pickup roll and value, so it does not multiply with Soulbound, TYCOON, MIDAS TOUCH or event Soul multipliers; in Party Co-op the drop roll uses the stats of the survivor who landed the killing blow.

### Endless Cursed Contracts

Past the wave-40 clear, every 10th wave (50, 60, 70, ...) ends in a Gate that offers a Cursed Contract alongside the normal routes. Cursed Contracts are always opt-in: the Gate previews the contract, its risk and its reward, and the toggle starts on DECLINE. Taking one replaces any active Cursed Contract (one per run) and stacks with the normal route Contract.

- **Depths:** the first offer is Depth 1, the next Depth 2 and the third Depth 3; the depth caps at 3 and the contract's numbers scale with it.
- **Five contracts:** Blood Price (enemy damage), Iron Veil (enemy HP), Swarmfall (spawn count), Hunger (healing) and Ember Storm (hazard rate and damage). Each pays a Cursed Souls bonus (20-55%) to the end-of-run Souls multiplier.
- **Records:** the save tracks `cursed_depth` (deepest Cursed Contract wave taken) and `descent.cursed_seen`; the RECORDS band shows CURSED DEPTH, the HUD and death screen show the active contract, and the Codex DESCENT tab lists all five with their seen state.
- **Co-op:** the host previews and chooses; the guest sees the same read-only offer and the host's choice is mirrored, with the curse applied to the shared run.
- **Daily:** the Daily's fixed route never offers a Cursed Contract.

---

## Seasonal events

Seasons are date-gated events driven by one data registry in `data/seasonal.gd`. One season is active at a time, on local time; outside its window its content is hidden, not deleted. The main menu shows the seasonal banner and countdown, the run HUD shows a season tag, and the event hub explains the live season (or the next one to open) and shows your local record for it: track progress or badge + title, best wave and cards collected.

### Winterfest

**Winterfest** runs **December 1 through January 6 (local time)** every year.

- The event hub offers **ENTER FROSTFALL**, which starts a guaranteed Frostfall Village run.
- **Frostfall Village** adds snow, pines, gift piles, lanterns, Santa hats and telegraphed icefall vents.
- **Krampus** and the **Frost Monarch** take the first two boss slots in event runs. Their first defeats each pay **+80 Souls**.
- **Winter gift chests** replace normal boss chests during event runs. Gifts are tracked in the save and the event hub.
- **Six event cards** are added to the draft pool while the event is live, each capped at 2 stacks. All require at least Rare; Holiday Spirit requires Epic.
- Collecting **3 unique event cards** across event runs (tracked in the save) pays a one-time **+120 Souls** collection reward.
- The Codex gains a **WINTERFEST** tab with card collection, boss badges and collection reward state.
- When the event is off, the event cards are filtered out and Frostfall does not roll. The event hub and WINTERFEST tab stay visible; the hub's ENTER FROSTFALL button is disabled and reads RETURNS DEC 1, and the tab reads OFF SEASON.

### Winterfest cards

| Card | Min rarity | Max stacks | Effect per stack |
| --- | --- | ---: | --- |
| Candy Cane Rounds | Rare | 2 | +1 pierce, +1.5% crit chance |
| Snowball Arsenal | Rare | 2 | +0.55 projectile, +3% slow, +5% bullet speed |
| Jingle Bell Blades | Rare | 2 | +0.45 orbit, +3% move speed, +3% fire rate |
| Gift of Giving | Rare | 2 | +8% Souls, +5 Luck, +5% XP |
| Frostbite Tips | Rare | 2 | +1 cryo, +2.5% slow, +3% range |
| Holiday Spirit | Epic | 2 | +6% damage, +0.2 regen, +12 max HP |

### Blood Moon

**Blood Moon** runs **October 1 through October 31 (local time)** every year.

- The event hub offers **ENTER CRIMSON MIRE**, which starts a guaranteed Crimson Mire run.
- **Crimson Mire** reuses Bone Orchard's palette and language: bone-white trees, bones, a red wash and bone-ring totems, with ember drift in the ambient overlay.
- **Sanguine Stag** and **Mire Sovereign** take the first two boss slots in event runs. Their first defeats each pay **+80 Souls**.
- **Blood gift chests** replace normal boss chests during event runs. Gifts are tracked in the save and the event hub.
- **Six Blood Moon cards** are added to the draft pool while the event is live, each capped at 2 stacks. All require at least Rare; Blood Moon Blessing requires Epic.
- Collecting **3 unique Blood Moon cards** across event runs pays a one-time **+120 Souls** collection reward.
- **Event track:** six steps - enter the Crimson Mire, defeat the Sanguine Stag, defeat the Mire Sovereign, clear Act II in the Crimson Mire, collect 3 Blood Moon cards, open 3 Blood gifts. Each step pays Souls once; finishing the track pays the **BLOOD MOON** badge, the **Mirewalker** title and **+200 Souls** once. No reward grants permanent stats.
- The Codex gains a **BLOOD MOON** tab with card collection, boss badges and collection reward state.
- When the event is off, the event cards are filtered out and Crimson Mire does not roll. The event hub and BLOOD MOON tab stay visible; the hub's ENTER CRIMSON MIRE button is disabled and reads RETURNS OCT 1, and the tab reads OFF SEASON.
- Blood Moon has **no event rule**: after the content playtests there was no clear, readable twist that did not duplicate a mechanic or stack a hidden modifier with Contracts/Threat (roadmap revision 19).

### Blood Moon cards

| Card | Min rarity | Max stacks | Effect per stack |
| --- | --- | ---: | --- |
| Blood Tithe | Rare | 2 | +0.25 HP per kill, +10 max HP |
| Crimson Edge | Rare | 2 | +2% crit chance, +10% crit damage |
| Rot Bloom | Rare | 2 | +2 burn damage per second, +2% slow on hit |
| Grave Tide | Rare | 2 | +0.25 shockwave power, +1 Armor |
| Night Hunt | Rare | 2 | +4% move speed, +4% fire rate |
| Blood Moon Blessing | Epic | 2 | +6% damage, +6% Soul gain, +0.15 HP per second regeneration |

### Season records

Season records are local only and stored in the save's season blocks (`winterfest`, `blood_moon`). Each season tracks runs, gifts, defeated bosses, cards found, collection claimed, best run (wave, act, Souls, cleared), best wave in its biome, track progress, badge and title. The profile's **SEASONS** section shows badge/title + track, best run and Codex completion per season. Old saves backfill the new keys with defaults; Winterfest progress and old badges are untouched.

### Testing the window

`--date YYYY-MM-DD` drives the seasonal clock, `--event` forces Winterfest live, `--event=<id>` forces a named season and `--no-event` forces every season off, regardless of the date. `--eventmenu` opens the event hub, `--eventfest` runs the Winterfest scenario, `--eventmoon` runs the Blood Moon scenario end to end, and `--season` proves both windows on their boundaries, one season at a time, with no leak into normal runs or the other season.

---

## Settings and accessibility

Settings are split into four groups.

### Audio

| Setting | Default | Notes |
| --- | ---: | --- |
| Music volume | 0.55 | 0 to 1 |
| SFX volume | 0.85 | 0 to 1 |
| Mute all audio | Off | Overrides both volumes |
| Music & credits | - | Opens the credits/licensing screen |

### Display

| Setting | Default | Notes |
| --- | ---: | --- |
| Low-end device mode | Off | Trims visual load: fewer bodies/bullets, shorter draw range, slower cosmetic redraws, no damage-number popups and softer shake. Balance and wave pacing are unchanged. The old 45 FPS clamp is intentionally off so V-Sync decides the frame rate. |
| Fullscreen | Off | Applied to the window |
| Damage numbers | On | Turn off for a cleaner screen |
| Screen shake | 1.0 | 0 to 1.5 multiplier; 0 disables shake |
| FPS / entity counters | Off | Shows frame rate and live counts |
| Auto performance | On | Adaptive quality steps effects down when FPS falls below 50 and back up above 58 |
| Effects density | 1.0 | 0.25 to 1.0; scales particles and cosmetic effects |
| On-screen stick | Device-dependent | Forces the touch layout for testing |

### Run flow

| Setting | Default | Notes |
| --- | ---: | --- |
| Auto-restart after death | Off | Restarts after a 5 second delay |
| Auto-pick cards | Off | Requires the Auto-Pilot rebirth upgrade; uses the priority list |

Auto-Pick priority can be reordered. The default starts with damage, fire rate, max HP, extra projectile, armor and keeps climbing through the full card pool.

### Access

The lobby's OPTIONS pane carries the comfort switches, and the three that matter most also sit as one-click chips on the PLAY pane.

| Setting | Default | Notes |
| --- | ---: | --- |
| Reduced motion | Off | Master switch. Zeroes camera shake (over and above the shake slider), hides snowfall and freezes the lobby's drifting spores. Gameplay is untouched. |
| Signal mode | Off | Nothing is carried by colour alone: draft cards print `TIER n/5`, damage numbers print `CRIT`, and toggles spell out `ON` / `OFF`. |
| Text size | 100% | Cycles 100 / 115 / 130% for lobby titles and subtitles. |
| Banners & flourishes | On | Off turns boss and wave banners into quiet toasts. Banners can also be dismissed early mid-run. |
| Audio mix | Standard | Loud (music 0.75 / sfx 1.00), Standard (0.55 / 0.85) and Quiet (0.32 / 0.60). |
| High contrast | Off | One multiplier thickens and brightens every panel, card, pill and progress bar in the lobby, the HUD and every overlay. |
| UI sounds | On | Menu blips and page ticks only. Off leaves gameplay audio alone. |

Every switch is also in the in-run pause settings, under **Comfort & Access**, so a run in progress does not have to be abandoned to change one.

Access settings are cosmetic by contract: turning every one of them on leaves `compute_stats()` byte-identical, and the `--lobby` harness asserts it.

Full input remapping and layered music intensity remain deferred. Phone safe-area insets are implemented in `autoload/mobile.gd` (`safe_insets()` / `apply_root()`).

---

## Saving and progress

The save is a JSON file at:

```text
user://rng_zombie_survivors_save.json
```

On Windows that is under the Godot user-data folder (`%APPDATA%/Godot/app_userdata/RNG Zombie Survivors/`). The game keeps a **`.bak`** copy of the previous successful save. If the main file is missing, malformed or partially corrupted, the loader falls back to the backup and merges it with defaults so old saves keep working after updates.

Progress stored in the save:

- Souls, Rebirth Points and Rebirth count
- Skill-tree ranks and rebirth upgrade ranks
- Unlocks: rebirth, 5x speed, Auto-Pick
- Highest wave, career kills/bosses/goldens/runs, total Souls earned, play time
- Life Souls and life best wave (used for prestige gain)
- Discovered synergies, evolutions and enemies
- `cursed_depth` (deepest Cursed Contract wave taken, default 0) and `descent.cursed_seen` (which Cursed Contracts have been offered)
- Season state per season (`winterfest`, `blood_moon`): runs, gifts, defeated event bosses, cards found, collection claimed, best run, track progress, badge and title (Winterfest keeps its legacy `event_cards_found` list)
- `tutorial_seen` (the first-run briefing only shows once)
- Settings, including volumes, shake, damage numbers, fullscreen, auto-restart, low-end mode and the Auto-Pick priority list

The schema is versioned (currently version 2). New fields are merged into old saves; missing values get defaults. A malformed save falls back to its `.bak`, and `--test-save` uses a separate file so a test cannot touch real progress.

For testing, `--test-save` redirects writes to `user://rng_zombie_survivors_test_save.json`, leaving the real save alone.

---

## Online leaderboards and cloud save

The **ONLINE LADDER** card on the lobby's PLAY page opens a panel with two global boards and a cloud save slot. It is backed by Supabase (project `wrnsgderoroqvommsskp`) and uses only the public publishable key in the client — every table is private behind Row Level Security and reached only through the SECURITY DEFINER RPCs in [`supabase/schema.sql`](supabase/schema.sql).

- **TODAY'S DAILY** ranks every finished attempt on today's UTC Daily route (Threat 2). Past-date practice and future dates are never submitted.
- **ALL-TIME DESCENT** ranks each device's best run across all Descents, with Threat, Act, Wave, clears, kills and Souls in the rating.
- **Rating:** `cleared*1,000,000 + act*100,000 + wave*1,000 + threat*50,000 + kills*5 + souls`. One player keeps only their best score per board/day; a weaker retry never replaces it.
- **Submission is automatic** when `GameState.end_run()` finishes a run. The local result is written first, so submitting never blocks the results screen and never changes offline progress. While offline, the panel shows OFFLINE and the game keeps working; the next finished run submits when the connection is back.
- **Identity is a device key**, a random 48-character bearer token generated once and kept in the save (`online.device_key`). There are no accounts or passwords. The display name (2-20 characters) can be changed in the panel; it is sanitised client- and server-side.
- **Cloud save:** BACK UP SAVE uploads the same checksummed `rz-save` export used by LIVING GAME. RESTORE FROM CLOUD asks for a second confirming click, keeps a `.bak` of the local save and validates the document through the normal importer before replacing anything.

Files: `autoload/online.gd` (client, device key, queue, RPC calls), `scripts/ui/online_overlay.gd` (panel), `supabase/schema.sql` (tables, RPCs, RLS, grants) and `supabase/README.md` (backend setup and live checks). The live gate is `--online`, which runs against the real project with the publishable key.

To remove the regression gate's own ladder rows after a test run, run this once in the Supabase SQL Editor:

```sql
delete from public.rng_players where device_key in (
  'rng_online_gate_test_key_0123456789',
  'probe_device_key_0123456789abcdef'
);
-- Browser-test rows (default "Survivor-XXXX" names, later renamed "BrowserTester"):
delete from public.rng_players where name = 'BrowserTester' or name like 'Survivor-%';
```

Scores and cloud saves follow the player row through `on delete cascade`.

On the Web export, requests go through the browser's `fetch()` via `JavaScriptBridge` instead of Godot's `HTTPRequest`: Supabase gzips its JSON responses and the Godot web HTTP client failed to decode them, which left every call as a network error while CORS itself was fine. Native builds keep using `HTTPRequest`.

---

## Party Co-op (two players)

The **PARTY CO-OP** card next to ONLINE LADDER on the PLAY page opens a room panel. One player hosts (a 5-character room code is shown in large text), the other types the code and joins, the guest marks READY UP, and the host presses START RUN. Both machines then load the same run together. The arena is 9200 x 9200 (doubled for two players).

- **Host-authoritative:** the host's machine simulates the whole arena (zombies, hazards, bullets, drops, waves, bosses) and streams snapshots at 12 Hz to the guest; the guest sends its movement input at 12 Hz. Guest bodies, guns, orbit blades and shockwaves are simulated on the host with the guest's own stats, so both players really fight.
- **Shared game speed:** the host owns the clock. Either player can press the speed button (or `T`): the guest's press asks the host to cycle, the host applies it and every snapshot carries the speed so both screens run at the same 1x / 2x / 3x rate (the guest's HUD shows the same speed and a `Game speed: 3x` notice).
- **What the guest sees:** a mirror copy of the arena (zombies, boss bar, wave tracker, kills/quota, shared level/XP, Souls), its own responsive movement, its own partner body for the host, and the same party HUD panel with HP, state and link latency.
- **Builds and drafts:** XP is shared (one level means one draft beat for both). Each player picks from their own three cards; the guest's cards are rolled on the host from the guest's own build and sent over, and the guest picks with the normal draft screen (a 20 s deadline auto-picks if they miss it). The guest's pick is applied to its authoritative survivor on the host immediately.
- **Damage and revives:** zombies target the nearest upright survivor. Damage lands on the right player. Going down uses the same bleed-out / revive rules as a party run; a party wipe ends the run for both.
- **Ending:** when the run ends (wipe, or the host quits mid-run) the host sends the party tallies and each machine banks its own run locally and shows its own results screen. A lost partner is reported on screen; the host carries on solo, and the guest is told the host disconnected.
- **Transport:** Supabase Realtime (Phoenix channel) at `wss://wrnsgderoroqvommsskp.supabase.co/realtime/v1/websocket` with the same public key, one channel per room (`realtime:room:rngcoop_<CODE>`), broadcast only - no new tables or policies are needed. Snapshots are compact JSON (see `scripts/net/coop_codec.gd`) and stay well under the channel payload limit.
- **Lag and dropped links (v2.3.1):** a run is no longer ended by a link hiccup. When the relay link goes silent (request timeouts, a proxy stall, a closed upstream) the client marks the link lost, keeps simulating the run locally, shows a `RECONNECTING...` strip with a countdown and reconnects on its own (exponential backoff up to 4 s) for up to 20 s; the host accepts the same guest back mid-run (`join_req` -> `join_ok`/`rejoined` + `resync`), un-flags its survivor and resumes snapshots. The host's guest-silence watchdog is 12 s and paused while the host itself is linking, and it holds the partner's survivor still while the partner's link is quiet instead of walking it with the last input. On the poll transport, timed-out/cancelled requests are retried (channel epochs ignore stale completions), an idle long-poll is parked even before the channel join is acknowledged, and no-progress for 6.5 s restarts the poll session; a reconnect through a dead primary relay switches to the other public relay after 6 s. Only a link that stays down for the whole 20 s grace ends the run. The guest's snapshot reconciliation compares the host's view with the guest's own position from one ping ago, so high ping no longer drags the guest backwards every snapshot.
- **Relay (school / network filters):** some networks (e.g. the iboss filter) block the host name `*.supabase.co`, so the direct WebSocket never opens. The PARTY CO-OP panel has a **RELAY URL** field (also `?relay=wss://host` on the page address, `--relay` on desktop, or `RNG_RELAY_URL`): when set, co-op connects to that relay instead, which forwards the raw frames to Supabase Realtime - the protocol is unchanged and the status reads `CONNECTED VIA RELAY`. The upstream URL is hidden in a base64url token (`/ws?b=...`) so URL-scanning filters cannot see `supabase.co`. If the relay WebSocket is refused (filters that block all WebSockets - `wstest.html` on the site tests this), the game falls back automatically to the relay's HTTPS poll transport (`/poll/send`, with an idle `wait=` long-poll and queued incoming frames piggybacked on every response). The client runs up to six requests in parallel so a slow (~300 ms) school proxy does not stack up queueing delay; the measured link ping uses the same frames. **Lowest ping:** the relay also shortcuts frames between clients that share it, so when both players use the same relay instance (both paste e.g. `wss://rng-coop-relay-production.up.railway.app` or `wss://rng-coop-relay.onrender.com` into RELAY URL) co-op skips Supabase entirely and the ping drops further; players on different relays still connect through Supabase as before. The relay is `relay/server.js` (Node + `ws`, one file, health check `/health`); see [relay/README.md](relay/README.md) for running and deploying it (Render blueprint, Railway, Docker, tunnel) and for the Secure-DNS alternative.
- **Offline / headless safety:** in solo play and in headless test runs the network is inert unless a co-op gate flag (`--coop-gate`, `--coop-lobby-gate`) is passed.

Files: `autoload/net.gd` (room protocol, lobby, snapshot/event/draft plumbing, reconnection, relay transport), `scripts/net/coop_codec.gd` (compact snapshot codec), `scripts/ui/party_overlay.gd` (lobby panel incl. RELAY URL field), `scripts/game/remote_survivor.gd` (partner body), `relay/` (co-op relay server), `scripts/debug/capture.gd` (`--coop-gate`, `--coop-lobby-gate`) and `tests/coop_lobby.ps1` + `tests/coop_gate.ps1` + `tests/coop_relay_gate.ps1` + `tests/coop_lag_gate.ps1` (two-process headless gates, also run as the `coop`, `coop_relay` and `coop_lag` entries of `tests/run_suite.ps1`; the lag gate puts a slow / stalling HTTP proxy that refuses WebSockets between the game and the relay and checks the guest survives a stall without losing the round). `GameState` gained a second `RunPlayer` per survivor with shared run state, per-player stats/upgrades and the co-op helper calls used by `game.gd`.

---

## How the project is built

### Architecture

The game is a small Godot 4 project with a thin scene layer and most logic in scripts and data files. Autoload singletons: **Balance**, **Art**, **SaveManager**, **GameState**, **UpgradeDatabase**, **SkillTreeDatabase**, **RebirthDatabase**, **AudioManager**, **Capture**, **Mobile**, **Seasonal**, **Credits**, **DescentDatabase**, **DailyRun**, **Online** and **Net** (co-op rooms).

| Path | Role |
| --- | --- |
| `project.godot` | Godot 4.7 project settings; main scene is `scenes/main_menu.tscn` |
| `scenes/game.tscn` + `scripts/game/game.gd` | Arena orchestrator: waves, spawns, pools, drops, targeting, bosses, event hooks |
| `scripts/game/player.gd` | Movement, auto-target/fire, i-frames, regen, orbit/shockwave, camera shake |
| `scripts/game/zombie.gd` | All enemy and boss behavior, shields, status effects, visuals |
| `scripts/game/bullet.gd`, `xp_gem.gd`, `soul_drop.gd`, `chest.gd`, `damage_number.gd` | Projectiles, pickups and feedback entities |
| `scripts/game/arena.gd`, `hazard_field.gd`, `spatial_grid.gd`, `entity_art.gd` | Arena drawing, biome hazards, the 140-unit targeting grid, procedural art |
| `scripts/ui/` | Main menu, HUD, draft, pause, death, skill tree, rebirth, settings, codex, event hub, touch controls, tutorial and credits |
| `data/balance.gd` | Every tuning constant: stats, caps, waves, cards, synergies, biomes, Souls, themes |
| `data/upgrade_database.gd` | 27 base cards, 4 evolutions, 6 Winterfest cards, 6 Blood Moon cards, rarity weights and card text |
| `data/skill_tree_database.gd` | 140-node, 5-branch permanent tree, prerequisites, costs and effects |
| `data/rebirth_database.gd` | 12 rebirth upgrades |
| `data/seasonal.gd` | Season registry: windows, palettes, biomes, bosses, cards, rewards, track, countdown and test overrides |
| `data/credits.gd` | Public links and music credits |
| `autoload/game_state.gd` | Run lifecycle, offers, card application, stats, Souls, rebirth |
| `autoload/save_manager.gd` | JSON load/save, defaults merge, backup fallback |
| `autoload/audio_manager.gd` | Procedural SFX and the bundled `audio/conner_game.mp3` soundtrack |
| `autoload/mobile.gd` | Touch detection, safe insets and mobile/UI mode |
| `autoload/art_cache.gd` | Cached procedural drawing resources |
| `autoload/online.gd` | Supabase client: device identity, leaderboard submit/fetch, cloud save, presence |
| `autoload/net.gd` | Co-op rooms over Supabase Realtime WebSocket: lobby, host snapshots, guest input, events, drafts, run-over |
| `scripts/net/coop_codec.gd` | Compact snapshot encoder/decoder for co-op (players, entities, header) |
| `scripts/game/remote_survivor.gd` | The partner's body node: host-moved or guest-rendered, name/HP/downed tags |
| `scripts/ui/online_overlay.gd` | ONLINE LADDER panel: boards, name, cloud backup/restore |
| `scripts/ui/party_overlay.gd` | PARTY CO-OP panel: host/join by code, roster, ready, start, RELAY URL |
| `relay/server.js`, `relay/package.json`, `relay/render.yaml`, `relay/Dockerfile` | Co-op WebSocket relay for networks that block `*.supabase.co` (see `relay/README.md`) |
| `supabase/schema.sql` | Online backend schema: tables, RPCs, RLS lockdown, grants |
| `scripts/debug/capture.gd` | Dev-only capture, stress and benchmark harness |
| `tests/` | Captured screenshots and verification logs |

### Performance design

The project treats wave-30 performance as a hard budget:

- Zombies, bullets, gems, Souls and damage numbers are pooled.
- A 140-unit spatial grid makes targeting and separation cheaper than scanning the whole horde.
- Crowd updates are throttled in a way that scales with the speed multiplier, so 2x and 5x cost roughly what 1x costs in AI ticks.
- Damage-number popups are throttled to a handful per frame and capped, instead of one label per hit.
- Gems and Souls merge above their caps, and off-screen entities outside the draw-cull range (1000 units, 880 in low-end) skip drawing.
- Player projectiles cap at 400; the horde caps at 200 enemies.
- Adaptive quality steps visual effects down when the frame rate drops and back up when it recovers.
- Low-end mode further reduces body/bullet caps, draw range and cosmetic redraw cadence; gameplay numbers do not change.

### Art and audio

All core art is procedural and generated in-engine, so there are no external sprite dependencies for gameplay readability. Sound effects are synthesized in-engine. The soundtrack ships as a single bundled file, `audio/conner_game.mp3`, and loops in every mode on every platform. Nothing streams from a third-party player: there is no YouTube embed, no radio panel and no online music dependency, so the Web build stays fully offline once loaded. Browsers lock audio until the first click, tap or key press; the soundtrack starts on that gesture and restarts itself if the audio device opens late.

---

## Running, testing and exporting

### Run from source

1. Install Godot 4.7 (standard build, not .NET).
2. Open `project.godot` in the editor, or run:

```bash
godot --path .
```

3. The main menu scene loads first. Press F5 in the editor if you change the entry scene.

### Web export

The export preset is named **Web** and writes to `build/web/index.html`:

```bash
godot --headless --path . --export-release Web build/web/index.html
```

A ready-to-serve build already exists in `build/web/`. Because browsers restrict local file loading, serve it with a local HTTP server rather than opening `index.html` directly, for example:

```bash
python -m http.server 8000 --directory build/web
```

Then open `http://localhost:8000/`.

### Test and capture flags

The debug harness is dev-only and only spins up when a capture flag is supplied. Its screenshots and logs go to `tests/`, which the Web export filter excludes. Useful flags, passed after `--`:

| Flag | Purpose |
| --- | --- |
| `--smoke` | Boot/parse smoke test; logs SMOKE_OK |
| `--smokedeath` | Quick lethal-hit and results-screen gate |
| `--lobby` | Main-menu page, settings and records gate |
| `--meta` | Meta screens, records, and the lobby's promised start wave vs. the real one (also prints `META_START_WAVE`) |
| `--tree` | Deep Constellation gate: the 140-node budget, the frozen legacy costs, bulk-buy exactness, old-rank preservation, the new effect hooks, and the five-tab tree screen building |
| `--codex` | Seven-tab Codex render and navigation gate |
| `--descent` | Four-Act run, boss guard, clear and victory buttons |
| `--gates` | Gate routes, Contract/Boons, responsive layout (add `--touch` for compact) |
| `--endless` | Endless Cursed Contracts: wave-50 preview and opt-in, depth scaling, replacement, cap, save round-trip, results/history, wave-50 boss Gate, guest offer/choice handlers |
| `--arsenal` | v2.5 mechanics: Absolute Zero freeze/shatter, Carpet Bomb bomblets, Breach Volley bolts and shield break, RECKLESS and HARVESTER stat and drop checks |
| `--contract` | All 10 Contracts, effects and Gate rewards (optional `--contract <id>`) |
| `--threat` | Threat unlock ladder, clamping and titles |
| `--daily` | Local Daily seed, route, 1x lock and bank-once rule |
| `--online` | Live Supabase gate: identity, score submit/best-only/rank, past-Daily rejection, cloud backup + restore, lobby ONLINE panel rendering live data (network required) |
| `--coop-lobby-gate` | Headless lobby half of the two-process co-op gate (`tests/coop_lobby.ps1`) |
| `--coop-gate` | Two-process co-op run gate: host/guest enter the arena, snapshots, mirrors, drafts (`--coop-quit` adds the host-quit / guest run-over check; run via `tests/coop_gate.ps1`) |
| `--coop-endless` | Two-process co-op Cursed Contract gate: host opens the wave-50 Gate, the guest sees the read-only preview, the host's choice is mirrored and the curse lands on both (run via `tests/coop_endless_gate.ps1` / the `coop_endless` suite entry) |
| `--relay=<url>` | Connect co-op through a relay instead of Supabase directly (also `?relay=` on web, `RNG_RELAY_URL`, or the RELAY URL field in the PARTY CO-OP panel); `tests/coop_relay_gate.ps1` / the `coop_relay` suite entry run the gate through `relay/server.js`; `tests/coop_lag_gate.ps1` / `coop_lag` run it through `tests/_lag_proxy.js` (150 ms each way, WebSockets refused, periodic stalls) |
| `--treeperf` | Frame-time probe for the skill tree screen (CPU ms per frame when not headless) |
| `--seedcheck` | Same-seed draft determinism gate |
| `--playtest` | AI playtest bot: plays whole runs through real input (see below) |
| `--downed` | Last Stand revive and failure-clock gate |
| `--bench40` | Saturated wave-40 body-cap benchmark |
| `--migration` | v1/v1.8 save migration and defaults gate |
| `--capture` | General screenshot capture mode |
| `--gallery` | Enemy/gallery capture |
| `--mobile` | Force the touch/mobile layout |
| `--perf` | Performance sample |
| `--stress` | 200-zombie stress scene |
| `--weapons` | Weapon audit / balance report |
| `--bench30` | Saturated wave-30 benchmark (also `?bench30=1` on web) |
| `--audio` | Soundtrack gate: stream, bus, output peak and loop wrap (also `?audiotest=1` on web) |
| `?audiowatch=1` | Web-only: logs the soundtrack position every second for 45 seconds to prove the loop |
| `--sim` / `--simlong` | Simulated run / long simulation |
| `--combat` | Combat scenario capture |
| `--boss` | Boss scenario capture |
| `--profile` | Profile overlay render and badge gate (add `--profile-small --touch` for the compact layout) |
| `--achievements` | Achievement unlock, backfill and toast-coalescing gate |
| `--eventmenu` | Open the seasonal event hub |
| `--eventfest` | Winterfest scenario capture |
| `--eventmoon` | Blood Moon scenario: Crimson Mire, both bosses, six cards, track, badge + title |
| `--season` | Season window matrix, one-at-a-time sweep, leak checks and Winterfest parity |
| `--date <YYYY-MM-DD>` | Test clock for the seasonal window |
| `--event` / `--event=<id>` / `--no-event` | Force Winterfest, a named season, or every season off |
| `--biome <id>` | Force the next run's biome (test harnesses) |
| `--test-save` | Use an isolated test save file |
| `--seed <n>` | Fixed seed for reproducible runs |

Example:

```bash
godot --headless --path . -- --smoke --test-save
```

Captured screenshots and logs land in `tests/` (the folder is in the export exclusion filter).

### The playtest bot

`--playtest` starts an AI that plays the game the way a person does, so a whole run can be exercised without anyone at the keyboard. It never reaches into gameplay to make things happen: it walks by pressing the real move actions (the same path WASD, a d-pad or a stick takes), drafts cards and picks Gate routes by sending real key events to whichever overlay is open, and presses Last Stand and RETRY the same way. While it plays it checks the bug it was written for: the wave number and the `kills / quota` tracker always describe the same wave, on the HUD as well as in the run state, across wave advances and across deaths and retries.

| Flag | Purpose |
| --- | --- |
| `--playtest-frames N` | Stop after N frames (default 9000) |
| `--playtest-seed N` | Fix the run seed |
| `--playtest-quit-after N` | Quit after N completed runs |
| `--playtest-die-at-wave N` | Stress mode: end the first N runs with a real death, then press RETRY from the results screen |
| `--playtest-start-wave N` | First run starts on wave N (buys Fast Forward in memory, like a save that owns it) |
| `--playtest-miss-quota` | Fault injection: start on the right wave with another wave's kill goal and assert the HUD still draws the right one |
| `--playtest-shots` | Save screenshots to `tests/playtest_*.png` |

It also fails if a run does not start on the wave the lobby promised (Fast Forward / Fast Start), if that wave does not come with its own kill goal, or if the first banner does not name it.

It prints `PLAYTEST_OK` or `PLAYTEST_FAIL` (with the list of failures) and exits 0 or 1, so it drops straight into a test pipeline:

```bash
godot --headless --path . -- --playtest --playtest-frames 4000 --playtest-seed 7 --test-save
```

`tests/run_playtest.ps1` wraps that and leaves the full log in `tests/playtest.log`. The regression sweep `tests/run_v19.ps1` runs the bot twice: `waveplaytest` (a normal run) and `retryplaytest` (stress mode, three lives in a row that must each start clean).

### The start-wave test

`tests/run_start_wave_test.tscn` boots the real `game.tscn` once per case (no upgrades, Fast Forward rank 1, rank 2, and Fast Forward + Fast Start) and checks what a player sees on the first screen: the run starts on the wave the lobby showed, with that wave's kill goal, a zeroed kill counter, `WAVE y` in the first banner, and a moving wave number after one clear.

```bash
godot --headless --path . res://tests/run_start_wave_test.tscn
```

It prints `START_WAVE_OK` / `START_WAVE_FAIL <reason>` and touches nothing on disk.

### Running the whole suite

`tests/run_suite.ps1` runs every headless harness on the test save, saves the test save before the first test and restores it after the last, and prints one line per check:

```bash
powershell -File tests\run_suite.ps1                # the quick set
powershell -File tests\run_suite.ps1 -Long          # + simlong and long playtests
powershell -File tests\run_suite.ps1 -Only "meta lobby startwave"
```

It exits non-zero and names the failing checks when anything fails. Order matters here for the same reason it matters in `run_v19.ps1`: `--meta` runs a real rebirth and `--saveaudit` zeroes Souls, so checks that read those fields run before them.

---

## Update history

Dates are intentionally omitted; each milestone ships when it is readable, stable and fun. The canonical changelog and the full plans live in [`ROADMAP.md`](ROADMAP.md), [`PLAN-v1.6.md`](PLAN-v1.6.md), [`PLAN-v1.7.md`](PLAN-v1.7.md), [`PLAN-v1.8.md`](PLAN-v1.8.md) and [`PLAN-v1.9.md`](PLAN-v1.9.md).

| Version | Theme | Highlights |
| --- | --- | --- |
| **1.0** | Launch | Endless waves, card drafts, Souls, rebirth and the skill tree. |
| **1.1** | First Steps | Four-page Survival Briefing, HOW TO PLAY entry, first-run tutorial flag, corrected control hints, UI polish. |
| **1.2** | Build Craft | Four weapon evolutions, 12 behavior upgrades, Build Codex, damage breakdown, earned rerolls/banishes. |
| **1.3** | Bestiary | Bulwark, Burrower and Shrieker; elite modifiers; Siege Warden; Ash Yard; Bestiary tab; first-sight callouts. |
| **1.4** | Frame Perfect | Adaptive quality ladder, batched rendering, audio pooling, Web/video settings, weapon balance pass, damage breakdown. |
| **1.5** | Winterfest | Frostfall Village, Krampus and Frost Monarch, six event cards, gift chests, collection rewards, credits screen. |
| **1.5.1** | Low-End & Deep Skills | Low-end mode, 4600 x 4600 arena, 72-node tree (24 per branch), rebuilt constellation UI, fog-of-war progression. |
| **1.5.2** | Performance | Batched entity drawing, lean zombie/bullet simulation, 30 Hz physics on weak hardware, capped pickups, unbounded frame rate. |
| **1.6** | Meta 2.0 | Branch identities and keystone behaviours, four pacts, rebirth preview, 20 achievements, profile showcase, three build presets. |
| **1.6.1** | Audio Hotfix | Web soundtrack unlock on first input, startup music/SFX buses, retry if the browser audio device opens late. |
| **1.7** | Lobby & Access | Survivor Lobby, run history, next-run briefing, reduced motion, signal mode, text scaling, audio mixes, skippable flourishes, high contrast, per-biome bests, time played, day streak, blade crit fix. |
| **1.6.2** | Loop Guard | Soundtrack keeps playing past the file end; watchdog restarts it if a browser ends the stream without the normal finished signal. |
| **1.8** | Winterfest Lobby | Redesigned Survivor Lobby in a Winterfest palette: spruce and gold chrome, a lit garland across the top bar, an evergreen night backdrop with drifting flakes, and recoloured cards, nav rail and side panel. Second Wind now goes DOWN before it goes out, with a bleed-out clock and proximity revive. |
| **1.9** | The Descent | Four Acts x 10 waves, bosses at 10/20/30/40, paused three-route Gates after Acts I-III, 10 Contracts, 10 Threats, Boons, a local date-seeded Daily, two new biomes, eight new cards plus two evolutions, 10 new achievements, and a solo Last Stand. |
| **1.9.1** | Descent Fixes | Playtime no longer counts twice; the Daily, its attempts and the day streak all read the same clock; card Boons are real drafts at their own rarity; Famine's Rare card survives the safe road; the wave HUD and the kill quota can no longer disagree, and a retry starts clean; a playtest bot plays whole runs through real input. |
| **1.9.2** | Last Stand & Lobby Fixes | A Last Stand no longer leaves the body stuck downed, which could make a run unlosable; the Threat card explains its own unlock requirement instead of looking dead; the lobby's middle dots were mojibake and are fixed. |
| **2.0.0** | Living Game (offline) | Save export/import with a checksum and a .bak safety copy; versioned challenge codes; a local Daily archive of past UTC dates and their bests; a LIVING GAME card in the lobby. No account, no server, no network. |
| **2.1.0** | Deep Constellation | The skill tree grows from 3 branches (72 nodes) to 5 (140 nodes, 1,000+ ranks): Chaos and Descent join Offense, Defense and Utility, each with two keystones. Bulk buy (1x / 5x / Max) and quick branch navigation. The legacy 72 nodes keep their ranks and costs. |
| **Online** | Online Ladder | Optional Supabase layer: global Today's Daily and All-Time Descent leaderboards, automatic run submission, device-key identity with editable name, cloud save backup/restore, live presence stats and the lobby ONLINE LADDER panel. Local play remains fully offline-capable. |
| **2.5.1** | Absolute Zero boss chill fix | Boss chill stacks now expire after the 3-second chill window like normal zombies, so a boss only takes the 35% deep-chill slow from 4 cold hits within 3 seconds instead of eventually from cold hits spread across a whole fight. `--arsenal` asserts the boss stacks lapse and that 4 hits inside the window still trigger the slow. |
| **2.5.0** | The Arsenal | Three evolutions (Absolute Zero, Carpet Bomb, Breach Volley), two pacts (RECKLESS, HARVESTER), Endless Cursed Contracts every 10 waves past 40 (starting wave 50, opt-in, depths 1-3, host-synced in co-op), balance pass, paged Codex evolutions and Cursed Contracts strip, records/HUD/death/profile markers, additive save fields, `--endless` / `--arsenal` / `--coop-endless` harnesses. |
| **2.4.4** | Records layout fix | The five Descent band cards on the RECORDS pane (Deepest Act, Descent Clears, Top Threat, Daily Best, Contracts) now share one row instead of cascading diagonally down the pane and pushing Recent Runs and Biome Bests off the bottom. `--lobby` asserts the band cards share a row, do not overlap and stay inside the content column. |
| **2.4.3** | Blood Moon icon fix | The Blood Moon `moon` icon polygon was self-intersecting, so Godot failed to triangulate it and the Blood Moon Blessing card showed only its halo. The crescent is now a simple polygon built from the outer and inner circles' left arcs; `--codex` asserts the polygon has no self-intersections and the suite fails on any `triangulation failed` error. |
| **2.4.2** | Playtest fixes | Censer counter text matches its runtime; forced-rarity drafts (card Boons, Famine's promise, Head Start) no longer leak higher-rarity event cards; Shrieker pack calls no longer borrow the live boss's summon type; the Codex bestiary paginates so every counter note fits inside its card; evolution flavor and event card value text wrap inside their cards; the event hub's ENTER button forces the season's biome again; Winterfest's record line shows its collection state instead of an empty track. |
| **2.4.1** | Blood Moon boss fix | Sanguine Stag and Mire Sovereign now render in gameplay: both types are baked into the zombie atlas (`Art.ZOMBIE_VARIANTS`), restoring their silhouettes, HP bars and telegraphs. `--entityids` now fails if any `Balance.ZOMBIE_TYPES` key has no atlas variant. |
| **2.4.0** | Blood Moon | Reusable season framework (registry, one active season, leak tests) with Winterfest parity; Blood Moon (Oct 1-31): Crimson Mire biome, Sanguine Stag and Mire Sovereign bosses, six event cards, blood gifts, six-step event track, BLOOD MOON Codex tab, badge + Mirewalker title, local season records and old-save backfill. |
| **2.3.1** | Guest link fix | Mid-run reconnect grace (20 s) instead of ending the guest's round on a link hiccup: `RECONNECTING...` strip with countdown, host re-accepts the same guest mid-run, 12 s pausable guest-silence watchdog, poll timeout/cancel retries with channel epochs, idle long-poll while joining, backup-relay switch, lag-aware guest position reconciliation. `tests/coop_lag_gate.ps1` (slow/stalling proxy, WebSockets refused). |
| **2.3.0** | Party Co-op + Relay | Two-player online co-op on the 9200 x 9200 arena, co-op relay (`relay/server.js`) for school filters, HTTPS long-poll fallback, local room shortcut, shared speed sync. |
| **2.2.0** | Party Co-op | Two-player online co-op over Supabase Realtime rooms: PARTY CO-OP lobby card (host a room, join by 5-character code, ready up, start), host-authoritative snapshots, partner body and party HUD with link latency, shared XP with per-player card drafts, partner targeting/revives, run-over delivery. Arena doubled to 9200 x 9200 for two. Skill tree screen FPS fix (draw-call batching, repaint only on change). |

### v2.5.1 - Absolute Zero boss chill fix

A one-bug patch for the Absolute Zero evolution shipped in 2.5.0.

- **Boss chill stacks expire again.** `apply_cold()` incremented `chill_stacks` in its boss branch but never set `chill_timer`, and `_tick_status()` only clears `chill_stacks` when `chill_timer` expires. Cold hits spread across an entire boss fight therefore accumulated until they triggered the 35% deep-chill slow (`ABSOLUTE_ZERO_BOSS_SLOW`), instead of requiring 4 cold hits within the 3-second window (`ABSOLUTE_ZERO_CHILL_STACKS` / `ABSOLUTE_ZERO_CHILL_WINDOW`). The boss branch now sets `chill_timer` like the normal-zombie branch, so boss stacks lapse after the window.
- **Regression check.** `--arsenal` now does 3 boss hits, lets the chill window lapse, and asserts one more hit does not trigger the deep-chill slow (`slow_amount` stays below `ABSOLUTE_ZERO_BOSS_SLOW`); it then asserts 4 hits inside the window still trigger it.
- **Verification.** `--arsenal`, `--smoke`, `--meta` (version truth), `--codex`, `--lobby` and the quick suite pass. No wave pacing, boss rotation, draft pool or offline behavior changed.

### v2.5.0 - The Arsenal

The full v2.5 milestone: three evolutions, two pacts, Endless Cursed Contracts, a balance pass and the verification and docs to back them. Nothing was cut.

- **Three evolutions.** **Absolute Zero** (Frost Rounds x3 + Cryo Nova x2): 4 cold hits within 3 seconds freeze a non-boss zombie for 1.4 seconds (no move, no attack); frozen zombies take +25% damage and shatter on death for 75% of the last hit in a 120 radius, up to 6 targets, with an 8-shatter-per-frame cap. Bosses instead take a 35% slow for 1.5 seconds. Also +1 cryo and +8% slow. **Carpet Bomb** (Explosive Rounds x3 + Cluster Payload x2): every depth-0 explosion scatters 4 delayed bomblets (0.12 second stagger, 45% radius, 28% damage, 85% offset), capped at 10 waiting bomblets; depth-1 blasts still respect `EXPLOSION_MAX_TARGETS`. Also +0.5 explosion power and +1 cluster. **Breach Volley** (AP Rounds x3 + Sunder Rounds x2): each shot becomes 3 bolts in a 5-degree fan at 38% damage, +1 pierce, 85% range and 95% speed; hits mark the target (+15% damage taken for 2 seconds) and break its shield arc for 2.5 seconds. Also +1 pierce and +1 sunder. Railgun keeps its long-line identity and both can be owned.
- **Two pacts.** **RECKLESS**: +60% damage, +20% fire rate; -40% max HP, -30% healing (heals and regen floored at 20% of normal). **HARVESTER**: +6% Soul drop chance, +1 Soul per drop; -20% damage, -15% max HP. Both show their bonus and cost lines in the next-run briefing. Harvester's drop bonus is additive on the pickup roll and value, so it never double-dips with Soulbound, TYCOON, MIDAS TOUCH or event multipliers; in co-op the drop roll uses the killer's stats.
- **Endless Cursed Contracts.** From wave 50, every 10th wave (50, 60, 70, ...) ends in a Gate that offers one Cursed Contract. It is always opt-in (the toggle starts on DECLINE), one is active per run (a new one replaces the old) and it stacks with the normal route Contract. Five contracts - Blood Price (enemy damage), Iron Veil (enemy HP), Swarmfall (spawn count), Hunger (healing) and Ember Storm (hazard rate and damage) - scale across depths 1-3 (wave 50/60/70+) and pay a 20-55% Cursed Souls bonus on the end-of-run multiplier. Wave-50+ act bosses open a Gate instead of a second clear. The Daily never offers one. In co-op the host previews and chooses; the guest sees a read-only preview and the host's choice is mirrored.
- **Records and UI.** RECORDS gains a sixth band card (CURSED DEPTH); the HUD and death screen show the active Cursed Contract; the death screen adds a Cursed Souls bonus row and a Shatter damage source; Profile discovery adds a CURSED DEPTH row; the Codex EVOLUTIONS tab is a paged grid (3x2 wide, 1x3 narrow) for 9 evolutions; the Codex DESCENT tab adds a CURSED CONTRACTS strip (5 cards, seen state, rules, Souls).
- **Save.** Additive only: `cursed_depth` (default 0) and `descent.cursed_seen` (default `[]`); run history records `cursed_depth` and `cursed_id`. Schema stays version 2; malformed values sanitize to defaults; old saves backfill without losing anything.
- **Balance pass.** `--weapons` was cleaned up so the audit measures the synthetic build: the dummy ring is stationary and unkillable, chests and spawns are held, the RNG seed and fire cooldown reset each phase, and the Railgun phase uses Hot Load x3 instead of an arbitrary 1400 speed. Flag-only evolution deltas on the same build (two runs, reproducible within ~1%): FROST_BASE 742 dps -> ABSOLUTE_ZERO 879 (+18%); EXPLOSIVE_BASE 2134 -> CARPET_BOMB 2109 (neutral in the ring, where the base blast already saturates the 10-target cap; the bomblets pay off in denser hordes and the card's +0.5 explosion power and +1 cluster are on top); AP_BASE 708 -> BREACH_VOLLEY 931 (+31%); RAILGUN 834 (+18%). Breach Volley's first pass at 52% per bolt measured +80% and was tuned down to 38% so it does not dominate; no existing card, evolution, pact, boss or biome number was changed. `--simlong --seed 7` reaches wave 40 with no AFK failure; `--boss` passes.
- **Verification.** `--endless`, `--arsenal`, `--coop-endless` join the quick suite; `--meta` asserts the 2.5.0 version truth across the game, docs and site; `--codex`, `--migration`, `--lobby`, `--gates`, `--descent`, `--weapons`, `--simlong`, `--boss`, `--season`, `--eventmoon`, `--smoke` and the quick suite pass. Online Descent submission is untouched (no protocol or snapshot codec changes).

### v2.4.4 - Records layout fix

A one-bug patch for the RECORDS pane, found in a live browser screenshot.

- **The Descent band cards share one row again.** `_draw_records_body()` advanced `y` inside the loop that draws the five band cards (Deepest Act, Descent Clears, Top Threat, Daily Best, Contracts), so each card stepped down and right into a diagonal staircase and pushed Recent Runs and Biome Bests off the pane. `_records_band_rects()` now computes the five rects on one row and `y` advances once after the loop.
- **Empty-history Biome Bests no longer overlaps.** With no runs recorded, `_draw_biome_bests()` was called at a hard-coded `y = 320`, drawing the BIOME BESTS heading on top of the "Finish a run and it lands here." panel. It now starts below the panel (`ry + 54 + 18`), matching the populated path.
- **Regression check.** `--lobby` asserts the five band rects share the same `y`, do not overlap and stay inside the content column; `tests/01p_2_records.png` is recaptured with the fixed layout.
- **Verification.** `--lobby`, `--meta` (version truth), `--smoke` and the quick suite pass; a browser pass on the exported build shows the band on one row with Recent Runs and all six Biome Bests visible.

### v2.4.3 - Blood Moon icon fix

A one-bug patch for the Blood Moon event card icon, found during the v2.4.2 deploy verification.

- **The Blood Moon `moon` icon draws again.** `UiKit.draw_icon("moon")` built the crescent from the right halves of the outer circle and an offset inner ellipse; the inner arc reached x = 1.14r, outside the outer circle, so the polygon crossed itself. Godot logged `Invalid polygon data, triangulation failed` and skipped the shape, leaving the Blood Moon Blessing card with only its faint halo. `UiKit.moon_polygon()` now builds the crescent from the outer circle's left arc and the inner circle's left arc between the two intersection points, a simple polygon.
- **Regression checks.** `--codex` asserts `UiKit.moon_polygon()` has no self-intersections, a positive area and stays inside the outer radius (`MOON_POLY ... crossings=0`), and captures `tests/16c_codex_bloodmoon.png`; `tests/run_suite.ps1` marks any test that logs `triangulation failed` as `POLYGON_ERROR`.
- **Verification.** The quick suite passes (39/39), a 31-case bot sweep across seeds, dates, pacts, Threats, start waves and biomes reports `PLAYTEST_OK` on every case, and a browser pass on the exported build shows the crescent on the Blood Moon Blessing card with no `triangulation failed` logs.

### v2.4.2 - Playtest fixes

A playtest patch for v2.4.1: one wrong bestiary note, one seasonal draft leak, one boss-summon mix-up, and the Codex/event-hub layout bugs the browser pass found.

- **Censer counter text matches the runtime.** The bestiary said the Censer's smoke "hardens the horde", which was never implemented. It now reads: "Break it at range; its smoke pulses 7 damage in a 240 ring and bursts for 20 on death."
- **Forced-rarity drafts no longer leak higher-rarity cards.** `UpgradeDatabase.eligible_ids()` takes a `max_rarity`, and `make_offer()`, co-op guest drafts and Head Start pass the forced rarity. A Free Rare Card Boon or Famine's promise can no longer roll an Epic-only event card (Winterfest's Holiday Spirit, Blood Moon's Blessing) during a live season. This was the intermittent `--boons` failure; `--boons` now asserts the leak is impossible for every season and forced tier.
- **Shrieker pack calls no longer borrow the boss's summon type.** `pack_call` carries the caller's pack type, so a Shrieker alive during the Bellkeeper fight spawns runners/walkers instead of censers (and during the Mire Sovereign, instead of stalkers). `--boss` asserts it.
- **Bestiary pagination.** With 19 enemies the 4x5 grid shrank cards to about 61 px and the counter note drew behind the next row. The bestiary now pages 3 rows (12 cards) at a time with UP/DOWN (or W/S) and a page indicator, and the compact card layout fits small screens. `--codex` asserts every counter fits inside its card.
- **Codex text overflow.** Evolution flavor text wraps inside its card instead of overlapping neighbours; event card value text wraps above its description instead of running effects together.
- **Event hub ENTER forces the season's biome again.** `_start_run()` cleared `forced_biome` right after `_on_event_start()` set it, so ENTER FROSTFALL / ENTER CRIMSON MIRE could start in a random biome. `--eventmenu` now asserts the started run's biome and is part of the quick suite.
- **Season record line for seasons without a track.** Winterfest's hub and profile rows show the collection state instead of "TRACK 0/0".

### v2.4.1 - Blood Moon boss fix

A patch for the two Blood Moon bosses, which were invisible in gameplay in v2.4.0.

- **Sanguine Stag and Mire Sovereign render again.** `autoload/art_cache.gd` now bakes both types into the zombie atlas (`ZOMBIE_VARIANTS`), so `Art.zombie_region()` returns a real tile for them. In v2.4.0 the lookup returned an empty rect and `zombie.gd:_draw()` returned early, which also hid their HP bars and telegraphs. The Codex was unaffected because it draws through `EntityArt.zombie_shape` directly.
- **Regression guard.** `--entityids` now asserts that every key in `Balance.ZOMBIE_TYPES` has a variant in `Art.ZOMBIE_VARIANTS` and a non-empty atlas region, so a missing enemy or boss fails the quick suite.
- **Verification.** `--boss` captures both bosses (`tests/17_boss_sanguine_stag.png`, `tests/18_boss_mire_sovereign.png`); `--smoke`, `--boss`, `--eventmoon`, `--season`, `--entityids`, `--meta`, `--codex`, `--lobby` and the quick suite pass.

### v2.4.0 - Blood Moon

The second seasonal event, built on a reusable season framework rather than a Winterfest fork.

- **Season framework.** `data/seasonal.gd` is now a registry: each season carries its window, palette, biome, bosses, cards, rewards, Codex tab, ambient overlay, overlay copy, track and an optional rule. One season is active at a time; `featured_id()` picks the live season or the next to open. Winterfest is expressed as data in the registry and keeps its legacy `event_cards_found` list and save block, so its cards, bosses, gifts and progress behave exactly as before.
- **Blood Moon (October 1 - October 31, local time).** Crimson Mire biome (Bone Orchard's palette and language with a red wash, bone-white trees, bones and bone-ring totems), two bosses, six cards, blood gifts, a six-step event track, a BLOOD MOON Codex tab, the BLOOD MOON badge and the Mirewalker title.
- **Sanguine Stag** (wave 10): telegraphed antler lanes plus a runner pack call. **Mire Sovereign** (wave 20): a player-centred blood ring, a fan volley and stalker summons; below half health it speeds up and widens both.
- **Six Blood Moon cards:** Blood Tithe, Crimson Edge, Rot Bloom, Grave Tide, Night Hunt and Blood Moon Blessing, two stacks each, event-tagged so they only enter the draft in October.
- **Season records (local only).** The event hub shows your record for the featured season (track or badge + title, best wave, cards collected); the profile gains a SEASONS section with badge/title + track, best run and Codex completion per season. Old saves backfill the new season keys without touching Winterfest progress or old badges.
- **No Blood Moon rule.** After the content playtests there was no clear, readable twist that did not duplicate a mechanic or stack a hidden modifier with Contracts/Threat, so the rule was cut (roadmap revision 19). No generic run-modifier system was built.
- **Balance changes:** only new content was tuned; no existing card, boss or biome numbers changed. New numbers: Sanguine Stag 1950 HP / 60 speed / 24 contact, lanes 16 damage on a 6 s cooldown (1.1 s telegraph, 2.4 s duration, 100 width), 3 runners every 9 s; Mire Sovereign 2350 HP / 46 speed / 26 contact, ring 20 damage on a 6 s cooldown (1.2 s telegraph, 1.1 s expand, 230 radius, 40 band), 5-shot volley 12 damage every 4.8 s at 300 speed, 2 stalkers every 11 s, phase 2 at 50% HP (ring/volley cooldowns x0.78/x0.8, 7 shots, 3 stalkers); six cards at Rare (Blood Moon Blessing Epic), two stacks each.
- **Verification.** `--season` proves both windows on their boundaries, one season at a time, with no leak into normal runs or the other season; `--eventmoon` proves the Blood Moon content end to end; `--boss` covers both new bosses; `--migration` loads a v2.3.1-shaped save and asserts Winterfest progress, old badges and Souls survive while the new season keys backfill. Both new harnesses join the quick suite.

### v2.2.0 - Party Co-op

Two players share one run. The PLAY page gains a PARTY CO-OP card: the host creates a room and reads the 5-character code out, the guest joins with it, marks READY UP and the host starts. Both machines load the same arena (now 9200 x 9200, twice the old 4600 box, so the two survivors have room to spread out). The host simulates the world and streams snapshots at 12 Hz; the guest's movement input comes back at 20 Hz and the host runs the guest's gun, orbit blades and stats with the guest's own build. Kills, XP and levels are shared; each survivor drafts their own three cards from their own pool. A party wipe or the host leaving ends the run for both and each machine banks its own rewards. The skill tree screen also got the FPS pass: per-node geometry (hex bodies, outlines, shadows, icons) and text widths are built once and cached instead of allocated every frame, nodes and links outside the canvas are skipped, and rank/visibility caches stop per-frame recomputation.

### v2.1.0 - Deep Constellation

The tree milestone: permanent progression gains a second dimension, and buying
it stops being a click-fest. No seasonal event (that is v2.1.5), no new pacts or
evolutions (v2.2), no online anything.

- **Two new branches.** **Chaos** (34 nodes) makes randomness a weapon: rerolls,
  Luck, chest and Golden odds, and wagers that trade HP, armor, regen or
  i-frames for Souls and XP. **Descent** (34 nodes) master the run structure:
  every Act, Gate, Contract and Threat pays you back, Boons grow, and Gate
  routes can be rerolled. Neither branch grants a single raw combat stat.
- **140 nodes, 1,000+ ranks.** The new branches are deliberately rank-dense
  ladders (Chaos 355 ranks, Descent 357), which is why bulk buy ships in the
  same release. The v1.5.1 tree (72 nodes, 294 ranks, ~54,920 Souls to max) is
  frozen: `--tree` asserts those ranks and costs are untouched.
- **Bulk buy.** A 1x / 5x / Max selector spends exactly the sum of the
  individual rank costs and never overspends; if Souls run out mid-stack it buys
  what fits and says so. 1x is the default on a fresh save.
- **Four new keystones**, each with a real behaviour: **WILD CARD** (every
  fourth card offered rolls one rarity tier higher), **CROOKED CROWN** (chests
  pay +25 bonus Souls), **DEEP DELVER** (every Gate passed pays +100 Souls),
  **GATE MASTER** (Gate Boons roll one tier higher).
- **Quick navigation.** Five branch tabs (mouse, or keys `1`-`5`), per-branch
  rank bars, and `N` jumps to the next affordable node.
- **Additive save.** New node ids live in the existing `skill_ranks` dict and one
  settings key backfills; `SAVE_VERSION` stays 2 and old ranks survive. See
  [PLAN-v2.1.md](PLAN-v2.1.md).

### v2.0.0 - Living Game (offline)

The offline milestone: bookkeeping and local tooling over the v1.9 loop, so the
game feels alive between runs without an account.

- **Back up and move a save.** RECORDS > LIVING GAME > BACKUP exports the save as a
  checksummed JSON document (plain, or base64 for pasting into a chat) and imports
  one back. Import previews before it commits, keeps a `.bak` of the old save, and
  a corrupt, tampered or wrong-version file is a readable rejection that changes
  nothing. A v1.9 save imports and backfills the new fields.
- **Send a run as a code.** CHALLENGE CODES turns the current lobby settings into a
  `RZS2-...` code carrying the seed, Threat, pact and opening biome, or pastes one in
  and runs it. A tampered, mistyped or old code is rejected and starts nothing.
- **Play a Daily you missed.** DAILY ARCHIVE lists the past 90 UTC dates with your
  local best for each and replays one read-only. Archive runs never pay repeat
  Souls, and future dates are never listed.
- **Deferred by design.** Local Echo Ghosts and the optional offline run modifiers
  are the two features the roadmap marks cuttable; they move to v2.0.5 and v2.1.5
  rather than ship half-built. See [PLAN-v2.0.md](PLAN-v2.0.md).

### v1.9.2 - Last Stand & Lobby Fixes

A fix-only patch. No new content, no save changes: every fix makes something that
was already on screen do what it says.

- **A Last Stand could make a run unlosable.** Standing up cleared the *run's* downed
  state but not the *body's*, so the survivor stayed frozen where they fell: no
  movement, no firing, and - because the invincibility timer is only ticked while the
  body is upright - the two seconds of Last Stand invulnerability never ran out.
  Nothing could hit them again, so the run could never end and the results screen
  never came. Standing up now raises the same revive signal a teammate revive does.
  `--downed` covers it with three checks that were confirmed to fail without the fix.
- **The Threat card looked like a dead button.** It is the PREP difficulty picker, and
  its tiers unlock only by clearing Act IV at the previous tier. On a save with nothing
  unlocked, clicking it raised a toast that only the in-run HUD draws, so the lobby
  showed no response whatsoever. It now writes the unlock requirement onto the card
  itself, and the card carries a tooltip describing the ladder.
- **The lobby's middle dots were mojibake.** Every `·` in the lobby rendered as `Â·`
  because the character had been stored double-encoded in `main_menu.gd`. Fixed at the
  source; the whole project was then byte-scanned for the double-encoded prefixes and
  is clean.

### v1.9.1 - Descent Fixes

A fix-only patch for The Descent. No new content, no save changes: every fix makes something that was already on screen do what it says.

Shipped:

- **The HUD and the kill quota could describe different waves.** The wave number comes from the run, but the `kills / quota` tracker's quota was written by the wave setup while the wave itself was written by `GameState`, and the two disagreed whenever the party size scale applied: a run showed `WAVE 1` over a 15-kill tracker and then reported wave 3 on the results screen. Both numbers now come from one function (`GameState.wave_quota_for()`), so advancing a wave sets the quota and the wave number together.
- **A retry could inherit the last run's state.** `start_run()` now resets the run before building the new one: party tallies, pending damage and each survivor's run are cleared, so wave, kills, quota and level always start where the run says they do. Escaping to the menu mid-run and starting again uses the same path.
- **Time played counted twice.** A finished run added its length to `total_play_seconds`, and the run-history record added it again, so RECORDS' time tile grew at double speed. One writer remains (`record_run_history`), and a run now adds its length exactly once.
- **The clock agreed with nobody.** The Daily used UTC dates while the day streak, the attempts counter and the "past date" check used local dates. Crossing midnight could bank a Daily under yesterday's key, or turn an available Daily into practice. `DailyRun.today()` is UTC, and the streak, the Daily record and its attempts all read it from there.
- **The Daily's own record was not the Daily's.** `_daily_begin` and `_daily_finish` stamped attempts against the wall clock instead of the date the run started on, so a run that crossed midnight recorded into the wrong day. Both now key on the run's own date and refuse to finish against a different one.
- **A future date was a free run.** `?daily=29991212` was not "past", so it was played as today's Daily with its Souls. Dates after today are now ignored and fall back to today's Daily.
- **The streak survived a backwards clock.** A device clock set backwards no longer wiped the streak to zero; a day already played counts as a day played.
- **A Rare Boon was not Rare.** The tier-3 "Free Rare Card" Boon carried `value: 3`, which is Epic, so a Rare Boon paid an Epic card. It carries the Rare index, and `DescentDatabase.rarity_for_boon()` turns any card Boon into its rarity in one place.
- **Card Boons never showed a card.** A card Boon rolled its card silently inside `apply_boon` and dropped it into the build: no offer, no screen, nothing to pick. A card Boon now queues a real draft at its own rarity, titled with the Boon that paid for it (`FREE RARE CARD`), shown on the next quiet beat. `--boons` asserts the rarity, the one-off draft, the offer title and that no card is applied behind the player's back.
- **Famine's Rare card could vanish for the rest of the run.** The promise was spent the moment a Gate's three routes were built, but it is attached to the risky route, which the player is free to walk past. Taking the safe road spent the flag and paid nothing. It is now paid only when the Gate carrying it is actually taken, and `--gates` and `--boons` both cover the safe-road path.
- **Booned cards survive the wave transition.** The free-card draft is queued after the next wave is set up, because a wave banner focuses the HUD and can pull the offer queue forward, clearing it. The card is then shown on the 0.8 s draft delay instead of being lost.
- **The bot found it.** `--playtest` is new in `tests/`: an AI that plays whole runs through real input (walking, drafting, Gates, Last Stand, RETRY) and fails if the wave number and the kill tracker ever disagree, on the HUD or in the run state, including across deaths and retries. `tests/run_v19.ps1` runs it twice, once as a normal run and once in stress mode where each of three lives ends in a real death. See [The playtest bot](#the-playtest-bot).

### v1.9.0 - The Descent

Shipped:

- **Four Acts, one clear.** Act I is waves 1-10, II is 11-20, III is 21-30 and IV is 31-40. Bosses land at 10, 20, 30 and 40: Alpha Brute, Siege Warden, Bellkeeper and Hollow Sun. Clearing wave 40 opens the victory panel; Endless remains optional at 41+.
- **The Gate.** A paused, three-route choice follows the bosses at 10/20/30. One safe road always exists; two risk roads trade a Contract for Souls and a Boon. Escape does nothing, because the choice is the run.
- **Ten Contracts.** Bloodrush, Iron Horde, Open Season, Thin Rations, Emberfall, Boss's Due, Swarm, Famine, Golden Hunt and Blood Debt each change a visible rule and pay a Soul bonus. Every Contract is shown before it is taken.
- **Threat 0-10.** The PREP selector raises enemy HP, damage, speed, elites, hazards or boss pressure, and pays increasing Souls. T1 unlocks after reaching Act II; each later tier unlocks after clearing Act IV at the previous tier. T5 is Bell March, T10 is Nightfall.
- **Bone Orchard and The Hive.** Two Gate-only biomes with bone-ring and spore-pod hazards, plus a Censer, Stalker and the Bellkeeper/Hollow Sun bosses with their own procedural art.
- **A local Daily Descent.** The date is the seed. Today's route is fixed, plays at Threat 2, and the first completed attempt banks Souls; later attempts are practice. A past date via `?daily=YYYYMMDD` is read-only practice. There is no server, account or leaderboard.
- **Last Stand, solo.** A lethal hit puts you down for 8 seconds with a large `SPACE / TAP` prompt. Standing up costs the one charge, restores 30% HP and grants 2 seconds of invulnerability. A second down ends the run after a 2.5-second failure clock.
- **Deterministic runs.** Gameplay uses `sim_rng`, cards/Gates/Boons use `draft_rng`, and cosmetics use the global RNG. `--seed` is reproducible; ordinary runs roll a fresh seed; the Daily always uses its date.
- **Records and Codex.** The Profile shows Descent, Threat, Titles and Daily rows; RECORDS gains a Descent band and Act/Threat/Daily history markers; the Codex gains a sixth DESCENT tab for Contracts, the Threat ladder, titles and both new biomes.
- **Save schema 2.** Old v1 saves merge additively, gain the Descent defaults and are rewritten as version 2 without losing progress. `--migration` covers the round-trip.

### v1.8.0 - Winterfest Lobby

### v1.7.0 - Lobby & Access

Shipped:

- **A new front door.** The main menu is now the Survivor Lobby: a nav rail with four panes (PLAY, PREP, RECORDS, OPTIONS), a persistent NEXT RUN briefing panel, and a side panel that shows your closest achievement before you press Play.
- **Run history.** The last five runs are saved with wave, souls, time, level, biome and bosses, and listed newest-first on RECORDS.
- **Next-run forecast.** Biome, first boss, starting level, rerolls, banishes and the active pact are all on screen before the run starts.
- **Reduced motion.** One switch silences camera shake, snowfall and the lobby's drifting spores.
- **Signal mode.** Draft cards print their tier, damage numbers print `CRIT`, and toggles spell out their state, so nothing depends on colour alone.
- **Text scaling and audio mixes.** 100 / 115 / 130% text, and Loud / Standard / Quiet mixes that write real values.
- **Skippable flourishes.** Banners become toasts when disabled and can be dismissed early.
- **High contrast.** A single contrast multiplier runs through the shared draw helpers, so every panel, card, pill and bar in the lobby, HUD and overlays thickens at once instead of forty hand-picked colours drifting apart.
- **UI sounds switch.** Menu blips and page ticks can be silenced on their own, without touching the mixer or the soundtrack, and the gate sits in the mixer so every screen obeys it.
- **RECORDS grew up.** Five stat tiles now carry best wave, time played, day streak, total kills and global multiplier, and a per-biome chart shows where your best waves were set.
- **Time played and day streak.** Lifetime run time accumulates per finished run; the streak counts consecutive days with a run and is date-guarded, so ten runs in one evening still count as one day.
- **Comfort & Access.** The same switches, in the pause settings, changeable mid-run.
- **Layout fix.** Cards were sized before their minimum was set, so Godot clamped one card to its build-time 320px and it painted past the content column on OPTIONS. Minimums are now assigned first, and the lobby harness fails on any card that spills.
- **Every switch repaints from the live setting.** A setting flipped from the pause menu, a query string or a fresh save now redraws its OPTIONS subtitle and pill immediately instead of waiting for the screen to be rebuilt. `--lobby` asserts every switch twice: flipped from outside the screen, then flipped back.
- **Live theme refresh.** High contrast now rebuilds the shared theme in place, so a screen that is already open retints immediately instead of waiting for the next scene.
- **Keyboard paging keeps focus.** TAB and 1-4 move focus onto the pane they open, so Enter and the arrows keep working after a page switch.
- **Bug pass before release.** The records list no longer lags a page behind, the pause settings' text-size row actually cycles, a hand-edited save shows zeroes instead of erroring, and the options footer describes the switches instead of always claiming reduced motion.
- **Orbit blades can crit.** They were the only damage source excluded from crit, which is why blades vanished from maxed builds.

### v1.8.0 - Winterfest Lobby

The menu was rebuilt for the season, and the run gained a floor between standing and dying.

Shipped:

- **A Winterfest palette.** Spruce, holly red, ornament gold and ice replace the old dark-teal-and-lime scheme, held in one block of named constants at the top of `main_menu.gd` so the whole lobby can be re-dressed from eight lines.
- **A lit top bar.** A garland of red, gold, green and ice bulbs runs along the header, pulsing on a slow sine so it breathes rather than blinks. The brand mark is a gold ornament.
- **An evergreen night backdrop.** An icy wash at the top, hearth light at the bottom, and drifting flakes tinted gold, holly and spruce that brighten as they fall. Reduced motion still freezes every one of them.
- **Rebuilt chrome.** Cards are pine panels with a gold hairline on the right edge and a coloured spine on the left; the nav rail, side panel, page headers and footer all follow the season. The bottom-left hint turns into `HAPPY WINTERFEST` while the event window is open.
- **One accent family.** Twenty-odd ad-hoc menu colours were collapsed onto the Winterfest palette, so OPTIONS reads as a set of present-wrapped cards instead of a rainbow.
- **Downed, not dead.** When Second Wind runs out a survivor goes DOWN: on the floor at 0 hp on a 45 s bleed-out clock, still in the run. A survivor standing within 48 units for 2.5 s revives them at 40% hp. Only bleeding out ends the run, so a bad moment no longer wipes a good run instantly.
- **Co-op removed.** The online party layer (relay, room codes, party overlay, world stream) is gone from the game, the menu, the autoloads and the harnesses. It needed a WebSocket relay that managed networks commonly block, so it could not be relied on; the game, the lobby and every gate now run with no network code at all.

### v1.6.2 - Loop Guard

Shipped:

- The soundtrack loops on desktop and Web; a browser run was watched across the 32.8 second track end and playback kept advancing.
- A watchdog restarts the music if a stream ends without the normal `finished` signal, so the soundtrack cannot silently stop at the loop point.
- `?audiowatch=1` exposes the soundtrack position for browser loop verification.

### v1.6.1 - Audio Hotfix

Shipped:

- The Web soundtrack now starts from the first click, tap or key press instead of relying on a suspended browser audio device.
- Music and SFX buses are defined at startup, so the mixer has them before the browser opens audio.
- If the soundtrack is still stalled a moment after that first input, it retries for a few seconds until playback advances.

### v1.6 - Meta 2.0

Shipped:

- Branch identity lines in the skill tree: OFFENSE, DEFENSE and UTILITY each state what the branch is for before the first node is bought.
- Eight keystone behaviours: DYNASTY, TYCOON, MIDAS TOUCH, APEX PREDATOR, EXTINCTION, BASTION, BLOODBOUND and FORTRESS.
- Four rebirth pacts with a real bonus and a real cost: Armory, Nomad, Gambler and Hunter. One pact is active at a time and unlocks after the first rebirth.
- A rebirth preview that lists resets, keeps, current gain and the next-point threshold before the player confirms.
- Twenty achievements in Combat, Build, Survival and Discovery, with save backfill, one coalesced toast per frame and no power rewards.
- A local PROFILE screen with career, meta, discovery and a 20-badge grid. Locked badges show `???` and their criterion; the overlay scrolls on short screens.
- Three build presets storing purchase order, Auto-Pick priority and pact. Loading a preset sets a plan and never buys a node or spends Souls; corruption is isolated per slot.
- `--profile` and `--achievements` test gates, alongside the existing smoke, meta, date, weapons, simulation and benchmark gates.

### v1.5.2 - Performance

Shipped:

- Zombie bodies and bullets are painted by two single-canvas batch layers instead of one CanvasItem per entity, so the GPU sees a few draw calls where it used to see several hundred.
- A lean simulation path for batched zombies and bullets: cached callbacks, a bullet grid lookup for hits, squared-distance checks and no per-frame decoration work.
- Frame rate is never clamped; the low-end preset and the automatic quality ladder now step down effects, not the frame budget.
- The automatic ladder drops to a performance tier (batched drawing, 30 Hz simulation, trimmed horde) when a device cannot hold 50 FPS.
- Pickup caps on the performance tier keep XP gems and Souls bounded during long 200-zombie waves.
- Bosses and their telegraphs always keep their own full-detail nodes.

### v1.5.1 - Low-End and Deep Skills

Shipped:

- Low-end device mode that cuts visual load without changing wave pacing or balance.
- Arena expanded from 4000 x 4000 to 4600 x 4600.
- Skill tree expanded from 42 to 72 nodes (24 per branch), adding burn, cluster, lifesteal, shield, luck, movement, start-level and start-wave paths.
- Full visual rebuild of the tree: branch tabs with progress, a dark constellation canvas, hex nodes, animated links, rank badges, richer detail cards and a discovery counter.
- Fog-of-war: roots and children of owned nodes only, with NEW badges and reveal pulses.

### v1.5 - Winterfest

Shipped:

- Annual December 1 - January 6 event with a menu countdown and in-run day counter.
- Frostfall Village snow biome with pines, gifts, lanterns, snowfall and Santa hats.
- Krampus and Frost Monarch event bosses with unique attacks.
- Six event cards, Winter gift chests, +120 Souls for collecting three unique event cards and +80 Souls for each event boss's first defeat.
- Winterfest Codex tab, event hub, credits/links screen, and an original in-engine seasonal music loop.
- Old saves receive the new event fields without losing progress.

### v1.4 - Frame Perfect

Shipped:

- Adaptive quality ladder: effects step down before frame rate does.
- Batched entity rendering and a HUD that stops laying out text every frame.
- Speed handled as a delta multiplier, so high speeds do not multiply simulation cost.
- Audio pooling, a Web/video settings tab (render scale, particle density, shake, damage numbers, live FPS), and a `--weapons` balance audit.
- Burn decay fix, visible burn, reworked shockwave, chain jumps, blade feedback and a bladed evolution.
- Damage breakdown on the pause and death screens.

### v1.3 - Bestiary

Shipped:

- Three archetypes: Bulwark, Burrower, Shrieker.
- Three elite modifiers: Volatile, Hive, Plated; one modifier per elite, capped per wave.
- Siege Warden as the wave 20/40 boss alongside the Alpha Brute.
- Ash Yard biome with timed ember vents.
- Bestiary tab, first-sight callouts, boss banners and counter tips.
- Sunder Rounds card.

### v1.2 - Build Craft

Shipped:

- Four weapon evolutions: Inferno Engine, Sawblade, Railgun and Storm Engine.
- Behavior upgrades including Cluster Payload and Cryo Nova, plus pierce, ricochet, orbit, burn, chain, shockwave, slow, lifesteal and Second Wind.
- Build Codex with 8 synergies and evolutions, showing missing prerequisites when locked.
- Post-run damage breakdown by source.
- Draft agency: 2 starting rerolls, 1 banish, +1 reroll at wave 5, +1 banish at wave 10.

### v1.1 - First Steps

Shipped:

- Four-page illustrated Survival Briefing.
- HOW TO PLAY entry next to Play, plus an automatic briefing on a fresh player's first run.
- `tutorial_seen` save flag so returning players are not nagged.
- Correct control hints and menu/UI polish.

### v1.0 - Launch

The original loop: endless waves, XP drafts, Souls, rebirth and the permanent skill tree. Everything since has been layered on top of that core rather than replacing it.

### Planned

These are the roadmap targets, not shipped features:

- **v2.6 - Mastery & Polish:** input remapping, layered audio and zero-power badges.

v2.5 - The Arsenal shipped as 2.5.0 (see the release notes above).

The roadmap also sets design rules for every update: no AFK builds, protect wave-20+ performance, readability first, procedural by default, respect old saves, and ship small testable slices.

---

## Credits

- **Game and design:** RNG Zombie Survivors project.
- **Engine:** [Godot Engine](https://godotengine.org/) 4.7.
- **Soundtrack:** *Dark Ice Interstellar* and *Dead Weight*, bundled with the game as `audio/conner_game.mp3` and `audio/test.mp3` and credited in `data/credits.gd` and the in-game Music & Credits screen.
- **Public builds:** [rng-zombie-survivors.surge.sh](https://rng-zombie-survivors.surge.sh/) and [littleguy22.surge.sh](https://littleguy22.surge.sh/). Republish both after an export with `npx surge build/web <domain>`; surge also keeps a pinned copy of every deploy at `<timestamp>--<domain>`.

For the short version: move, draft, evolve, die, spend Souls, rebirth, repeat.
