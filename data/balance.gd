extends Node
## BALANCE.GD - the single source of truth for every gameplay tuning number.
## Change values here and the whole game follows (upgrade cards and skill nodes
## live in their own data files but reference the stat keys defined in this file).
##
## STAT KEYS (used by cards, skill nodes and rebirth upgrades):
##  damage_add, damage_pct, fire_rate_pct, range_pct, bullet_speed_pct,
##  projectile_add, pierce_add, crit_chance_add, crit_mult_add,
##  max_hp_add, max_hp_pct, regen_add, move_speed_pct, pickup_radius_add,
##  xp_gain_pct, luck_add, armor_add, invincibility_add, lifesteal_add,
##  explosive_add, ricochet_add, slow_add, burn_add, chain_add,
##  second_wind_add, orbit_add, shockwave_add, shield_add,
##  damage_reduction_add, rerolls_add, banishes_add, start_level_add,
##  free_card_add, auto_collect_add, soul_gain_pct, skill_cost_pct,
##  start_wave_add.

# ---------------------------------------------------------------------------
# ARENA / CAMERA
# ---------------------------------------------------------------------------
## v2.1 co-op map: 2x bigger than the original 4600 map (4x the floor area),
## so two survivors have room to split up without running out of room.
const ARENA_SIZE := Vector2(9200.0, 9200.0)
const ARENA_WALL_MARGIN := 46.0          # How far from the arena edge the player may walk.
const CAMERA_SMOOTHING := 7.5            # Higher = snappier camera follow.
const CAMERA_SHAKE_MAX_OFFSET := 18.0    # Pixels of shake at full trauma.
const CAMERA_SHAKE_DECAY := 2.4          # Trauma lost per second.

# ---------------------------------------------------------------------------
# PLAYER BASE STATS (before upgrades / tree / rebirth)
# ---------------------------------------------------------------------------
const BASE_STATS := {
	"max_hp": 100.0,
	"hp_regen": 0.0,
	"move_speed": 220.0,
	"damage": 10.0,
	"fire_rate": 2.0,              # shots per second
	"range": 450.0,
	"bullet_speed": 700.0,
	"projectiles": 1,
	"pierce": 0,
	"crit_chance": 0.05,
	"crit_mult": 2.0,
	"pickup_radius": 70.0,
	"xp_gain": 1.0,
	"luck": 0.0,
	"armor": 0.0,                   # flat reduction per hit
	"invincibility": 0.42,          # seconds of i-frames after a hit
	"lifesteal": 0.0,
	"sunder": 0.0,               # Shield-piercing power from Sunder Rounds.
	"explosive": 0.0,
	"ricochet": 0,
	"slow": 0.0,
	"burn": 0.0,
	"chain": 0.0,
	"second_wind": 0,
	"orbit": 0,
	"shockwave": 0.0,
	"shield": 0.0,
	"damage_reduction": 0.0,
	"soul_gain": 1.0,
	"rerolls": 2,
	"banishes": 1,
	"start_level": 1,
	"free_card": 0,
	"auto_collect": 0,
	"skill_cost_mult": 1.0,
	"start_wave_add": 0,
}

const PLAYER_RADIUS := 17.0
const PLAYER_ACCELERATION := 2200.0     # px/s^2
const PLAYER_FRICTION := 1800.0
const PLAYER_MIN_DAMAGE := 1.0          # Armor can never make incoming hits free.
const FIRE_RATE_CAP := 20.0             # Hard cap on shots per second.
const PROJECTILE_CAP := 12
const PIERCE_CAP := 10
const SPREAD_DEGREES := 9.0             # Angle between projectiles in the fan.
const BULLET_LIFETIME := 2.6
const BULLET_HIT_RADIUS := 7.0

# --- weapon-feel extras ---
const EXPLOSION_BASE_RADIUS := 54.0
const EXPLOSION_RADIUS_PER_POWER := 22.0
const EXPLOSION_DAMAGE_FRACTION := 0.55
const EXPLOSION_MAX_TARGETS := 10       # One blast can only tag this many bodies; keeps late-wave explosions linear.
const CLUSTER_MAX_BOMBLETS := 3
const RICOCHET_RANGE := 420.0
const CHAIN_RANGE := 260.0
const CHAIN_MAX_TARGETS := 3
const CHAIN_DAMAGE_FRACTION := 0.55
const CHAIN_RATE_CAP := 0.90            # Chain cadence floors at one proc every 2 hits.
const SLOW_DURATION := 1.6
const SLOW_MULT := 0.92               # Speed multiplier reduction per slow point (clamped).
const ORBIT_RADIUS := 86.0
const ORBIT_DPS_FRACTION := 0.45
const ORBIT_TICK := 0.35
const SHOCKWAVE_INTERVAL := 2.4
const SHOCKWAVE_BASE_RADIUS := 118.0
const SHOCKWAVE_DAMAGE_FRACTION := 1.15
const SHOCKWAVE_RANK_INTERVAL_CUT := 0.18   # Each rank pulses this much faster.
const SAWBLADE_DAMAGE_MULT := 1.7
const SAWBLADE_RADIUS_BONUS := 28.0

