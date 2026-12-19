extends Node
## SKILL TREE DATABASE - 140 permanent nodes across five branches (v2.1).
## Add a node by adding one dictionary entry with a position and parent list.
## Costs grow 1.35x per rank; a Rebirth upgrade can discount them further.
## The v1.5.1 tree (72 nodes, o*/d*/u*) is frozen: its ranks, parents and
## costs are a promise. v2.1 adds Chaos (c*) and Descent (s*) beside it.

const BRANCH_ORDER := ["offense", "defense", "utility", "chaos", "descent"]

const BRANCH_COLORS := {
	"offense": "#ff5c5c",
	"defense": "#4dabf7",
	"utility": "#ffd43b",
	"chaos": "#c77dff",
	"descent": "#38d9a9",
}

const BRANCH_NAMES := {
	"offense": "OFFENSE",
	"defense": "DEFENSE",
	"utility": "ECONOMY & UTILITY",
	"chaos": "CHAOS",
	"descent": "DESCENT",
}

const BRANCH_IDENTITY := {
	"offense": "IDENTITY / Converge raw projectiles into a single killing lane.",
	"defense": "IDENTITY / Outlast the horde, then break its momentum on your shield.",
	"utility": "IDENTITY / Turn Souls and luck into tempo, rerolls and evolution.",
	"chaos": "IDENTITY / Make randomness a weapon - rerolls, luck, rarity, and the price of every wager.",
	"descent": "IDENTITY / Master the Descent - every Act, Gate, Contract and Threat pays you back.",
}


