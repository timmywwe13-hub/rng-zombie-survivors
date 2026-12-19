# v1.4 - Frame Perfect: build plan

Status: shipped as 1.4, with three items deferred to 1.4.1 (listed at the end).
This replaced the old v1.4 (Meta 2.0), which moved to v1.5.

## Why this release comes first

The v1.3 roadmap promised "protect wave-20+ performance" as a rule for every update.
The Web build broke that rule: at wave 30 on 2x speed it dropped to a handful of
frames per second, and the game is unplayable exactly where it should be the most fun.

Two things were measured on the real Web export (813x927 canvas, 200 zombies, 228
bullets, ~4,300 hits/s):

| Cost | Before | Now |
| --- | --- | --- |
| Frame rate, saturated wave 30 @ 2x | 42 fps | 50 fps |
| HUD text alone (`draw_string` in `_draw`) | ~7 ms/frame | ~2 ms/frame |
| Draw calls in the same frame | 616 | ~590 |
| With effects hidden | 72 fps | 99-106 fps |
| With the world hidden (pure game logic) | 137 fps | 137-141 fps |

Native, same scenario: 55 fps -> 100 fps. The remaining Web cost is **draw calls and
text**, not simulation, so v1.4 finishes the job there.

## The 12 ideas

| # | Idea | Player-facing | Verifies as |
| --- | --- | --- | --- |
| 1 | **Batched entity rendering** | Full waves stop crawling; 200 zombies cost a handful of draw calls. | Saturated frame under 300 draw calls. |
| 2 | **HUD without live text layout** | The HUD stops costing more than the horde. | HUD under 1.5 ms/frame in the Web build. |
| 3 | **Adaptive quality ladder** | The game quietly lowers effects instead of dropping to 1 fps. | Fps stays above 45 on the test machine at wave 30. |
| 4 | **Speed without extra ticks** | 2x and 5x cost the same CPU as 1x, so fast-forward stays playable. | 5x frame time within 20% of 1x. |
| 5 | **Faster load** | The browser build loads in seconds, not a coffee break. | Shipped package under 12 MB compressed. |
| 6 | **Audio pooling** | Sounds stop being the third-biggest frame cost. | `sounds/s` stays under the frame budget at full load. |
| 7 | **Web/Video settings tab** | Players pick render scale, particle density, shake and damage numbers, with a live fps readout. | Settings persist in the save. |
| 8 | **Burn is a real build** (shipped in this hotfix) | Fire visibly chunks, stacks, and stops being invisible damage. | Fire build reaches ~70% of damage; a normal build ~45%. |
| 9 | **Shockwave rework** | The pulse does something you can see and feel. | Pulse build reaches 10%+ of damage. |
| 10 | **Chain lightning scaling** | Every rank adds a jump, not just a number. | Chain reaches 15-20% of a storm build. |
| 11 | **Blade feedback + Sawblade evolution** | Blades read as weapons: sparks, arcs, a reason to max them. | Blade build keeps 50%+ of its own damage. |
| 12 | **In-game damage breakdown** | The post-run screen and the pause menu tell you what your build actually does. | Same numbers as the `--weapons` audit. |

## Weapon audit (measured, this build)

`godot --path . -- --weapons` runs four builds against 200 zombies at wave 30 and
reports damage by source. Shares are of total damage dealt.

| Build | Burn | Bullet | Explosive | Chain | Blades | Total dps |
| --- | --- | --- | --- | --- | --- | --- |
| Everything maxed | 35% | 21% | 25% | 18% | - | 56,895 |
| Typical mid-run | 48% | 25% | 19% | 8% | 1% | 9,923 |
| Fire build (3x Incendiary + Inferno Engine) | 73% | 10% | 16% | - | - | 29,631 |
| Blade build (8 blades, no fire) | 4% | 43% | 1% | - | 51% | 11,432 |

What this told us:

- **Burn was not weak, it was leaking.** A hot stack refreshed its own duration from
  any weak hit, so one good crit burned a whole wave forever and every other weapon
  looked weak next to it. Now only a hit within 40% of the current burn strength
  holds the fire, so it decays like a fire should.
- **Burn was invisible.** Ticks were silent with no numbers, so it "did nothing".
  Igniting now lands as a hit and burn reports one lump of damage per second on the
  bodies near the player.
- **Blades are healthy** (51% of a dedicated build) but silent; they need sparks.
- **Shockwave is the weak one** at a 4 s interval and a single pulse.

## Not in v1.4

- New enemies, bosses, or biomes (that is v1.5+ content, after this frame budget holds).
- Leaderboards or any backend.
- Cosmetics.

## Verification checklist

Every item ships only when all of these pass in one sitting:

1. `--smoke`, `--sim`, `--simlong` (wave 40), `--combat`, `--stress` (201 zombies) run clean.
2. `--weapons` shows no source above 45% in the typical build and none below 5% in a
   build dedicated to it.
3. `--bench30` on native: baseline at or above 100 fps.
4. Web export: `?bench30=1` baseline at or above 55 fps, HUD stage within 3 fps of no-HUD.
5. Draw calls under 300 in the saturated frame.
6. Old saves load, and the new settings default to whatever the quality ladder picked.

## What shipped in 1.4

| # | Item | Result |
| --- | --- | --- |
| 2 | HUD redraw only when a displayed value changes | HUD costs 2-3 fps again instead of 22 |
| 3 | Adaptive quality ladder | Auto steps effects down at <45 fps and back up at >57 |
| 4 | Speed no longer multiplies AI cost (partial) | 3x and 5x put the crowd on a 3-tick stride |
| 6 | Audio voice pool | Already pooled; verified against the frame budget |
| 7 | Performance settings | Auto performance + effects density (25-100%) |
| 8 | Burn is a real build | 43% of a normal build, 73% of a fire build |
| 9 | Shockwave rework | 2.4 s pulse, +28% damage, faster per rank |
| 10 | Chain jumps | Each chain rank adds a target |
| 11 | Blade sparks + **Sawblade** evolution | 8 blades hold 65% of their build; Sawblade adds +70% damage, wider orbit, +1 blade |
| 12 | Damage breakdown in the pause menu | Same source numbers as the death screen |

## Deferred to 1.4.1

- **Batched entity rendering.** Collapsing ~600 canvas items into a handful of draw
  calls is a rewrite of how every entity draws, and it has to keep hit flashes,
  shields, telegraphs and priority layering intact. Too much risk to land with the
  rest in one pass; it is the biggest single win left in the browser.
- **Faster load.** The 39 MB wasm needs compression at the host. Surge serves files
  as-is, so this needs either a different host or a pre-compressed variant.
- **Full speed-as-delta scaling.** The stride change removed the per-body cost of
  fast-forward, but the physics tick count still scales with speed. Removing that
  means moving every timer in the game onto a speed-adjusted delta.