# --- v2.5 The Arsenal: evolution tuning --------------------------------
# Absolute Zero: cold hits build chill; at the threshold a normal zombie
# freezes solid (no movement, no attacks), takes bonus damage and shatters on
# death. Bosses cannot be frozen; they only take a short deep chill.
const ABSOLUTE_ZERO_CHILL_STACKS := 4
const ABSOLUTE_ZERO_CHILL_WINDOW := 3.0
const ABSOLUTE_ZERO_FREEZE_TIME := 1.4
const ABSOLUTE_ZERO_FROZEN_VULN := 1.25
const ABSOLUTE_ZERO_BOSS_SLOW := 0.35
const ABSOLUTE_ZERO_BOSS_SLOW_TIME := 1.5
const ABSOLUTE_ZERO_SHATTER_RADIUS := 120.0
const ABSOLUTE_ZERO_SHATTER_FRACTION := 0.75
const ABSOLUTE_ZERO_SHATTER_MAX_TARGETS := 6
const ABSOLUTE_ZERO_SHATTER_FRAME_CAP := 8
# Carpet Bomb: each explosion scatters delayed bomblets across the blast area.
# Every bomblet is its own blast and still respects EXPLOSION_MAX_TARGETS.
const CARPET_BOMBLETS := 4
const CARPET_DELAY_STEP := 0.12
const CARPET_RADIUS_FRACTION := 0.45
const CARPET_DAMAGE_FRACTION := 0.28
const CARPET_OFFSET_FRACTION := 0.85
const CARPET_MAX_ACTIVE := 10
# Breach Volley: each shot becomes a tight three-bolt volley. Bolts break
# shields and mark targets for bonus damage; Railgun keeps the long line.
const BREACH_VOLLEY_BOLTS := 3
const BREACH_DAMAGE_MULT := 0.38
const BREACH_SPREAD_DEGREES := 5.0
const BREACH_RANGE_MULT := 0.85
const BREACH_SPEED_MULT := 0.95
const BREACH_PIERCE_BONUS := 1
const BREACH_VULN := 1.15
const BREACH_VULN_TIME := 2.0
const BREACH_SHIELD_BREAK_TIME := 2.5

# --- aim assist ---
const AIM_MIN_TARGET_DISTANCE := 26.0   # Closer than this, keep the current aim instead of spinning.
const TARGET_SWITCH_RATIO := 0.70       # Only switch auto-aim targets when another zombie is this much closer.

# --- burn (damage over time) ---
const BURN_DURATION := 5.0
const BURN_TICK_INTERVAL := 0.25
const BURN_HIT_DAMAGE_FRACTION := 0.30  # Burn dps also scales with the damage of the hit.
const BURN_STACK_FRACTION := 0.30       # Every hit stokes the fire a little higher.
const BURN_MAX_STACK_MULT := 3.0        # Burn dps can reach 3x a single hit's ignition value.
const BURN_IGNITE_BURST := 0.6          # A freshly lit zombie takes this much of a second's burn at once.
const BURN_REFRESH_RATIO := 0.4         # A hit weaker than this share of the current burn can't hold the fire.
const BURN_NUMBER_INTERVAL := 1.0       # Burn shows its damage in one lump per second, near the player.