const NODES := {
	# ---------------------------- OFFENSE ---------------------------------
	"o1": {
		"name": "Sharpened Rounds", "branch": "offense", "pos": Vector2(-260, 0),
		"icon": "sword", "max_rank": 10, "base_cost": 10, "parents": [],
		"effects": {"damage_pct": 0.05},
		"desc": "Every bullet hits a little harder.",
	},
	"o2": {
		"name": "Rapid Fire", "branch": "offense", "pos": Vector2(-380, -80),
		"icon": "fire", "max_rank": 8, "base_cost": 15, "parents": ["o1"],
		"effects": {"fire_rate_pct": 0.04},
		"desc": "Squeeze the trigger faster.",
	},
	"o3": {
		"name": "Steady Aim", "branch": "offense", "pos": Vector2(-380, 80),
		"icon": "crit", "max_rank": 8, "base_cost": 20, "parents": ["o1"],
		"effects": {"crit_chance_add": 0.02},
		"desc": "Find the weak spot more often.",
	},
	"o4": {
		"name": "Bonebreaker", "branch": "offense", "pos": Vector2(-430, 180),
		"icon": "crit", "max_rank": 8, "base_cost": 20, "parents": ["o3"],
		"effects": {"crit_mult_add": 0.08},
		"desc": "Critical hits leave a mark.",
	},
	"o5": {
		"name": "Twin Barrels", "branch": "offense", "pos": Vector2(-510, -150),
		"icon": "projectile", "max_rank": 2, "base_cost": 250, "parents": ["o2"],
		"effects": {"projectile_add": 1},
		"desc": "Start every run with an extra projectile.",
	},
	"o6": {
		"name": "Penetrator", "branch": "offense", "pos": Vector2(-510, -30),
		"icon": "pierce", "max_rank": 3, "base_cost": 70, "parents": ["o2"],
		"effects": {"pierce_add": 1},
		"desc": "Start every run with +1 pierce per rank.",
	},
	"o7": {
		"name": "Overpressure", "branch": "offense", "pos": Vector2(-510, 90),
		"icon": "speed", "max_rank": 8, "base_cost": 20, "parents": ["o2"],
		"effects": {"bullet_speed_pct": 0.06},
		"desc": "Faster bullets reach farther before they drop.",
	},
	"o8": {
		"name": "Long Barrel", "branch": "offense", "pos": Vector2(-640, -220),
		"icon": "range", "max_rank": 8, "base_cost": 20, "parents": ["o1"],
		"effects": {"range_pct": 0.05},
		"desc": "Auto-target counts a larger zone.",
	},
	"o9": {
		"name": "Demolitionist", "branch": "offense", "pos": Vector2(-640, 120),
		"icon": "explosion", "max_rank": 3, "base_cost": 120, "parents": ["o4"],
		"effects": {"explosive_add": 0.4},
		"desc": "Unlocks explosive rounds from level 1 and adds blast power.",
	},
	"o10": {
		"name": "Eagle Eye", "branch": "offense", "pos": Vector2(-650, 0),
		"icon": "crit", "max_rank": 5, "base_cost": 40, "parents": ["o3"],
		"effects": {"crit_chance_add": 0.03},
		"desc": "An even better eye for weak points.",
	},
	"o11": {
		"name": "Glass Cannon", "branch": "offense", "pos": Vector2(-780, 190),
		"icon": "damage", "max_rank": 3, "base_cost": 60, "parents": ["o9"],
		"effects": {"damage_pct": 0.12, "max_hp_pct": -0.05},
		"desc": "Huge damage, but you sacrifice max HP.",
	},
	"o12": {
		"name": "Overclock", "branch": "offense", "pos": Vector2(-780, 70),
		"icon": "fire", "max_rank": 5, "base_cost": 50, "parents": ["o7"],
		"effects": {"fire_rate_pct": 0.08},
		"desc": "Unsafe, unsanctioned, unstoppable.",
	},
	"o13": {
		"name": "Marksman", "branch": "offense", "pos": Vector2(-780, -190),
		"icon": "range", "max_rank": 5, "base_cost": 60, "parents": ["o8"],
		"effects": {"bullet_speed_pct": 0.10, "range_pct": 0.10},
		"desc": "Distance is a suggestion.",
	},
	"o14": {
		"name": "APEX PREDATOR", "branch": "offense", "pos": Vector2(-930, -60),
		"icon": "star", "max_rank": 1, "base_cost": 1200, "parents": ["o11", "o12", "o13"],
		"effects": {"damage_pct": 0.25, "fire_rate_pct": 0.15, "projectile_add": 1, "crit_mult_add": 0.25},
		"desc": "KEYSTONE: +25% damage, +15% fire rate, +1 projectile, +25% crit damage.",
		"keystone": true,
	},

	# ---------------------------- DEFENSE ---------------------------------
	"d1": {
		"name": "Vitality", "branch": "defense", "pos": Vector2(260, 0),
		"icon": "hp", "max_rank": 10, "base_cost": 10, "parents": [],
		"effects": {"max_hp_pct": 0.04},
		"desc": "A larger health pool for every run.",
	},
	"d2": {
		"name": "Regeneration", "branch": "defense", "pos": Vector2(380, -80),
		"icon": "regen", "max_rank": 8, "base_cost": 15, "parents": ["d1"],
		"effects": {"regen_add": 0.20},
		"desc": "Slowly recover health at all times.",
	},
	"d3": {
		"name": "Plating", "branch": "defense", "pos": Vector2(380, 80),
		"icon": "armor", "max_rank": 8, "base_cost": 20, "parents": ["d1"],
		"effects": {"armor_add": 1},
		"desc": "Flat damage reduction on every hit.",
	},
	"d4": {
		"name": "Resilience", "branch": "defense", "pos": Vector2(500, -150),
		"icon": "shield", "max_rank": 6, "base_cost": 25, "parents": ["d1"],
		"effects": {"invincibility_add": 0.05},
		"desc": "Longer invincibility window after a hit.",
	},
	"d5": {
		"name": "Barrier", "branch": "defense", "pos": Vector2(510, 150),
		"icon": "shield", "max_rank": 5, "base_cost": 40, "parents": ["d3"],
		"effects": {"shield_add": 10},
		"desc": "Start every run with a shield that absorbs damage.",
	},
	"d6": {
		"name": "Leech", "branch": "defense", "pos": Vector2(510, 30),
		"icon": "lifesteal", "max_rank": 5, "base_cost": 40, "parents": ["d3"],
		"effects": {"lifesteal_add": 0.20},
		"desc": "Heal a little every time a zombie dies to you.",
	},
	"d7": {
		"name": "Second Wind", "branch": "defense", "pos": Vector2(640, -220),
		"icon": "revive", "max_rank": 1, "base_cost": 300, "parents": ["d4"],
		"effects": {"second_wind_add": 1},
		"desc": "Revive once per run instead of dying.",
	},
	"d8": {
		"name": "Thick Skin", "branch": "defense", "pos": Vector2(640, 0),
		"icon": "skin", "max_rank": 5, "base_cost": 35, "parents": ["d2"],
		"effects": {"damage_reduction_add": 0.02},
		"desc": "Percentage damage reduction, on top of armor.",
	},
	"d9": {
		"name": "Bulwark", "branch": "defense", "pos": Vector2(650, 120),
		"icon": "armor", "max_rank": 3, "base_cost": 80, "parents": ["d5"],
		"effects": {"max_hp_pct": 0.08, "armor_add": 2},
		"desc": "A wall of health and steel.",
	},
	"d10": {
		"name": "Bloodlust", "branch": "defense", "pos": Vector2(650, 240),
		"icon": "blood", "max_rank": 4, "base_cost": 60, "parents": ["d6"],
		"effects": {"lifesteal_add": 0.50},
		"desc": "Kills restore significantly more health.",
	},
	"d11": {
		"name": "Undying", "branch": "defense", "pos": Vector2(780, -270),
		"icon": "revive", "max_rank": 1, "base_cost": 500, "parents": ["d7"],
		"effects": {"second_wind_add": 1, "max_hp_pct": 0.15},
		"desc": "An extra revive, plus 15% max HP.",
	},
	"d12": {
		"name": "Fortify", "branch": "defense", "pos": Vector2(780, -120),
		"icon": "regen", "max_rank": 5, "base_cost": 50, "parents": ["d8"],
		"effects": {"armor_add": 1, "regen_add": 0.30},
		"desc": "Armor and regeneration together.",
	},
	"d13": {
		"name": "Aegis", "branch": "defense", "pos": Vector2(780, 160),
		"icon": "shield", "max_rank": 3, "base_cost": 100, "parents": ["d9"],
		"effects": {"shield_add": 25},
		"desc": "A much larger starting shield.",
	},
	"d14": {
		"name": "BASTION", "branch": "defense", "pos": Vector2(930, -60),
		"icon": "star", "max_rank": 1, "base_cost": 1200, "parents": ["d11", "d12", "d13"],
		"effects": {"max_hp_pct": 0.30, "armor_add": 8, "second_wind_add": 1},
		"desc": "KEYSTONE: +30% max HP, +8 armor, +1 revive.",
		"keystone": true,
	},

	# ----------------------- ECONOMY & UTILITY ----------------------------
	"u1": {
		"name": "Greed", "branch": "utility", "pos": Vector2(0, 0),
		"icon": "soul", "max_rank": 10, "base_cost": 10, "parents": [],
		"effects": {"soul_gain_pct": 0.05},
		"desc": "Souls flow a little more freely.",
	},
	"u2": {
		"name": "Scholarship", "branch": "utility", "pos": Vector2(-360, 95),
		"icon": "xp", "max_rank": 8, "base_cost": 15, "parents": ["u1"],
		"effects": {"xp_gain_pct": 0.04},
		"desc": "Every gem is worth more experience.",
	},
	"u3": {
		"name": "Magnetism", "branch": "utility", "pos": Vector2(-120, 95),
		"icon": "magnet", "max_rank": 8, "base_cost": 15, "parents": ["u1"],
		"effects": {"pickup_radius_add": 10},
		"desc": "Pull XP and Souls from farther away.",
	},
	"u4": {
		"name": "Extra Reroll", "branch": "utility", "pos": Vector2(-480, 190),
		"icon": "reroll", "max_rank": 3, "base_cost": 60, "parents": ["u2"],
		"effects": {"rerolls_add": 1},
		"desc": "Start each run with another reroll.",
	},
	"u5": {
		"name": "Banishment", "branch": "utility", "pos": Vector2(-50, 190),
		"icon": "banish", "max_rank": 2, "base_cost": 80, "parents": ["u3"],
		"effects": {"banishes_add": 1},
		"desc": "Banish one more card from the pool each run.",
	},
	"u6": {
		"name": "Fortunate", "branch": "utility", "pos": Vector2(115, 95),
		"icon": "luck", "max_rank": 8, "base_cost": 25, "parents": ["u1"],
		"effects": {"luck_add": 2},
		"desc": "Shift card rarity odds upward.",
	},
	"u7": {
		"name": "Fleet Footed", "branch": "utility", "pos": Vector2(355, 95),
		"icon": "boots", "max_rank": 8, "base_cost": 20, "parents": ["u1"],
		"effects": {"move_speed_pct": 0.02},
		"desc": "Move faster from the start of each run.",
	},
	"u8": {
		"name": "Hoarder", "branch": "utility", "pos": Vector2(-240, 190),
		"icon": "soul", "max_rank": 5, "base_cost": 40, "parents": ["u2"],
		"effects": {"soul_gain_pct": 0.08},
		"desc": "A bigger cut of every Soul source.",
	},
	"u9": {
		"name": "Head Start", "branch": "utility", "pos": Vector2(-580, 285),
		"icon": "level", "max_rank": 4, "base_cost": 100, "parents": ["u4"],
		"effects": {"start_level_add": 1},
		"desc": "Begin each run at a higher level with free upgrades.",
	},
	"u10": {
		"name": "Free Choice", "branch": "utility", "pos": Vector2(-580, 380),
		"icon": "card", "max_rank": 1, "base_cost": 400, "parents": ["u9"],
		"effects": {"free_card_add": 1},
		"desc": "Start each run with one free card choice.",
	},
	"u11": {
		"name": "Vacuum", "branch": "utility", "pos": Vector2(60, 285),
		"icon": "collect", "max_rank": 1, "base_cost": 250, "parents": ["u5"],
		"effects": {"auto_collect_add": 1},
		"desc": "Automatically collect every gem once per wave.",
	},
	"u12": {
		"name": "Fortune's Favor", "branch": "utility", "pos": Vector2(190, 190),
		"icon": "luck", "max_rank": 5, "base_cost": 70, "parents": ["u6"],
		"effects": {"luck_add": 5},
		"desc": "A serious nudge toward rarer cards.",
	},
	"u13": {
		"name": "Soul Harvest", "branch": "utility", "pos": Vector2(-250, 285),
		"icon": "soul", "max_rank": 5, "base_cost": 60, "parents": ["u8"],
		"effects": {"soul_gain_pct": 0.15},
		"desc": "The dead are generous.",
	},
	"u14": {
		"name": "TYCOON", "branch": "utility", "pos": Vector2(0, 470),
		"icon": "star", "max_rank": 1, "base_cost": 1200, "parents": ["u10", "u11", "u12", "u13"],
		"effects": {"soul_gain_pct": 0.50, "xp_gain_pct": 0.25, "rerolls_add": 2, "start_level_add": 2},
		"desc": "KEYSTONE: +50% Souls, +25% XP, +2 rerolls, start 2 levels higher.",
		"keystone": true,
	},
	# ---------------------- EXPANSION: OFFENSE --------------------------
	"o15": {
		"name": "Chemical Rounds", "branch": "offense", "pos": Vector2(-800, 300),
		"icon": "burn", "max_rank": 5, "base_cost": 55, "parents": ["o11"],
		"effects": {"burn_add": 0.30},
		"desc": "Rounds leave a burning wound behind.",
	},
	"o16": {
		"name": "Cluster Warhead", "branch": "offense", "pos": Vector2(-650, 300),
		"icon": "explosion", "max_rank": 2, "base_cost": 180, "parents": ["o9"],
		"effects": {"cluster_add": 1},
		"desc": "Explosions split into extra bomblets.",
	},
	"o17": {
		"name": "Toxic Bloom", "branch": "offense", "pos": Vector2(-950, 390),
		"icon": "burn", "max_rank": 4, "base_cost": 100, "parents": ["o15"],
		"effects": {"damage_pct": 0.06, "burn_add": 0.40},
		"desc": "Burn damage feeds your raw firepower.",
	},
	"o18": {
		"name": "Plaguebringer", "branch": "offense", "pos": Vector2(-1100, 390),
		"icon": "star", "max_rank": 1, "base_cost": 700, "parents": ["o17"],
		"effects": {"burn_add": 0.80, "damage_pct": 0.10},
		"desc": "Everything you touch keeps burning.",
	},
	"o19": {
		"name": "Cold Bore", "branch": "offense", "pos": Vector2(-780, -340),
		"icon": "speed", "max_rank": 5, "base_cost": 45, "parents": ["o13"],
		"effects": {"bullet_speed_pct": 0.08},
		"desc": "A tighter barrel means a flatter trajectory.",
	},
	"o20": {
		"name": "Rail Momentum", "branch": "offense", "pos": Vector2(-930, -340),
		"icon": "pierce", "max_rank": 2, "base_cost": 220, "parents": ["o19"],
		"effects": {"pierce_add": 1, "bullet_speed_pct": 0.10},
		"desc": "Bullets punch through another body.",
	},
	"o21": {
		"name": "Singularity", "branch": "offense", "pos": Vector2(-1080, -340),
		"icon": "crit", "max_rank": 3, "base_cost": 300, "parents": ["o20"],
		"effects": {"damage_pct": 0.10, "crit_mult_add": 0.15},
		"desc": "A round so dense it bends the fight around it.",
	},
	"o22": {
		"name": "Warlord", "branch": "offense", "pos": Vector2(-1080, -60),
		"icon": "damage", "max_rank": 5, "base_cost": 180, "parents": ["o14"],
		"effects": {"damage_pct": 0.10, "fire_rate_pct": 0.05},
		"desc": "The apex predator learns to command the pack.",
	},
	"o23": {
		"name": "Soul Piercer", "branch": "offense", "pos": Vector2(-1080, 90),
		"icon": "pierce", "max_rank": 2, "base_cost": 260, "parents": ["o14"],
		"effects": {"pierce_add": 1, "bullet_speed_pct": 0.10},
		"desc": "No body is thick enough to stop it.",
	},
	"o24": {
		"name": "EXTINCTION", "branch": "offense", "pos": Vector2(-1220, 150),
		"icon": "star", "max_rank": 1, "base_cost": 2500, "parents": ["o21", "o22"],
		"effects": {"damage_pct": 0.35, "fire_rate_pct": 0.20, "projectile_add": 1, "crit_mult_add": 0.50},
		"desc": "KEYSTONE: +35% damage, +20% fire rate, +1 projectile, +50% crit damage.",
		"keystone": true,
	},

	# ---------------------- EXPANSION: DEFENSE --------------------------
	"d15": {
		"name": "Vampiric Aura", "branch": "defense", "pos": Vector2(800, 330),
		"icon": "blood", "max_rank": 5, "base_cost": 55, "parents": ["d10"],
		"effects": {"lifesteal_add": 0.15},
		"desc": "Every kill feeds a little more life back.",
	},
	"d16": {
		"name": "Crimson Feast", "branch": "defense", "pos": Vector2(950, 330),
		"icon": "lifesteal", "max_rank": 2, "base_cost": 240, "parents": ["d15"],
		"effects": {"lifesteal_add": 0.40, "max_hp_pct": 0.05},
		"desc": "The horde becomes a moving health pack.",
	},
	"d17": {
		"name": "Pain Conduit", "branch": "defense", "pos": Vector2(650, 370),
		"icon": "skin", "max_rank": 5, "base_cost": 65, "parents": ["d10"],
		"effects": {"damage_reduction_add": 0.01},
		"desc": "Turn part of every hit into nothing.",
	},
	"d18": {
		"name": "Sanguine Shield", "branch": "defense", "pos": Vector2(500, 310),
		"icon": "shield", "max_rank": 3, "base_cost": 120, "parents": ["d6"],
		"effects": {"shield_add": 10, "lifesteal_add": 0.10},
		"desc": "A blood-fed barrier that starts every run ready.",
	},
	"d19": {
		"name": "BLOODBOUND", "branch": "defense", "pos": Vector2(1090, 390),
		"icon": "star", "max_rank": 1, "base_cost": 2000, "parents": ["d16", "d17"],
		"effects": {"lifesteal_add": 0.50, "damage_reduction_add": 0.08, "max_hp_pct": 0.10},
		"desc": "KEYSTONE: massive lifesteal and 8% damage reduction.",
		"keystone": true,
	},
	"d20": {
		"name": "Undying II", "branch": "defense", "pos": Vector2(930, -260),
		"icon": "revive", "max_rank": 1, "base_cost": 900, "parents": ["d11"],
		"effects": {"second_wind_add": 1},
		"desc": "One more second chance per run.",
	},
	"d21": {
		"name": "Eternal", "branch": "defense", "pos": Vector2(1070, -260),
		"icon": "star", "max_rank": 1, "base_cost": 1600, "parents": ["d20"],
		"effects": {"max_hp_pct": 0.15, "armor_add": 4, "damage_reduction_add": 0.05},
		"desc": "Death keeps missing you.",
	},
	"d22": {
		"name": "Titan", "branch": "defense", "pos": Vector2(1090, -60),
		"icon": "hp", "max_rank": 3, "base_cost": 300, "parents": ["d14"],
		"effects": {"max_hp_pct": 0.10, "armor_add": 3},
		"desc": "A body built to outlast the arena.",
	},
	"d23": {
		"name": "Juggernaut", "branch": "defense", "pos": Vector2(1090, 90),
		"icon": "armor", "max_rank": 2, "base_cost": 360, "parents": ["d14"],
		"effects": {"damage_reduction_add": 0.02, "armor_add": 2},
		"desc": "Walk through the horde. Let it break first.",
	},
	"d24": {
		"name": "FORTRESS", "branch": "defense", "pos": Vector2(1220, 210),
		"icon": "star", "max_rank": 1, "base_cost": 2500, "parents": ["d21", "d22"],
		"effects": {"max_hp_pct": 0.30, "armor_add": 10, "shield_add": 50},
		"desc": "KEYSTONE: +30% max HP, +10 armor and a 50-point starting shield.",
		"keystone": true,
	},

	# ---------------------- EXPANSION: UTILITY --------------------------
	"u15": {
		"name": "Golden Touch", "branch": "utility", "pos": Vector2(-430, 480),
		"icon": "soul", "max_rank": 5, "base_cost": 55, "parents": ["u10"],
		"effects": {"soul_gain_pct": 0.10},
		"desc": "Everything you touch pays a little better.",
	},
	"u16": {
		"name": "Midas", "branch": "utility", "pos": Vector2(-430, 580),
		"icon": "soul", "max_rank": 3, "base_cost": 240, "parents": ["u15"],
		"effects": {"soul_gain_pct": 0.20},
		"desc": "The arena starts to look like a vault.",
	},
	"u17": {
		"name": "Soul Furnace", "branch": "utility", "pos": Vector2(-250, 480),
		"icon": "xp", "max_rank": 5, "base_cost": 65, "parents": ["u13"],
		"effects": {"soul_gain_pct": 0.10, "xp_gain_pct": 0.05},
		"desc": "Burn the dead for Souls and experience.",
	},
	"u18": {
		"name": "Legacy", "branch": "utility", "pos": Vector2(40, 580),
		"icon": "level", "max_rank": 2, "base_cost": 800, "parents": ["u14"],
		"effects": {"start_level_add": 1},
		"desc": "Every run begins stronger than the last.",
	},
	"u19": {
		"name": "Jackpot", "branch": "utility", "pos": Vector2(200, 380),
		"icon": "luck", "max_rank": 3, "base_cost": 120, "parents": ["u12"],
		"effects": {"luck_add": 4},
		"desc": "The card table tilts a little further your way.",
	},
	"u20": {
		"name": "Windrunner", "branch": "utility", "pos": Vector2(360, 285),
		"icon": "boots", "max_rank": 5, "base_cost": 45, "parents": ["u7"],
		"effects": {"move_speed_pct": 0.03},
		"desc": "Outrun the horde, not just outgun it.",
	},
	"u21": {
		"name": "Loaded Dice", "branch": "utility", "pos": Vector2(470, 390),
		"icon": "luck", "max_rank": 2, "base_cost": 300, "parents": ["u19"],
		"effects": {"luck_add": 6},
		"desc": "Rare cards start showing up early.",
	},
	"u22": {
		"name": "MIDAS TOUCH", "branch": "utility", "pos": Vector2(-580, 610),
		"icon": "star", "max_rank": 1, "base_cost": 2500, "parents": ["u16", "u17"],
		"effects": {"soul_gain_pct": 0.40, "xp_gain_pct": 0.25, "rerolls_add": 2},
		"desc": "KEYSTONE: +40% Souls, +25% XP and +2 rerolls.",
		"keystone": true,
	},
	"u23": {
		"name": "Fast Forward", "branch": "utility", "pos": Vector2(-710, 390),
		"icon": "level", "max_rank": 2, "base_cost": 700, "parents": ["u14"],
		"effects": {"start_wave_add": 1},
		"desc": "Skip the warm-up. Start deeper into the wave count.",
	},
	"u24": {
		"name": "DYNASTY", "branch": "utility", "pos": Vector2(150, 680),
		"icon": "star", "max_rank": 1, "base_cost": 2500, "parents": ["u18", "u21"],
		"effects": {"start_level_add": 2, "free_card_add": 1, "luck_add": 10},
		"desc": "KEYSTONE: start 2 levels higher with a free card and +10 luck.",
		"keystone": true,
	},

	# ---------------------------- CHAOS (v2.1) ------------------------------
	# Make randomness a weapon. Rank-dense ladders on purpose: the v2.1 tree
	# is a many-rebirth goal and bulk buy is how it is meant to be bought.
	# No node here grants a raw combat stat - wagers pay in Souls, XP, Luck,
	# chests and Goldens, and cost HP, armor, regen or i-frames instead.
	"c1": {
		"name": "Snake Eyes", "branch": "chaos", "pos": Vector2(0, 0),
		"icon": "luck", "max_rank": 12, "base_cost": 7, "parents": [],
		"effects": {"luck_add": 0.4},
		"desc": "Every draft starts a little closer to your side.",
	},
	"c2": {
		"name": "Four-Leaf Charm", "branch": "chaos", "pos": Vector2(-170, -90),
		"icon": "luck", "max_rank": 12, "base_cost": 7, "parents": ["c1"],
		"effects": {"luck_add": 0.4},
		"desc": "Luck is a muscle. This one lifts.",
	},
	"c3": {
		"name": "Chest Watcher", "branch": "chaos", "pos": Vector2(-320, -160),
		"icon": "gift", "max_rank": 13, "base_cost": 8, "parents": ["c2"],
		"effects": {"chest_pct": 0.08},
		"desc": "You notice chests before they exist.",
	},
	"c4": {
		"name": "Gilded Scent", "branch": "chaos", "pos": Vector2(-470, -230),
		"icon": "star", "max_rank": 13, "base_cost": 8, "parents": ["c3"],
		"effects": {"golden_pct": 0.10},
		"desc": "Gold smells different after a while.",
	},
	"c5": {
		"name": "Lucky Streak", "branch": "chaos", "pos": Vector2(-250, -280),
		"icon": "luck", "max_rank": 13, "base_cost": 8, "parents": ["c2"],
		"effects": {"luck_add": 0.5},
		"desc": "Ride it. Do not question it.",
	},
	"c6": {
		"name": "Treasure Tide", "branch": "chaos", "pos": Vector2(-400, -350),
		"icon": "gift", "max_rank": 13, "base_cost": 10, "parents": ["c5"],
		"effects": {"chest_pct": 0.08, "luck_add": 0.2},
		"desc": "The floor starts paying out.",
	},
	"c7": {
		"name": "Golden Hour", "branch": "chaos", "pos": Vector2(-560, -300),
		"icon": "star", "max_rank": 13, "base_cost": 10, "parents": ["c4"],
		"effects": {"golden_pct": 0.10, "soul_gain_pct": 0.01},
		"desc": "Every shine is an invitation.",
	},
	"c8": {
		"name": "Fortune's Coil", "branch": "chaos", "pos": Vector2(-180, -400),
		"icon": "luck", "max_rank": 14, "base_cost": 11, "parents": ["c5"],
		"effects": {"luck_add": 0.5},
		"desc": "The string only pulls your way.",
	},
	"c9": {
		"name": "Whispering Die", "branch": "chaos", "pos": Vector2(-330, -470),
		"icon": "luck", "max_rank": 13, "base_cost": 13, "parents": ["c8"],
		"effects": {"luck_add": 0.6, "chest_pct": 0.05},
		"desc": "It tells you before it lands.",
	},
	"c10": {
		"name": "Serpent's Eye", "branch": "chaos", "pos": Vector2(-490, -430),
		"icon": "star", "max_rank": 13, "base_cost": 13, "parents": ["c6", "c7"],
		"effects": {"golden_pct": 0.12},
		"desc": "You see the gleam through the horde.",
	},
	"c11": {
		"name": "Double or Nothing", "branch": "chaos", "pos": Vector2(-640, -380),
		"icon": "luck", "max_rank": 4, "base_cost": 110, "parents": ["c9", "c10"],
		"effects": {"chest_pct": 0.20, "luck_add": 0.5},
		"desc": "Everything rides. That is the point.",
	},
	"c12": {
		"name": "WILD CARD", "branch": "chaos", "pos": Vector2(-760, -300),
		"icon": "star", "max_rank": 1, "base_cost": 1500, "parents": ["c11", "c8"],
		"effects": {"luck_add": 8, "chest_pct": 0.30, "golden_pct": 0.30, "rerolls_add": 1},
		"desc": "KEYSTONE: +8 Luck, +30% chest and Golden chance, +1 reroll.",
		"keystone": true,
	},
	"c13": {
		"name": "Quick Thinker", "branch": "chaos", "pos": Vector2(170, -90),
		"icon": "soul", "max_rank": 14, "base_cost": 7, "parents": ["c1"],
		"effects": {"soul_gain_pct": 0.012},
		"desc": "Decisions pay. Even the fast ones.",
	},
	"c14": {
		"name": "Tuition", "branch": "chaos", "pos": Vector2(320, -160),
		"icon": "xp", "max_rank": 13, "base_cost": 8, "parents": ["c13"],
		"effects": {"xp_gain_pct": 0.012},
		"desc": "Mistakes are tuition. This one attends class.",
	},
	"c15": {
		"name": "Second Thoughts", "branch": "chaos", "pos": Vector2(470, -230),
		"icon": "reroll", "max_rank": 3, "base_cost": 110, "parents": ["c14"],
		"effects": {"rerolls_add": 1},
		"desc": "Reroll one more time, per rank.",
	},
	"c16": {
		"name": "Banishing Act", "branch": "chaos", "pos": Vector2(620, -300),
		"icon": "banish", "max_rank": 3, "base_cost": 120, "parents": ["c15"],
		"effects": {"banishes_add": 1},
		"desc": "Unsee one more card, per rank.",
	},
	"c17": {
		"name": "Cold Read", "branch": "chaos", "pos": Vector2(390, -300),
		"icon": "luck", "max_rank": 14, "base_cost": 10, "parents": ["c14"],
		"effects": {"luck_add": 0.4},
		"desc": "You know the deck. It does not know you.",
	},
	"c18": {
		"name": "Loaded Deck", "branch": "chaos", "pos": Vector2(540, -370),
		"icon": "card", "max_rank": 13, "base_cost": 11, "parents": ["c17"],
		"effects": {"luck_add": 0.5, "soul_gain_pct": 0.008},
		"desc": "Shuffle in your favor, quietly.",
	},
	"c19": {
		"name": "Card Counter", "branch": "chaos", "pos": Vector2(690, -440),
		"icon": "card", "max_rank": 14, "base_cost": 13, "parents": ["c18"],
		"effects": {"xp_gain_pct": 0.015},
		"desc": "Every card dealt is information.",
	},
	"c20": {
		"name": "Bonus Offer", "branch": "chaos", "pos": Vector2(250, -420),
		"icon": "card", "max_rank": 2, "base_cost": 300, "parents": ["c17"],
		"effects": {"free_card_add": 1},
		"desc": "Start each run with one more free card.",
	},
	"c21": {
		"name": "Wild Guess", "branch": "chaos", "pos": Vector2(470, -480),
		"icon": "luck", "max_rank": 14, "base_cost": 14, "parents": ["c18"],
		"effects": {"luck_add": 0.6, "xp_gain_pct": 0.01},
		"desc": "Sometimes the wrong answer is the right one.",
	},
	"c22": {
		"name": "House Edge", "branch": "chaos", "pos": Vector2(620, -520),
		"icon": "soul", "max_rank": 13, "base_cost": 15, "parents": ["c19", "c21"],
		"effects": {"soul_gain_pct": 0.015, "chest_pct": 0.05},
		"desc": "The game was never against you.",
	},
	"c23": {
		"name": "CROOKED CROWN", "branch": "chaos", "pos": Vector2(770, -420),
		"icon": "star", "max_rank": 1, "base_cost": 1600, "parents": ["c16", "c22"],
		"effects": {"rerolls_add": 2, "banishes_add": 1, "luck_add": 6, "soul_gain_pct": 0.15},
		"desc": "KEYSTONE: +2 rerolls, +1 banish, +6 Luck, +15% Souls.",
		"keystone": true,
	},
	"c24": {
		"name": "Wagered Blood", "branch": "chaos", "pos": Vector2(-140, 150),
		"icon": "blood", "max_rank": 14, "base_cost": 8, "parents": ["c1"],
		"effects": {"soul_gain_pct": 0.015, "max_hp_pct": -0.004},
		"desc": "Souls run in the family. Yours included.",
	},
	"c25": {
		"name": "Thin Vessel", "branch": "chaos", "pos": Vector2(-280, 240),
		"icon": "armor", "max_rank": 13, "base_cost": 10, "parents": ["c24"],
		"effects": {"xp_gain_pct": 0.015, "armor_add": -0.08},
		"desc": "Armor was never the point.",
	},
	"c26": {
		"name": "Bleeding Bluff", "branch": "chaos", "pos": Vector2(-420, 330),
		"icon": "regen", "max_rank": 13, "base_cost": 11, "parents": ["c25"],
		"effects": {"soul_gain_pct": 0.012, "regen_add": -0.02},
		"desc": "Regen is for people who plan to survive.",
	},
	"c27": {
		"name": "Short Odds", "branch": "chaos", "pos": Vector2(-160, 320),
		"icon": "luck", "max_rank": 4, "base_cost": 140, "parents": ["c24"],
		"effects": {"luck_add": 1.5, "max_hp_pct": -0.02},
		"desc": "Bet the blood for the luck.",
	},
	"c28": {
		"name": "All In", "branch": "chaos", "pos": Vector2(-300, 420),
		"icon": "danger", "max_rank": 14, "base_cost": 13, "parents": ["c26"],
		"effects": {"soul_gain_pct": 0.015, "invincibility_add": -0.006},
		"desc": "The window after a hit closes sooner.",
	},
	"c29": {
		"name": "Dice with Death", "branch": "chaos", "pos": Vector2(-440, 480),
		"icon": "danger", "max_rank": 13, "base_cost": 14, "parents": ["c28"],
		"effects": {"xp_gain_pct": 0.015, "luck_add": 0.4, "max_hp_pct": -0.003},
		"desc": "Death deals. You call.",
	},
	"c30": {
		"name": "Fool's Ledger", "branch": "chaos", "pos": Vector2(-180, 470),
		"icon": "soul", "max_rank": 3, "base_cost": 180, "parents": ["c27"],
		"effects": {"soul_gain_pct": 0.03, "max_hp_pct": -0.03},
		"desc": "Credit where none is owed.",
	},
	"c31": {
		"name": "High Rollers", "branch": "chaos", "pos": Vector2(-320, 560),
		"icon": "gift", "max_rank": 13, "base_cost": 15, "parents": ["c29"],
		"effects": {"chest_pct": 0.08, "max_hp_pct": -0.003},
		"desc": "The big blinds hide in the chest.",
	},
	"c32": {
		"name": "Widow's Wager", "branch": "chaos", "pos": Vector2(-460, 600),
		"icon": "star", "max_rank": 14, "base_cost": 17, "parents": ["c31"],
		"effects": {"golden_pct": 0.12, "soul_gain_pct": 0.01, "max_hp_pct": -0.004},
		"desc": "Grief pays the highest dividend.",
	},
	"c33": {
		"name": "Last Chip", "branch": "chaos", "pos": Vector2(-200, 620),
		"icon": "reroll", "max_rank": 2, "base_cost": 340, "parents": ["c30"],
		"effects": {"rerolls_add": 1, "soul_gain_pct": 0.04, "max_hp_pct": -0.03},
		"desc": "Push it to the middle anyway.",
	},
	"c34": {
		"name": "Owed in Full", "branch": "chaos", "pos": Vector2(-340, 700),
		"icon": "luck", "max_rank": 14, "base_cost": 18, "parents": ["c32", "c33"],
		"effects": {"luck_add": 0.5, "soul_gain_pct": 0.012},
		"desc": "The house always pays you back. Eventually.",
	},

	# ---------------------------- DESCENT (v2.1) ----------------------------
	# Master the run structure. Every key here pays out of the Descent layer:
	# Acts, Gates, Contracts, Threats and Boons. Like Chaos, no node grants a
	# raw combat stat - the payout is Souls, Boon power and route control.
	"s1": {
		"name": "Descent Initiate", "branch": "descent", "pos": Vector2(0, 0),
		"icon": "level", "max_rank": 12, "base_cost": 7, "parents": [],
		"effects": {"soul_gain_pct": 0.01},
		"desc": "You know the way down now.",
	},
	"s2": {
		"name": "Salvage Rites", "branch": "descent", "pos": Vector2(-170, -90),
		"icon": "soul", "max_rank": 12, "base_cost": 7, "parents": ["s1"],
		"effects": {"act_soul_pct": 0.002},
		"desc": "Every Act you close pays a salvage fee.",
	},
	"s3": {
		"name": "Deep Pockets", "branch": "descent", "pos": Vector2(-320, -160),
		"icon": "soul", "max_rank": 13, "base_cost": 8, "parents": ["s2"],
		"effects": {"soul_gain_pct": 0.012},
		"desc": "The pouch was always deeper than the map.",
	},
	"s4": {
		"name": "Act Breaker", "branch": "descent", "pos": Vector2(-470, -230),
		"icon": "level", "max_rank": 12, "base_cost": 8, "parents": ["s3"],
		"effects": {"act_soul_pct": 0.003},
		"desc": "Acts fall. The toll remains.",
	},
	"s5": {
		"name": "Bone Count", "branch": "descent", "pos": Vector2(-250, -280),
		"icon": "xp", "max_rank": 13, "base_cost": 10, "parents": ["s2"],
		"effects": {"xp_gain_pct": 0.012},
		"desc": "Every bone is a lesson, billed to the arena.",
	},
	"s6": {
		"name": "Grave Tithe", "branch": "descent", "pos": Vector2(-400, -350),
		"icon": "soul", "max_rank": 13, "base_cost": 11, "parents": ["s5"],
		"effects": {"act_soul_pct": 0.002, "soul_gain_pct": 0.006},
		"desc": "The dead contribute.",
	},
	"s7": {
		"name": "Vault Marrow", "branch": "descent", "pos": Vector2(-560, -300),
		"icon": "soul", "max_rank": 14, "base_cost": 13, "parents": ["s4"],
		"effects": {"soul_gain_pct": 0.014},
		"desc": "Reach the marrow of every run.",
	},
	"s8": {
		"name": "Descent Dividend", "branch": "descent", "pos": Vector2(-180, -400),
		"icon": "xp", "max_rank": 13, "base_cost": 13, "parents": ["s5"],
		"effects": {"act_soul_pct": 0.003},
		"desc": "Interest on every floor you survive.",
	},
	"s9": {
		"name": "Interest Accrued", "branch": "descent", "pos": Vector2(-330, -470),
		"icon": "soul", "max_rank": 4, "base_cost": 150, "parents": ["s8"],
		"effects": {"soul_gain_pct": 0.025},
		"desc": "It compounds. Quietly. Relentlessly.",
	},
	"s10": {
		"name": "Final Tally", "branch": "descent", "pos": Vector2(-490, -430),
		"icon": "xp", "max_rank": 13, "base_cost": 14, "parents": ["s6", "s7"],
		"effects": {"act_soul_pct": 0.002, "xp_gain_pct": 0.008},
		"desc": "Add it up before the dark does.",
	},
	"s11": {
		"name": "The Long Road Down", "branch": "descent", "pos": Vector2(-640, -380),
		"icon": "level", "max_rank": 3, "base_cost": 200, "parents": ["s9", "s10"],
		"effects": {"act_soul_pct": 0.006},
		"desc": "The deep floors pay the deep dues.",
	},
	"s12": {
		"name": "DEEP DELVER", "branch": "descent", "pos": Vector2(-760, -300),
		"icon": "star", "max_rank": 1, "base_cost": 1600, "parents": ["s10", "s11"],
		"effects": {"act_soul_pct": 0.012, "soul_gain_pct": 0.12},
		"desc": "KEYSTONE: +1.2% Souls per Act cleared, +12% Souls.",
		"keystone": true,
	},
	"s13": {
		"name": "Gate Scout", "branch": "descent", "pos": Vector2(170, -90),
		"icon": "book", "max_rank": 12, "base_cost": 7, "parents": ["s1"],
		"effects": {"boon_pct": 0.006},
		"desc": "You know what the Gates are worth before you walk in.",
	},
	"s14": {
		"name": "Route Reader", "branch": "descent", "pos": Vector2(320, -160),
		"icon": "reroll", "max_rank": 2, "base_cost": 170, "parents": ["s13"],
		"effects": {"route_rerolls_add": 1},
		"desc": "Reroll the three Gate routes, once per rank.",
	},
	"s15": {
		"name": "Boon Haggle", "branch": "descent", "pos": Vector2(470, -230),
		"icon": "gift", "max_rank": 13, "base_cost": 8, "parents": ["s14"],
		"effects": {"boon_pct": 0.008},
		"desc": "Every Boon signs at a better price.",
	},
	"s16": {
		"name": "Fine Print", "branch": "descent", "pos": Vector2(620, -300),
		"icon": "book", "max_rank": 13, "base_cost": 10, "parents": ["s15"],
		"effects": {"boon_pct": 0.006, "soul_gain_pct": 0.006},
		"desc": "You read it. It reads you. Fair trade.",
	},
	"s17": {
		"name": "Gate Fee", "branch": "descent", "pos": Vector2(390, -300),
		"icon": "level", "max_rank": 12, "base_cost": 10, "parents": ["s14"],
		"effects": {"act_soul_pct": 0.002},
		"desc": "Toll both ways.",
	},
	"s18": {
		"name": "Threshold Key", "branch": "descent", "pos": Vector2(540, -370),
		"icon": "reroll", "max_rank": 2, "base_cost": 190, "parents": ["s17"],
		"effects": {"route_rerolls_add": 1, "boon_pct": 0.015},
		"desc": "Doors you may not like, twice over.",
	},
	"s19": {
		"name": "Roadwarden", "branch": "descent", "pos": Vector2(690, -440),
		"icon": "shield", "max_rank": 13, "base_cost": 13, "parents": ["s16"],
		"effects": {"boon_pct": 0.008},
		"desc": "The road owes you a welcome.",
	},
	"s20": {
		"name": "Safe House", "branch": "descent", "pos": Vector2(250, -420),
		"icon": "soul", "max_rank": 13, "base_cost": 11, "parents": ["s17"],
		"effects": {"soul_gain_pct": 0.012},
		"desc": "Rest easy. The dark pays for it.",
	},
	"s21": {
		"name": "Switchback", "branch": "descent", "pos": Vector2(470, -480),
		"icon": "boots", "max_rank": 13, "base_cost": 14, "parents": ["s19"],
		"effects": {"boon_pct": 0.008, "act_soul_pct": 0.002},
		"desc": "A better view of the same cliff.",
	},
	"s22": {
		"name": "Gatekeeper's Cut", "branch": "descent", "pos": Vector2(620, -520),
		"icon": "soul", "max_rank": 14, "base_cost": 15, "parents": ["s19", "s21"],
		"effects": {"soul_gain_pct": 0.012, "boon_pct": 0.005},
		"desc": "The keeper takes a cut. You keep the rest.",
	},
	"s23": {
		"name": "GATE MASTER", "branch": "descent", "pos": Vector2(770, -420),
		"icon": "star", "max_rank": 1, "base_cost": 1500, "parents": ["s18", "s22"],
		"effects": {"route_rerolls_add": 1, "boon_pct": 0.04, "act_soul_pct": 0.006},
		"desc": "KEYSTONE: +1 route reroll, +4% Boon power, +0.6% Souls per Act.",
		"keystone": true,
	},
	"s24": {
		"name": "Threat Reader", "branch": "descent", "pos": Vector2(-140, 150),
		"icon": "book", "max_rank": 13, "base_cost": 8, "parents": ["s1"],
		"effects": {"threat_soul_pct": 0.006},
		"desc": "The higher the Threat, the deeper the purse.",
	},
	"s25": {
		"name": "Contract Scrivener", "branch": "descent", "pos": Vector2(-280, 240),
		"icon": "card", "max_rank": 13, "base_cost": 10, "parents": ["s24"],
		"effects": {"contract_soul_pct": 0.008},
		"desc": "Read the fine print. Sign anyway.",
	},
	"s26": {
		"name": "Risk Auditor", "branch": "descent", "pos": Vector2(-420, 330),
		"icon": "danger", "max_rank": 13, "base_cost": 11, "parents": ["s25"],
		"effects": {"threat_soul_pct": 0.005, "contract_soul_pct": 0.005},
		"desc": "Every risk is an invoice you collect.",
	},
	"s27": {
		"name": "Bounty Board", "branch": "descent", "pos": Vector2(-160, 320),
		"icon": "soul", "max_rank": 12, "base_cost": 10, "parents": ["s24"],
		"effects": {"soul_gain_pct": 0.012},
		"desc": "Somebody always pays for the headline.",
	},
	"s28": {
		"name": "Peril Payroll", "branch": "descent", "pos": Vector2(-300, 420),
		"icon": "soul", "max_rank": 14, "base_cost": 13, "parents": ["s26"],
		"effects": {"contract_soul_pct": 0.008},
		"desc": "Danger, itemized and reimbursed.",
	},
	"s29": {
		"name": "Iron Contract", "branch": "descent", "pos": Vector2(-440, 480),
		"icon": "card", "max_rank": 13, "base_cost": 14, "parents": ["s28"],
		"effects": {"threat_soul_pct": 0.006, "xp_gain_pct": 0.008},
		"desc": "Signed in ink. Enforced in blood.",
	},
	"s30": {
		"name": "Debt Collector", "branch": "descent", "pos": Vector2(-180, 470),
		"icon": "soul", "max_rank": 4, "base_cost": 180, "parents": ["s27"],
		"effects": {"contract_soul_pct": 0.015},
		"desc": "The arena owes you. Collect loudly.",
	},
	"s31": {
		"name": "Peril's Ledger", "branch": "descent", "pos": Vector2(-320, 560),
		"icon": "book", "max_rank": 13, "base_cost": 15, "parents": ["s29"],
		"effects": {"threat_soul_pct": 0.006, "act_soul_pct": 0.002},
		"desc": "Every line item settles in your favor.",
	},
	"s32": {
		"name": "The Last Descent", "branch": "descent", "pos": Vector2(-460, 600),
		"icon": "level", "max_rank": 14, "base_cost": 17, "parents": ["s31"],
		"effects": {"threat_soul_pct": 0.005, "contract_soul_pct": 0.005},
		"desc": "The bottom floor pays the top wage.",
	},
	"s33": {
		"name": "Sealed Accord", "branch": "descent", "pos": Vector2(-200, 620),
		"icon": "shield", "max_rank": 3, "base_cost": 210, "parents": ["s30", "s31"],
		"effects": {"threat_soul_pct": 0.012},
		"desc": "Terms negotiated with the dark itself.",
	},
	"s34": {
		"name": "Abyssal Due", "branch": "descent", "pos": Vector2(-340, 700),
		"icon": "soul", "max_rank": 14, "base_cost": 18, "parents": ["s32", "s33"],
		"effects": {"soul_gain_pct": 0.012, "threat_soul_pct": 0.003, "contract_soul_pct": 0.003},
		"desc": "Everything down here owes you a little.",
	},
}