# ---------------------------------------------------------------------------
# ZOMBIES - fully data driven. Add a dictionary entry to add a new type.
# hp / speed / damage / xp are BASE values; wave scaling is applied on top.
# ---------------------------------------------------------------------------
const ZOMBIE_TYPES := {
	"walker": {
		"name": "Walker", "hp": 20.0, "speed": 60.0, "damage": 8.0, "xp": 1.0,
		"radius": 16.0, "color": "#7d935f", "from_wave": 1, "weight": 100.0,
		"soul_chance": 0.05, "shape": "walker", "behavior": "chase",
		"counter": "Baseline. Keep moving.",
	},
	"runner": {
		"name": "Runner", "hp": 12.0, "speed": 140.0, "damage": 5.0, "xp": 1.0,
		"radius": 13.0, "color": "#c76a53", "from_wave": 3, "weight": 48.0,
		"soul_chance": 0.05, "shape": "runner", "behavior": "chase",
		"pack_min": 3, "pack_max": 5, "weight_growth": 0.60,
		"counter": "Fragile and fast. Sidestep the pack.",
	},
	"tank": {
		"name": "Tank", "hp": 120.0, "speed": 40.0, "damage": 15.0, "xp": 6.0,
		"radius": 27.0, "color": "#66789c", "from_wave": 6, "weight": 26.0,
		"soul_chance": 0.09, "shape": "tank", "behavior": "chase",
		"weight_growth": 0.90, "counter": "Slow. Walk around it or burn it down.",
	},
	"bulwark": {
		"name": "Bulwark", "hp": 95.0, "speed": 44.0, "damage": 14.0, "xp": 8.0,
		"radius": 26.0, "color": "#7f97ad", "from_wave": 6, "weight": 22.0,
		"soul_chance": 0.10, "shape": "bulwark", "behavior": "chase",
		"shield_arc": 2.0, "shield_turn": 1.7, "weight_growth": 0.55,
		"counter": "Flank it - the front plate eats bullets.",
	},
	"spitter": {
		"name": "Spitter", "hp": 25.0, "speed": 50.0, "damage": 6.0, "xp": 4.0,
		"radius": 17.0, "color": "#9c62b8", "from_wave": 8, "weight": 30.0,
		"soul_chance": 0.08, "shape": "spitter", "behavior": "ranged",
		"preferred_range": 310.0, "weight_growth": 0.90,
		"ranged_damage": 10.0, "ranged_speed": 330.0, "ranged_cooldown": 2.1,
		"ranged_range": 600.0, "counter": "Close the gap or strafe the spit.",
	},
	"burrower": {
		"name": "Burrower", "hp": 38.0, "speed": 118.0, "damage": 10.0, "xp": 6.0,
		"radius": 18.0, "color": "#a9825f", "from_wave": 9, "weight": 24.0,
		"soul_chance": 0.09, "shape": "burrower", "behavior": "burrow",
		"burrow_time": 1.15, "burrow_telegraph": 0.35, "burrow_trigger": 280.0,
		"burrow_cooldown": 4.5, "erupt_radius": 72.0, "erupt_damage": 16.0,
		"weight_growth": 0.55,
		"counter": "Keep moving - the dust ring marks the eruption.",
	},
	"exploder": {
		"name": "Exploder", "hp": 30.0, "speed": 90.0, "damage": 6.0, "xp": 5.0,
		"radius": 19.0, "color": "#d0a52c", "from_wave": 12, "weight": 20.0,
		"soul_chance": 0.08, "shape": "exploder", "behavior": "exploder",
		"explode_damage": 30.0, "explode_radius": 115.0, "weight_growth": 1.0,
		"counter": "Kill it at range; it detonates on contact.",
	},
	"shrieker": {
		"name": "Shrieker", "hp": 34.0, "speed": 72.0, "damage": 0.0, "xp": 8.0,
		"radius": 16.0, "color": "#b197fc", "from_wave": 13, "weight": 16.0,
		"soul_chance": 0.14, "shape": "shrieker", "behavior": "support",
		"preferred_range": 300.0, "aura_radius": 280.0, "aura_haste": 0.35,
		"aura_tick": 0.5, "scream_cooldown": 6.0, "pack_call": 3,
		"counter": "Kill it first - its scream hastes the horde.",
	},
	"censer": {
		"name": "Censer", "hp": 85.0, "speed": 52.0, "damage": 8.0, "xp": 10.0,
		"radius": 20.0, "color": "#8ce99a", "from_wave": 11, "weight": 18.0,
		"soul_chance": 0.12, "shape": "censer", "behavior": "ward",
		"aura_radius": 240.0, "aura_tick": 0.5, "aura_reduction": 0.25,
		"weight_growth": 0.55,
		"counter": "Break it at range; its smoke pulses 7 damage in a 240 ring and bursts for 20 on death.",
	},
	"stalker": {
		"name": "Stalker", "hp": 60.0, "speed": 115.0, "damage": 11.0, "xp": 8.0,
		"radius": 17.0, "color": "#e599f7", "from_wave": 11, "weight": 20.0,
		"soul_chance": 0.10, "shape": "stalker", "behavior": "stalker",
		"preferred_range": 380.0, "dash_speed": 340.0, "dash_telegraph": 0.55,
		"dash_range": 340.0, "dash_cooldown": 3.2, "weight_growth": 0.65,
		"counter": "Watch the dashed line; sidestep when it locks.",
	},
	"boss": {
		"name": "Alpha Brute", "hp": 1500.0, "speed": 55.0, "damage": 20.0, "xp": 150.0,
		"radius": 52.0, "color": "#c0392b", "from_wave": 10, "weight": 0.0,
		"soul_chance": 0.0, "shape": "boss", "behavior": "boss_slam", "is_boss": true,
		"counter": "Step out of the red ring.",
	},
	"warden": {
		"name": "Siege Warden", "hp": 1800.0, "speed": 45.0, "damage": 22.0, "xp": 220.0,
		"radius": 58.0, "color": "#e8590c", "from_wave": 20, "weight": 0.0,
		"soul_chance": 0.0, "shape": "warden", "behavior": "boss_warden", "is_boss": true,
		"lane_cooldown": 7.0, "lane_telegraph": 1.5, "lane_duration": 3.0,
		"lane_damage": 16.0, "lane_width": 120.0, "lane_cap": 2,
		"counter": "Ember lanes: step out of the glow.",
	},
	"krampus": {
		"name": "Krampus", "hp": 1900.0, "speed": 58.0, "damage": 24.0, "xp": 260.0,
		"radius": 56.0, "color": "#c0392b", "from_wave": 10, "weight": 0.0,
		"soul_chance": 0.0, "shape": "krampus", "behavior": "boss_krampus", "is_boss": true,
		"event": "winterfest", "summon_type": "runner", "summon_count": 4,
		"summon_cooldown": 8.0, "summon_radius": 110.0,
		"counter": "Dodge the red slam, then clear his gremlins before they pile up.",
	},
	"frost_king": {
		"name": "Frost Monarch", "hp": 2300.0, "speed": 44.0, "damage": 26.0, "xp": 300.0,
		"radius": 60.0, "color": "#74c0fc", "from_wave": 20, "weight": 0.0,
		"soul_chance": 0.0, "shape": "frost_king", "behavior": "boss_frost", "is_boss": true,
		"event": "winterfest", "lane_cooldown": 6.5, "lane_telegraph": 1.4,
		"lane_duration": 2.6, "lane_damage": 18.0, "lane_width": 110.0, "lane_cap": 2,
		"frost_volley": 3, "frost_volley_cooldown": 5.2, "frost_volley_speed": 280.0,
		"counter": "Ice lanes telegraph; strafe through the volley and close the gap.",
	},
	"sanguine_stag": {
		"name": "Sanguine Stag", "hp": 1950.0, "speed": 60.0, "damage": 24.0, "xp": 260.0,
		"radius": 56.0, "color": "#c92a2a", "from_wave": 10, "weight": 0.0,
		"soul_chance": 0.0, "shape": "stag", "behavior": "boss_stag", "is_boss": true,
		"event": "blood_moon", "summon_type": "runner", "summon_count": 3,
		"summon_cooldown": 9.0,
		"lane_cooldown": 6.0, "lane_telegraph": 1.1, "lane_duration": 2.4,
		"lane_damage": 16.0, "lane_width": 100.0,
		"counter": "Antler lanes telegraph; sidestep the charge and thin the runners it calls.",
	},
	"mire_sovereign": {
		"name": "Mire Sovereign", "hp": 2350.0, "speed": 46.0, "damage": 26.0, "xp": 300.0,
		"radius": 60.0, "color": "#9c1f4a", "from_wave": 20, "weight": 0.0,
		"soul_chance": 0.0, "shape": "sovereign", "behavior": "boss_sovereign", "is_boss": true,
		"event": "blood_moon", "summon_type": "stalker", "summon_count": 2,
		"summon_cooldown": 11.0,
		"ring_cooldown": 6.0, "ring_telegraph": 1.2, "ring_expand": 1.1,
		"ring_inner": 0.0, "ring_outer": 230.0, "ring_band": 40.0, "ring_damage": 20.0,
		"volley_cooldown": 4.8, "volley_count": 5, "volley_damage": 12.0,
		"volley_speed": 300.0, "volley_spread": 0.17,
		"counter": "Leave the red ring, weave through the blood volley, and break the stalkers it calls.",
	},
	"golden": {
		"name": "Golden Zombie", "hp": 220.0, "speed": 155.0, "damage": 0.0, "xp": 45.0,
		"radius": 19.0, "color": "#ffd24a", "from_wave": 1, "weight": 0.0,
		"soul_chance": 1.0, "shape": "golden", "behavior": "golden", "escape_distance": 850.0,
		"escape_time": 7.0, "counter": "Chase it down before it escapes.",
	},
	"bellkeeper": {
		"name": "The Bellkeeper", "hp": 2600.0, "speed": 42.0, "damage": 22.0, "xp": 320.0,
		"radius": 62.0, "color": "#d4a373", "from_wave": 30, "weight": 0.0,
		"soul_chance": 0.0, "shape": "bellkeeper", "behavior": "boss_bellkeeper", "is_boss": true,
		"toll_cooldown": 6.5, "toll_telegraph": 1.15, "toll_inner": 60.0,
		"toll_outer": 540.0, "toll_band": 42.0, "toll_damage": 22.0,
		"summon_cooldown": 12.0, "summon_type": "censer", "summon_count": 3,
		"counter": "Stand in the bell's quiet center, then break the censers.",
	},
	"hollow_sun": {
		"name": "The Hollow Sun", "hp": 4200.0, "speed": 38.0, "damage": 28.0, "xp": 500.0,
		"radius": 68.0, "color": "#ffd166", "from_wave": 40, "weight": 0.0,
		"soul_chance": 0.0, "shape": "hollow_sun", "behavior": "boss_hollow_sun", "is_boss": true,
		"lane_cooldown": 7.0, "lane_telegraph": 1.2, "lane_duration": 3.0,
		"lane_damage": 18.0, "lane_width": 60.0,
		"sun_ring_damage": 18.0, "sun_shot_damage": 12.0,
		"volley_cooldown": 4.5, "volley_count": 5, "volley_damage": 12.0,
		"summon_cooldown": 10.0,
		"counter": "Read the pinwheel, then step between the solar volley.",
	},
}

const ELITE_START_WAVE := 5
const ELITE_BASE_CHANCE := 0.025
const ELITE_PER_WAVE := 0.004
const ELITE_MAX_CHANCE := 0.25
const ELITE_HP_MULT := 3.0
const ELITE_XP_MULT := 2.0
const ELITE_SOUL_MULT := 3.0
const ELITE_RADIUS_MULT := 1.18
const GOLDEN_CHANCE := 0.005            # Per normal spawn roll; one golden may be alive at a time.
const BOSS_EVERY_WAVES := 10
const BOSS_SLAM_COOLDOWN := 4.2
const BOSS_SLAM_TELEGRAPH := 1.0
const BOSS_SLAM_DAMAGE := 35.0
const BOSS_SLAM_RADIUS := 155.0
const BOSS_SLAM_MIN_RANGE := 70.0

# Boss order by Act. Act V+ is Endless and never repeats the Hollow Sun.
const BOSS_ACTS := ["boss", "warden", "bellkeeper", "hollow_sun"]
const BOSS_ACTS_EVENT := ["krampus", "frost_king", "bellkeeper", "hollow_sun"]
const BOSS_ENDLESS := ["boss", "warden", "bellkeeper"]
# Kept for older tools that read the rotation directly.
const BOSS_ROTATION := BOSS_ACTS
const BOSS_ROTATION_EVENT := BOSS_ACTS_EVENT