func get_node_data(id: String) -> Dictionary:
	return NODES.get(id, {})

func all_ids() -> Array:
	return NODES.keys()

func rank_cost(id: String, rank: int, cost_mult: float = 1.0) -> int:
	var def: Dictionary = NODES.get(id, {})
	if def.is_empty():
		return 999999
	return maxi(1, int(ceil(float(def.base_cost) * pow(1.35, float(rank)) * cost_mult)))

func total_effect_text(id: String, rank: int) -> String:
	var def: Dictionary = NODES.get(id, {})
	if def.is_empty() or rank <= 0:
		return "No ranks purchased"
	var effects: Dictionary = {}
	for key in def.get("effects", {}):
		effects[key] = float(def.effects[key]) * float(rank)
	return UpgradeDatabase.format_effects(effects)

func next_effect_text(id: String, rank: int) -> String:
	var def: Dictionary = NODES.get(id, {})
	if def.is_empty() or rank >= int(def.max_rank):
		return "Maxed out"
	var effects: Dictionary = {}
	for key in def.get("effects", {}):
		effects[key] = float(def.effects[key])
	return UpgradeDatabase.format_effects(effects)

## v1.6: keystones keep a real, visible identity beyond their stat bundle.
const KEYSTONE_IDENTITY := {
	"o14": "Predator's Mark: deals 20% extra damage to elites and bosses.",
	"o24": "Extinction Pulse: a critical kill detonates a small blast.",
	"d14": "Last Bastion: clearing a wave refills 20 shield.",
	"d19": "Bloodbound: overhealing spills into shield above your cap (up to +30).",
	"d24": "Fortress Counter: a broken shield shoves the horde back.",
	"u14": "Tycoon's Ledger: skipping a card makes its heal and XP 50% stronger.",
	"u22": "Midas Touch: Golden Zombies linger 3 seconds longer.",
	"u24": "Dynasty Pick: your first card draft of a run rolls chest-tier rarity.",
	"c12": "Wild Card: every fourth card you are offered rolls one rarity tier higher.",
	"c23": "Crooked Crown: chests you open pay +25 bonus Souls.",
	"s12": "Deep Delver: every Gate you pass pays +100 bonus Souls.",
	"s23": "Gate Master: Boons at your Gates roll one tier higher.",
}

## A cheap-ish first pass in branch order: everything an early player would buy
## first, used as the seed for a saved build preset.
func build_order() -> Array:
	var out: Array = []
	for b in BRANCH_ORDER:
		var ids: Array = []
		for id in NODES:
			if String(NODES[id].get("branch", "")) == b:
				ids.append(id)
		ids.sort_custom(func(a, c):
			var ca: int = int(NODES[a].get("base_cost", 0))
			var cc: int = int(NODES[c].get("base_cost", 0))
			if ca != cc:
				return ca < cc
			return String(a) < String(c)
		)
		for id in ids:
			out.append(id)
	return out

func keystone_ids() -> Array:
	var out: Array = []
	for id in NODES:
		if bool(NODES[id].get("keystone", false)):
			out.append(id)
	return out

func identity_text(id: String) -> String:
	return String(KEYSTONE_IDENTITY.get(id, ""))

func is_available(id: String, ranks: Dictionary) -> bool:
	var def: Dictionary = NODES.get(id, {})
	if def.is_empty():
		return false
	var parents: Array = def.get("parents", [])
	if parents.is_empty():
		return true
	for p in parents:
		if int(ranks.get(p, 0)) <= 0:
			return false
	return true