# ---------------------------------------------------------------------------
# ELITE MODIFIERS - one extra rule layered on an elite spawn.
# ---------------------------------------------------------------------------
const ELITE_MODIFIERS := {
	"volatile": {
		"name": "Volatile", "tag": "VOLATILE", "from_wave": 11,
		"color": "#ff922b", "ring": "spikes",
		"explode_radius": 105.0, "explode_damage": 26.0,
		"counter": "Do not kill it in your face.",
	},
	"hive": {
		"name": "Hive", "tag": "HIVE", "from_wave": 14,
		"color": "#8ce99a", "ring": "hex",
		"spawn_type": "runner", "spawn_count": 2,
		"counter": "Make room - it splits into runners.",
	},
	"plated": {
		"name": "Plated", "tag": "PLATED", "from_wave": 16,
		"color": "#74c0fc", "ring": "plate", "shield_arc": 2.4,
		"counter": "Flank it - the plate blocks the front.",
	},
	"frenzied": {
		"name": "Frenzied", "tag": "FRENZIED", "from_wave": 21,
		"color": "#ff4d4d", "ring": "frenzy",
		"frenzy_speed": 0.45, "frenzy_damage": 0.30,
		"counter": "Below half health it speeds up. Finish it or get clear.",
	},
}
const ELITE_MODIFIER_CHANCE := 0.42    # Chance an eligible elite rolls a modifier.
const ELITE_MODIFIER_CAP := 6          # Modified spawns per wave.
const ELITE_MODIFIER_MIN_WAVE := 11

# ---------------------------------------------------------------------------
# BIOMES - chosen once per run; hazards are data, not scene nodes.
# ---------------------------------------------------------------------------
const BIOMES := {
	"frostline": {
		"name": "Frostline", "weight": 70.0,
		"floor": "#0d1118", "border": "#61b8ff", "accent": "#89c2ff",
		"hazard": "",
	},
	"ash_yard": {
		"name": "Ash Yard", "weight": 30.0,
		"floor": "#191008", "border": "#ff922b", "accent": "#ffb066",
		"hazard": "vents",
		"vent_count": 6, "vent_radius": 62.0, "vent_interval": 6.0,
		"vent_telegraph": 1.0, "vent_active": 0.6, "vent_damage": 14.0,
	},
	"frostfall": {
		"name": "Frostfall Village", "weight": 60.0, "event": "winterfest",
		"floor": "#0a1722", "border": "#9be7ff", "accent": "#ffd1dc",
		"hazard": "icefall",
		"vent_count": 6, "vent_radius": 66.0, "vent_interval": 5.8,
		"vent_telegraph": 1.05, "vent_active": 0.55, "vent_damage": 16.0,
	},
	"crimson_mire": {
		"name": "Crimson Mire", "weight": 60.0, "event": "blood_moon",
		"floor": "#140b0d", "border": "#e03131", "accent": "#ff8787",
		"hazard": "bone_ring", "hazard_count": 4,
		"ring_interval": 7.0, "ring_telegraph": 1.25, "ring_expand": 0.8,
		"ring_inner": 70.0, "ring_outer": 320.0, "ring_damage": 16.0,
		"decor": "bones",
	},
	"bone_orchard": {
		"name": "Bone Orchard", "weight": 40.0, "gate_only": true,
		"floor": "#14120e", "border": "#e9d8a6", "accent": "#ffd8a8",
		"hazard": "bone_ring", "hazard_count": 4,
		"ring_interval": 7.0, "ring_telegraph": 1.25, "ring_expand": 0.8,
		"ring_inner": 70.0, "ring_outer": 320.0, "ring_damage": 16.0,
		"decor": "bones",
	},
	"the_hive": {
		"name": "The Hive", "weight": 40.0, "gate_only": true,
		"floor": "#100d16", "border": "#b197fc", "accent": "#8ce99a",
		"hazard": "spore_pod", "hazard_count": 5,
		"vent_count": 5, "vent_radius": 90.0, "vent_interval": 5.5,
		"vent_telegraph": 0.9, "vent_active": 0.9, "vent_damage": 10.0,
		"pod_runner_cap": 4, "decor": "hive",
	},
}

# ---------------------------------------------------------------------------
# WAVE SCALING
# ---------------------------------------------------------------------------
const WAVE_QUOTA_BASE := 10
const WAVE_QUOTA_PER_WAVE := 5
const HP_GROWTH_PER_WAVE := 0.12        # Compounding until wave 20.
const HP_GROWTH_LATE := 0.19            # Compounding after wave 20.
const SPEED_GROWTH_PER_WAVE := 0.015
const SPEED_GROWTH_CAP := 0.60
const DAMAGE_GROWTH_PER_WAVE := 0.07
const SPAWN_INTERVAL_START := 1.6
const SPAWN_INTERVAL_DECAY := 0.945
const SPAWN_INTERVAL_MIN := 0.24
const SPAWN_RING_RADIUS := 790.0
const SPAWN_RING_JITTER := 90.0
const ZOMBIE_CAP := 200
## Weak machines keep the same wave pacing but hold fewer bodies at once. The
## cap is a rendering/CPU budget, not a difficulty knob: spawn interval, HP and
## damage scaling are untouched, so waves take a little longer instead of
## running at 15 fps.
const ZOMBIE_CAP_LOW_END := 110
const BULLET_CAP := 400
const BULLET_CAP_LOW_END := 160
const EARLY_CAP_BASE := 30
const EARLY_CAP_PER_WAVE := 6
const XP_WAVE_SCALING := 0.06
const SPAWN_QUEUE_CAP := 120
const TELEPORT_DISTANCE := 2000.0
const DESPAWN_DISTANCE := 3200.0
const SEPARATION_TICK := 0.12
const SEPARATION_STRENGTH := 110.0

# ---------------------------------------------------------------------------
# XP / GEMS / LEVELS
# ---------------------------------------------------------------------------
const XP_BASE := 6.0
const XP_GROWTH := 1.19
const XP_GEM_TIERS := [
	{"name": "small", "value": 1, "color": "#5ac8fa", "radius": 6.0},
	{"name": "medium", "value": 3, "color": "#7ee787", "radius": 8.0},
	{"name": "large", "value": 8, "color": "#d2a8ff", "radius": 10.0},
]
const GEM_MERGE_LIMIT := 200
const GEM_CULL_RANGE := 1500.0 # Gems further than this from the player draw nothing.
const GEM_CULL_RANGE_LOW_END := 1100.0            # Above this, new drops merge into existing gems.
const GEM_MAGNET_SPEED := 950.0
const GEM_COLLECT_RADIUS := 16.0
const GEM_LIFETIME := 85.0
const XP_BAR_HEIGHT := 18.0

# ---------------------------------------------------------------------------
# SOULS / RESULTS
# ---------------------------------------------------------------------------
const SOUL_PICKUP_CHANCE := 0.05
const SOUL_PICKUP_LUCK_SCALE := 0.0015
const SOUL_WAVE_VALUE := 10.0
const SOUL_KILL_VALUE := 0.25
const SOUL_BOSS_VALUE := 60.0
const SOUL_GOLDEN_VALUE := 150.0
const SOUL_CHEST_CHANCE := 0.006
const SOUL_PICKUP_BASE := 1.0
const SOUL_PICKUP_WAVE_SCALE := 0.03
const CHEST_DROP_CHANCE := 0.008
const CHEST_CAP := 6
const SOUL_MERGE_LIMIT := 80
const DAMAGE_NUMBER_CAP := 40

# ---------------------------------------------------------------------------
# PRESENTATION BUDGETS
# ---------------------------------------------------------------------------
const FX_PARTICLE_CAP := 140
const EFFECTS_DENSITY_DEFAULT := 1.0
const FX_RING_CAP := 20
const FX_BOLT_CAP := 24
const ZOMBIE_REDRAW_INTERVAL := 0.13    # Real seconds between skeleton sway redraws.
const PICKUP_REDRAW_INTERVAL := 0.12
const ZOMBIE_REDRAW_INTERVAL_LOW_END := 0.20
const PICKUP_REDRAW_INTERVAL_LOW_END := 0.30
const DAMAGE_REDRAW_INTERVAL := 0.08
const CHEST_REDRAW_INTERVAL := 0.10
const DRAW_CULL_RANGE := 1000.0
const DRAW_CULL_RANGE_LOW_END := 880.0

# ---------------------------------------------------------------------------
# CARD RARITY (the core RNG)
# ---------------------------------------------------------------------------
const RARITY_NAMES := ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
const RARITY_COLORS := ["#98a4b8", "#54d98c", "#4f9dff", "#bd7bff", "#ff9f43"]
const RARITY_POWER := [1.0, 1.5, 2.25, 3.5, 6.0]
const RARITY_BASE_WEIGHTS := [60.0, 25.0, 10.0, 4.0, 1.0]
const RARITY_LUCK_SHIFT := [0.0, 0.04, 0.07, 0.10, 0.15]
const CHEST_WEIGHT_MULT := [0.35, 1.0, 2.0, 3.5, 6.0]
const REROLLS_BASE := 2
const BANISHES_BASE := 1
const SKIP_HEAL_FRACTION := 0.20
const SKIP_XP_FRACTION := 0.25
const CARD_COUNT := 3
const AUTO_PICK_DELAY := 0.35

# Default auto-pick priority (player can reorder in Settings once unlocked).
const DEFAULT_AUTO_PICK_PRIORITY := [
	"damage_up", "fire_rate_up", "max_hp_up", "extra_projectile", "armor_up",
	"move_speed_up", "hp_regen", "second_wind", "crit_chance_up",
	"crit_damage_up", "pierce_up", "sunder_rounds", "ricochet", "explosive_rounds", "burn",
	"chain_lightning", "lifesteal", "range_up", "bullet_speed_up",
	"magnet_up", "xp_gain_up", "luck_up", "slow_on_hit", "shockwave",
	"orbit_blades", "cluster_payload", "cryo_nova", "inferno_engine",
	"railgun_engine", "storm_engine", "absolute_zero", "carpet_bomb", "breach_volley",
]

# ---------------------------------------------------------------------------
# SYNERGIES (owned upgrade pairs -> evolved bonus)
# ---------------------------------------------------------------------------
const SYNERGIES := [
	{
		"id": "inferno", "name": "INFERNO ROUNDS", "upgrades": ["burn", "explosive_rounds"],
		"desc": "Explosions ignite everything they touch. Explosion damage +40%.",
		"effects": {"explosive_add": 0.4},
	},
	{
		"id": "railbounce", "name": "RAILBOUNCE", "upgrades": ["pierce_up", "ricochet"],
		"desc": "Bullets gain +1 pierce and +1 ricochet.",
		"effects": {"pierce_add": 1.0, "ricochet_add": 1.0},
	},
	{
		"id": "executioner", "name": "EXECUTIONER", "upgrades": ["crit_chance_up", "crit_damage_up"],
		"desc": "Critical hits deal an extra 50% damage.",
		"effects": {"crit_mult_add": 0.5},
	},
	{
		"id": "storm", "name": "STORM SURGE", "upgrades": ["chain_lightning", "shockwave"],
		"desc": "Shockwave pulses can chain lightning to nearby zombies.",
		"effects": {"chain_add": 0.10},
	},
	{
		"id": "glacier", "name": "GLACIER PULSE", "upgrades": ["slow_on_hit", "shockwave"],
		"desc": "Shockwave pulses chill everything they touch. +12% slow.",
		"effects": {"slow_add": 0.12},
	},
	{
		"id": "swarm_lord", "name": "SWARM LORD", "upgrades": ["orbit_blades", "extra_projectile"],
		"desc": "Orbit blades gain +1 projectile and +1 blade.",
		"effects": {"projectile_add": 1.0, "orbit_add": 1.0},
	},
	{
		"id": "bone_armor", "name": "BONE ARMOR", "upgrades": ["lifesteal", "armor_up"],
		"desc": "Kills harden you. +3 Armor and +0.4 HP per kill.",
		"effects": {"armor_add": 3.0, "lifesteal_add": 0.4},
	},
	{
		"id": "solar_flare", "name": "SOLAR FLARE", "upgrades": ["burn", "second_wind"],
		"desc": "A second life becomes a second sun. +10% damage and +6 burn.",
		"effects": {"damage_pct": 0.10, "burn_add": 6.0},
	},
	{
		"id": "grave_choir", "name": "GRAVE CHOIR", "upgrades": ["carrion_feast", "grave_ward"],
		"desc": "The ossuary sings. +2 Armor and +0.25 HP per kill.",
		"effects": {"armor_add": 2.0, "lifesteal_add": 0.25},
	},
	{
		"id": "last_light", "name": "LAST LIGHT", "upgrades": ["pale_lantern", "nightglass"],
		"desc": "A lantern in the dark. +10% crit damage and +8% Souls.",
		"effects": {"crit_mult_add": 0.10, "soul_gain_pct": 0.08},
	},
]

# ---------------------------------------------------------------------------
# REBIRTH
# ---------------------------------------------------------------------------
const REBIRTH_MIN_WAVE := 15
const REBIRTH_SOUL_POWER := 0.60
const REBIRTH_SOUL_DIVISOR := 50.0
const REBIRTH_WAVE_DIVISOR := 12.0
const REBIRTH_BASE_POINTS := 0.0

# ---------------------------------------------------------------------------
# SPEED / QOL / AUDIO / UI
# ---------------------------------------------------------------------------
const SPEEDS := [1.0, 2.0, 3.0, 5.0]
const SPEED_5X_COST := 768              # Rebirth upgrade handles the unlock.
const AUTO_RESTART_SECONDS := 5.0
const MUSIC_VOLUME_DEFAULT := 0.55
const SFX_VOLUME_DEFAULT := 0.85
const SCREEN_SHAKE_DEFAULT := 1.0
const AUDIO_MIX_RATE := 22050

const GAME_VERSION := "2.5.0"
const SAVE_FILE := "user://rng_zombie_survivors_save.json"
const SAVE_VERSION := 2

# v1.9 solo Last Stand replaces the solo 45-second bleed-out dead end.
const LAST_STAND_SECONDS := 8.0
const LAST_STAND_HP_FRACTION := 0.30
const LAST_STAND_INVULN := 2.0
const SOLO_FAILED_STAND_SECONDS := 2.5
const CLEAR_SOUL_BONUS := 200

# ---------------------------------------------------------------------------
# HELPERS
# ---------------------------------------------------------------------------
func hp_scale(wave: int) -> float:
	var early := mini(wave - 1, 19)
	var late := maxi(wave - 20, 0)
	return pow(1.0 + HP_GROWTH_PER_WAVE, early) * pow(1.0 + HP_GROWTH_LATE, late)

func speed_scale(wave: int) -> float:
	return 1.0 + minf(SPEED_GROWTH_PER_WAVE * float(wave - 1), SPEED_GROWTH_CAP)

func damage_scale(wave: int) -> float:
	return pow(1.0 + DAMAGE_GROWTH_PER_WAVE, float(wave - 1))

func alive_cap(wave: int) -> int:
	return mini(zombie_cap(), EARLY_CAP_BASE + EARLY_CAP_PER_WAVE * wave)


## Hard ceiling on live bodies for the current machine profile.
func zombie_cap() -> int:
	if GameState.is_low_end():
		return ZOMBIE_CAP_LOW_END
	return ZOMBIE_CAP


func bullet_cap() -> int:
	if GameState.is_low_end():
		return BULLET_CAP_LOW_END
	return BULLET_CAP

func spawn_interval(wave: int) -> float:
	return maxf(SPAWN_INTERVAL_MIN, SPAWN_INTERVAL_START * pow(SPAWN_INTERVAL_DECAY, float(wave - 1)))

func wave_quota(wave: int) -> int:
	return WAVE_QUOTA_BASE + WAVE_QUOTA_PER_WAVE * (wave - 1)


## v1.8 S4: how much harder a party run is.
##
## These are the two knobs the whole co-op balance turns on, so they are
## constants with names rather than numbers sprinkled through game.gd. A party
## of one gets exactly 1.0 from both, which is why solo balance did not move
## when this arrived.
##
## HP grows faster than count on purpose. More bodies in the arena means each
## zombie is already easier to reach, so a run with four guns needs tougher
## targets more than it needs more of them; without the HP term a full party
## simply deletes every wave.
const PARTY_HP_PER_EXTRA := 0.6
const PARTY_COUNT_PER_EXTRA := 0.35

func party_hp_scale(players: int) -> float:
	return 1.0 + PARTY_HP_PER_EXTRA * float(maxi(0, players - 1))

func party_count_scale(players: int) -> float:
	return 1.0 + PARTY_COUNT_PER_EXTRA * float(maxi(0, players - 1))

## Live survivor count. Downed and out survivors still count as present: the
## world does not quietly get easier the moment somebody falls over.
func party_size() -> int:
	return maxi(1, GameState.player_ids().size())

func party_wave_quota(wave: int, players: int) -> int:
	return maxi(1, int(round(float(wave_quota(wave)) * party_count_scale(players))))

func party_zombie_hp(base_hp: float, players: int) -> float:
	return base_hp * party_hp_scale(players)

func xp_required(level: int) -> int:
	return maxi(1, int(floor(XP_BASE * pow(XP_GROWTH, float(level - 1)))))

func chain_interval(rate: float) -> int:
	# Chain Lightning is deterministic: every N weapon hits, one arc fires.
	# Keeping the floor at two stops a maxed build from arcing on every hit.
	if rate <= 0.0:
		return 0
	return maxi(2, int(ceil(1.0 / clampf(rate, 0.0, CHAIN_RATE_CAP))))

func elite_chance(wave: int) -> float:
	if wave < ELITE_START_WAVE:
		return 0.0
	return minf(ELITE_MAX_CHANCE, ELITE_BASE_CHANCE + ELITE_PER_WAVE * float(wave - ELITE_START_WAVE))

## v2.4 season framework: the second argument may be a season id ("blood_moon")
## or a bool kept for older callers (true = the live season, or Winterfest when
## none is live). Only that season's event rows are eligible.
func _season_id(event_active) -> String:
	if typeof(event_active) == TYPE_STRING:
		return String(event_active)
	if bool(event_active):
		var sid := Seasonal.active_id()
		return sid if not sid.is_empty() else Seasonal.WINTERFEST
	return ""

func boss_type_for_act(act: int, event_active = false) -> String:
	if act <= 0:
		return ""
	if act <= 4:
		var table: Array = BOSS_ACTS
		var sid := _season_id(event_active)
		if not sid.is_empty():
			var acts: Array = Seasonal.boss_acts(sid)
			if acts.size() >= 4:
				table = acts
		return String(table[act - 1])
	return String(BOSS_ENDLESS[(act - 5) % BOSS_ENDLESS.size()])

func boss_type_for_wave(wave: int, event_active = false) -> String:
	if wave < BOSS_EVERY_WAVES:
		return ""
	return boss_type_for_act(DescentDatabase.act_for_wave(wave), event_active)

func pick_biome(roll: float, event_active = false) -> String:
	var sid := _season_id(event_active)
	var total := 0.0
	for id in BIOMES:
		if bool(BIOMES[id].get("gate_only", false)):
			continue
		var ev := String(BIOMES[id].get("event", ""))
		if not ev.is_empty() and ev != sid:
			continue
		total += float(BIOMES[id].get("weight", 0.0))
	if total <= 0.0:
		return "frostline"
	var target := clampf(roll, 0.0, 1.0) * total
	var acc := 0.0
	for id in BIOMES:
		if bool(BIOMES[id].get("gate_only", false)):
			continue
		var ev := String(BIOMES[id].get("event", ""))
		if not ev.is_empty() and ev != sid:
			continue
		acc += float(BIOMES[id].get("weight", 0.0))
		if target <= acc:
			return id
	return "frostline"

func rarity_color(index: int) -> Color:
	return Color(RARITY_COLORS[clampi(index, 0, RARITY_COLORS.size() - 1)])

func type_color(key: String) -> Color:
	return Color(ZOMBIE_TYPES.get(key, {}).get("color", "#ffffff"))

func soul_pickup_chance(luck: float, bonus: float = 0.0) -> float:
	return minf(0.65, SOUL_PICKUP_CHANCE + luck * SOUL_PICKUP_LUCK_SCALE + maxf(0.0, bonus))

func soul_pickup_value(wave: int, bonus: float = 0.0) -> int:
	return maxi(1, int(round(SOUL_PICKUP_BASE + wave * SOUL_PICKUP_WAVE_SCALE + maxf(0.0, bonus))))
