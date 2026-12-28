extends Node
## Upgrade catalogue: base stats, behaviors and the three v1.2 evolution paths.
## Every card is data; the draft, codex and auto-pick all read from here.

const UPGRADES := {
	"damage_up": {
		"color": "#ff6b6b",
		"effects": {
			"damage_add": 3
		},
		"flavor": "Bigger holes, shorter arguments.",
		"icon": "damage",
		"max_stacks": 999,
		"name": "Hollow Points",
		"weight": 100
	},
	"fire_rate_up": {
		"color": "#ffa94d",
		"effects": {
			"fire_rate_pct": 0.09
		},
		"flavor": "The barrel is still warm. Keep going.",
		"icon": "fire",
		"max_stacks": 20,
		"name": "Hair Trigger",
		"weight": 92
	},
	"extra_projectile": {
		"color": "#7ee787",
		"effects": {
			"projectile_add": 1
		},
		"flavor": "Why settle for one answer?",
		"icon": "projectile",
		"max_stacks": 3,
		"name": "Split Barrel",
		"weight": 30
	},
	"pierce_up": {
		"color": "#8ecae6",
		"effects": {
			"pierce_add": 1
		},
		"flavor": "Line them up.",
		"icon": "pierce",
		"max_stacks": 6,
		"name": "AP Rounds",
		"weight": 52
	},
	"sunder_rounds": {
		"color": "#ffa8a8",
		"effects": {
			"sunder_add": 1
		},
		"flavor": "Armour is a suggestion.",
		"icon": "pierce",
		"max_stacks": 4,
		"name": "Sunder Rounds",
		"weight": 30
	},
	"crit_chance_up": {
		"color": "#ffd166",
		"effects": {
			"crit_chance_add": 0.035
		},
		"flavor": "Aim for the glowing bits.",
		"icon": "crit",
		"max_stacks": 10,
		"name": "Weak Spot",
		"weight": 70
	},
	"crit_damage_up": {
		"color": "#f4a261",
		"effects": {
			"crit_mult_add": 0.18
		},
		"flavor": "When it rains, it pours.",
		"icon": "crit",
		"max_stacks": 12,
		"name": "Heavy Impact",
		"weight": 64
	},
	"bullet_speed_up": {
		"color": "#89c2ff",
		"effects": {
			"bullet_speed_pct": 0.1
		},
		"flavor": "Faster than the sound of regret.",
		"icon": "speed",
		"max_stacks": 10,
		"name": "Hot Load",
		"weight": 44
	},
	"range_up": {
		"color": "#a5d8ff",
		"effects": {
			"range_pct": 0.08
		},
		"flavor": "See farther. Shoot sooner.",
		"icon": "range",
		"max_stacks": 10,
		"name": "Long Eye",
		"weight": 44
	},
	"max_hp_up": {
		"color": "#ff7088",
		"effects": {
			"max_hp_add": 20
		},
		"flavor": "More to lose, more to keep.",
		"icon": "hp",
		"max_stacks": 999,
		"name": "Thick Blood",
		"weight": 80
	},
	"hp_regen": {
		"color": "#63e6be",
		"effects": {
			"regen_add": 0.4
		},
		"flavor": "It closes while you watch.",
		"icon": "regen",
		"max_stacks": 15,
		"name": "Scab Tissue",
		"weight": 58
	},
	"move_speed_up": {
		"color": "#74c0fc",
		"effects": {
			"move_speed_pct": 0.06
		},
		"flavor": "Not running away. Running forward.",
		"icon": "boots",
		"max_stacks": 10,
		"name": "Light Feet",
		"weight": 55
	},
	"magnet_up": {
		"color": "#4dd4ac",
		"effects": {
			"pickup_radius_add": 26
		},
		"flavor": "The floor gives up its treasure.",
		"icon": "magnet",
		"max_stacks": 10,
		"name": "Greedy Pull",
		"weight": 50
	},
	"xp_gain_up": {
		"color": "#6ee7ff",
		"effects": {
			"xp_gain_pct": 0.12
		},
		"flavor": "Every kill is a lesson.",
		"icon": "xp",
		"max_stacks": 12,
		"name": "Quick Study",
		"weight": 58
	},
	"luck_up": {
		"color": "#c3f584",
		"effects": {
			"luck_add": 3
		},
		"flavor": "The cards seem to like you.",
		"icon": "luck",
		"max_stacks": 12,
		"name": "Lucky Charm",
		"weight": 48
	},
	"armor_up": {
		"color": "#adb5bd",
		"effects": {
			"armor_add": 2
		},
		"flavor": "Ugly, heavy, effective.",
		"icon": "armor",
		"max_stacks": 12,
		"name": "Scrap Plate",
		"weight": 55
	},
	"explosive_rounds": {
		"color": "#ff922b",
		"effects": {
			"explosive_add": 0.4
		},
		"flavor": "The bullet is just the delivery service.",
		"icon": "explosion",
		"max_stacks": 5,
		"name": "Explosive Rounds",
		"weight": 28
	},
	"ricochet": {
		"color": "#96f2d7",
		"effects": {
			"ricochet_add": 1
		},
		"flavor": "A bullet with unfinished business.",
		"icon": "ricochet",
		"max_stacks": 5,
		"name": "Ricochet",
		"weight": 34
	},
	"lifesteal": {
		"color": "#ff4d6d",
		"effects": {
			"lifesteal_add": 0.3
		},
		"flavor": "Every kill heals the wound.",
		"icon": "lifesteal",
		"max_stacks": 10,
		"name": "Bloodthirst",
		"weight": 40
	},
	"slow_on_hit": {
		"color": "#66d9e8",
		"effects": {
			"slow_add": 0.08
		},
		"flavor": "Cold feet, literally.",
		"icon": "slow",
		"max_stacks": 6,
		"name": "Frost Rounds",
		"weight": 42
	},
	"burn": {
		"color": "#ff7b00",
		"effects": {
			"burn_add": 3
		},
		"flavor": "The fire remembers them. Repeated hits stoke it higher.",
		"icon": "burn",
		"max_stacks": 10,
		"name": "Incendiary",
		"weight": 42
	},
	"chain_lightning": {
		"color": "#74c0fc",
		"effects": {
			"chain_add": 0.2
		},
		"flavor": "The storm keeps count. Every few hits, it answers.",
		"icon": "chain",
		"max_stacks": 5,
		"name": "Chain Lightning",
		"weight": 34
	},
	"second_wind": {
		"color": "#ffe066",
		"effects": {
			"second_wind_add": 1
		},
		"flavor": "Death can wait in the lobby.",
		"icon": "revive",
		"max_stacks": 2,
		"name": "Second Wind",
		"weight": 16
	},
	"orbit_blades": {
		"color": "#c0eb75",
		"effects": {
			"orbit_add": 1
		},
		"flavor": "Personal space, enforced.",
		"icon": "orbit",
		"max_stacks": 6,
		"name": "Orbit Blades",
		"weight": 30
	},
	"shockwave": {
		"color": "#d0bfff",
		"effects": {
			"shockwave_add": 0.4
		},
		"flavor": "A pulse of pure disagreement.",
		"icon": "shockwave",
		"max_stacks": 6,
		"name": "Shockwave",
		"weight": 30
	},
	"cluster_payload": {
		"name": "Cluster Payload",
		"icon": "explosion",
		"color": "#ffa94d",
		"flavor": "One blast becomes three. Try not to stand nearby.",
		"max_stacks": 2,
		"weight": 22,
		"effects": {
			"cluster_add": 1
		}
	},
	"cryo_nova": {
		"name": "Cryo Nova",
		"icon": "slow",
		"color": "#66d9e8",
		"flavor": "Every hit carries a little winter with it.",
		"max_stacks": 3,
		"weight": 26,
		"effects": {
			"cryo_add": 1
		}
	},
	"inferno_engine": {
		"name": "Inferno Engine",
		"icon": "burn",
		"color": "#ff922b",
		"flavor": "Explosive Rounds + Incendiary, reforged into a furnace.",
		"max_stacks": 1,
		"weight": 14,
		"evolution": true,
		"requires": {
			"burn": 3,
			"explosive_rounds": 2
		},
		"effects": {
			"evolve_inferno": 1,
			"explosive_add": 0.8,
			"burn_add": 10
		}
	},
	"sawblade": {
		"name": "Sawblade",
		"icon": "orbit",
		"color": "#ffd166",
		"flavor": "Orbit Blades + Ricochet, spun into one edge.",
		"max_stacks": 1,
		"weight": 14,
		"evolution": true,
		"requires": {
			"orbit_blades": 4,
			"ricochet": 1
		},
		"effects": {
			"evolve_sawblade": 1,
			"orbit_add": 1
		}
	},
	"railgun_engine": {
		"name": "Railgun",
		"icon": "pierce",
		"color": "#89c2ff",
		"flavor": "AP Rounds + Hot Load. The line is the target now.",
		"max_stacks": 1,
		"weight": 14,
		"evolution": true,
		"requires": {
			"pierce_up": 3,
			"bullet_speed_up": 3
		},
		"effects": {
			"evolve_railgun": 1,
			"damage_add": 14,
			"pierce_add": 2,
			"bullet_speed_pct": 0.35
		}
	},
	"storm_engine": {
		"name": "Storm Engine",
		"icon": "chain",
		"color": "#d0bfff",
		"flavor": "Chain Lightning + Shockwave. The storm learns to answer twice.",
		"max_stacks": 1,
		"weight": 14,
		"evolution": true,
		"requires": {
			"chain_lightning": 2,
			"shockwave": 2
		},
		"effects": {
			"evolve_storm": 1,
			"shockwave_add": 1,
			"chain_add": 0.15
		}
	},
	# --- v2.5 The Arsenal evolutions --------------------------------------
	"absolute_zero": {
		"name": "Absolute Zero",
		"icon": "zero",
		"color": "#74c0fc",
		"flavor": "Frost Rounds + Cryo Nova, frozen into a single point.",
		"max_stacks": 1,
		"weight": 14,
		"evolution": true,
		"requires": {
			"slow_on_hit": 3,
			"cryo_nova": 2
		},
		"effects": {
			"evolve_absolute_zero": 1,
			"cryo_add": 1,
			"slow_add": 0.08
		}
	},
	"carpet_bomb": {
		"name": "Carpet Bomb",
		"icon": "carpet",
		"color": "#ffa94d",
		"flavor": "Explosive Rounds + Cluster Payload. One blast becomes a field of them.",
		"max_stacks": 1,
		"weight": 14,
		"evolution": true,
		"requires": {
			"explosive_rounds": 3,
			"cluster_payload": 2
		},
		"effects": {
			"evolve_carpet_bomb": 1,
			"explosive_add": 0.5,
			"cluster_add": 1
		}
	},
	"breach_volley": {
		"name": "Breach Volley",
		"icon": "breach",
		"color": "#ff9f6b",
		"flavor": "AP Rounds + Sunder Rounds. Three bolts, one broken guard.",
		"max_stacks": 1,
		"weight": 14,
		"evolution": true,
		"requires": {
			"pierce_up": 3,
			"sunder_rounds": 2
		},
		"effects": {
			"evolve_breach_volley": 1,
			"pierce_add": 1,
			"sunder_add": 1
		}
	},
	# --- v1.9 Descent cards ------------------------------------------------
	"grave_ward": {
		"name": "Grave Ward", "icon": "armor", "color": "#d8dee9",
		"flavor": "The dead build a wall if you ask nicely.",
		"max_stacks": 4, "weight": 28,
		"effects": {"shield_add": 10.0, "armor_add": 1.0}
	},
	"carrion_feast": {
		"name": "Carrion Feast", "icon": "lifesteal", "color": "#8ce99a",
		"flavor": "Every corpse is a meal.",
		"max_stacks": 6, "weight": 34,
		"effects": {"lifesteal_add": 0.35}
	},
	"pale_lantern": {
		"name": "Pale Lantern", "icon": "soul", "color": "#ffe8a3",
		"flavor": "It finds what the horde leaves behind.",
		"max_stacks": 5, "weight": 40,
		"effects": {"soul_gain_pct": 0.08, "pickup_radius_add": 12.0}
	},
	"bellows": {
		"name": "Bellows", "icon": "burn", "color": "#ffa94d",
		"flavor": "Feed the fire. It knows what to do.",
		"max_stacks": 6, "weight": 30,
		"effects": {"explosive_add": 0.30, "burn_add": 2.0}
	},
	"nightglass": {
		"name": "Nightglass", "icon": "crit", "color": "#b197fc",
		"flavor": "A dark lens makes weak points glow.",
		"max_stacks": 5, "weight": 40,
		"effects": {"crit_chance_add": 0.04, "crit_mult_add": 0.08}
	},
	"quickstep": {
		"name": "Quickstep", "icon": "boots", "color": "#74c0fc",
		"flavor": "Move first. Learn faster.",
		"max_stacks": 6, "weight": 40,
		"effects": {"move_speed_pct": 0.05, "xp_gain_pct": 0.05}
	},
	"ossuary_plate": {
		"name": "Ossuary Plate", "icon": "armor", "color": "#e9d8a6",
		"flavor": "Ribs make a serviceable cuirass.",
		"max_stacks": 5, "weight": 38,
		"effects": {"armor_add": 1.5, "max_hp_add": 12.0}
	},
	"sporeheart": {
		"name": "Sporeheart", "icon": "chain", "color": "#8ce99a",
		"flavor": "Something in the nest keeps the rhythm.",
		"max_stacks": 4, "weight": 28,
		"effects": {"chain_add": 0.12, "slow_add": 0.04}
	},
	"ossuary_colossus": {
		"name": "Ossuary Colossus", "icon": "armor", "color": "#ffd8a8",
		"flavor": "Ossuary Plate + Scrap Plate, built into a walking ossuary.",
		"max_stacks": 1, "weight": 14, "evolution": true,
		"requires": {"ossuary_plate": 3, "armor_up": 3},
		"effects": {"armor_add": 10.0, "max_hp_add": 120.0, "damage_reduction_add": 0.10}
	},
	"requiem_engine": {
		"name": "Requiem Engine", "icon": "shockwave", "color": "#d0bfff",
		"flavor": "Grave Ward + Shockwave. The bells answer back.",
		"max_stacks": 1, "weight": 14, "evolution": true,
		"requires": {"grave_ward": 2, "shockwave": 2},
		"effects": {"shockwave_add": 1.0, "shield_add": 30.0, "damage_reduction_add": 0.05}
	},
	# --- Winterfest limited-time cards -------------------------------------
	# These are filtered out of the draft outside December 1 - January 6.
	"xmas_candy_cane": {
		"name": "Candy Cane Rounds",
		"icon": "candy",
		"color": "#ff6b81",
		"desc": "Rounds pierce an extra target and land critical hits a little more often.",
		"flavor": "Striped, sharp, and unreasonably festive.",
		"max_stacks": 2,
		"weight": 24,
		"event": "winterfest",
		"min_rarity": 2,
		"effects": {"pierce_add": 1.0, "crit_chance_add": 0.015}
	},
	"xmas_snowball": {
		"name": "Snowball Arsenal",
		"icon": "snow",
		"color": "#9be7ff",
		"desc": "Adds projectiles, chills what they hit, and speeds up every shot.",
		"flavor": "Pack them tight. Throw them faster.",
		"max_stacks": 2,
		"weight": 22,
		"event": "winterfest",
		"min_rarity": 2,
		"effects": {"projectile_add": 0.55, "slow_add": 0.03, "bullet_speed_pct": 0.05}
	},
	"xmas_jingle_bells": {
		"name": "Jingle Bell Blades",
		"icon": "bell",
		"color": "#ffd166",
		"desc": "More orbiting blades, a touch more move speed and fire rate.",
		"flavor": "Every ring is another blade coming around.",
		"max_stacks": 2,
		"weight": 18,
		"event": "winterfest",
		"min_rarity": 2,
		"effects": {"orbit_add": 0.45, "move_speed_pct": 0.03, "fire_rate_pct": 0.03}
	},
	"xmas_gift": {
		"name": "Gift of Giving",
		"icon": "gift",
		"color": "#69db7c",
		"desc": "More Souls, more luck, and a little extra XP from every kill.",
		"flavor": "The horde brought presents. Take them.",
		"max_stacks": 2,
		"weight": 18,
		"event": "winterfest",
		"min_rarity": 2,
		"effects": {"soul_gain_pct": 0.08, "luck_add": 5.0, "xp_gain_pct": 0.05}
	},
	"xmas_frostbite": {
		"name": "Frostbite Tips",
		"icon": "snow",
		"color": "#74c0fc",
		"desc": "Shots apply cryo and slow, with a small boost to range.",
		"flavor": "Cold enough to stop a dead heart.",
		"max_stacks": 2,
		"weight": 20,
		"event": "winterfest",
		"min_rarity": 2,
		"effects": {"cryo_add": 1.0, "slow_add": 0.025, "range_pct": 0.03}
	},
	"xmas_spirit": {
		"name": "Holiday Spirit",
		"icon": "star",
		"color": "#ff8787",
		"desc": "Bonus damage, health regeneration, and maximum health.",
		"flavor": "Warmth is a weapon. Share it with the horde.",
		"max_stacks": 2,
		"weight": 14,
		"event": "winterfest",
		"min_rarity": 3,
		"effects": {"damage_pct": 0.06, "regen_add": 0.2, "max_hp_add": 12.0}
	},
	# --- Blood Moon limited-time cards -------------------------------------
	# Filtered out of the draft outside October 1 - October 31.
	"moon_blood_tithe": {
		"name": "Blood Tithe",
		"icon": "blood",
		"color": "#e03131",
		"desc": "Every kill heals you, and your maximum health rises.",
		"flavor": "The mire takes its cut. You take yours.",
		"max_stacks": 2,
		"weight": 24,
		"event": "blood_moon",
		"min_rarity": 2,
		"effects": {"lifesteal_add": 0.25, "max_hp_add": 10.0}
	},
	"moon_crimson_edge": {
		"name": "Crimson Edge",
		"icon": "crit",
		"color": "#ff6b6b",
		"desc": "Critical hits land more often and bite harder.",
		"flavor": "Under a red moon, every wound opens wide.",
		"max_stacks": 2,
		"weight": 22,
		"event": "blood_moon",
		"min_rarity": 2,
		"effects": {"crit_chance_add": 0.02, "crit_mult_add": 0.10}
	},
	"moon_rot_bloom": {
		"name": "Rot Bloom",
		"icon": "burn",
		"color": "#ff922b",
		"desc": "Shots ignite and slow what they touch.",
		"flavor": "Something sweet and rotten flowers in the wound.",
		"max_stacks": 2,
		"weight": 20,
		"event": "blood_moon",
		"min_rarity": 2,
		"effects": {"burn_add": 2.0, "slow_add": 0.02}
	},
	"moon_grave_tide": {
		"name": "Grave Tide",
		"icon": "shockwave",
		"color": "#b197fc",
		"desc": "Stronger shockwaves and a little more armor.",
		"flavor": "The dead roll in like the tide.",
		"max_stacks": 2,
		"weight": 18,
		"event": "blood_moon",
		"min_rarity": 2,
		"effects": {"shockwave_add": 0.25, "armor_add": 1.0}
	},
	"moon_night_hunt": {
		"name": "Night Hunt",
		"icon": "speed",
		"color": "#ffa94d",
		"desc": "Move faster and fire faster.",
		"flavor": "The hunt does not wait for sunrise.",
		"max_stacks": 2,
		"weight": 20,
		"event": "blood_moon",
		"min_rarity": 2,
		"effects": {"move_speed_pct": 0.04, "fire_rate_pct": 0.04}
	},
	"moon_blessing": {
		"name": "Blood Moon Blessing",
		"icon": "moon",
		"color": "#ffd166",
		"desc": "Bonus damage, Soul gain, and health regeneration.",
		"flavor": "The moon watches its favorites.",
		"max_stacks": 2,
		"weight": 14,
		"event": "blood_moon",
		"min_rarity": 3,
		"effects": {"damage_pct": 0.06, "soul_gain_pct": 0.06, "regen_add": 0.15}
	}
}

const PERCENT_STATS := {
	"damage_pct": "damage", "fire_rate_pct": "fire rate", "range_pct": "range",
	"bullet_speed_pct": "bullet speed", "move_speed_pct": "move speed",
	"xp_gain_pct": "XP gain", "soul_gain_pct": "Soul gain",
	"skill_cost_pct": "skill costs",
}

# ---------------------------------------------------------------------------
func get_upgrade(id: String) -> Dictionary:
	return UPGRADES.get(id, {})

## Every event card, or only one season's when season_id is given.
func event_ids(season_id: String = "") -> Array:
	var out: Array = []
	for id in UPGRADES:
		var ev := String(UPGRADES[id].get("event", ""))
		if ev.is_empty():
			continue
		if not season_id.is_empty() and ev != season_id:
			continue
		out.append(id)
	return out

func eligible_ids(banished: Array, stack_counts: Dictionary, max_rarity: int = -1) -> Array:
	var out: Array = []
	var active := Seasonal.active_id()
	for id in UPGRADES:
		if id in banished:
			continue
		var def: Dictionary = UPGRADES[id]
		var ev := String(def.get("event", ""))
		if not ev.is_empty() and ev != active:
			continue
		if max_rarity >= 0:
			# A forced-rarity draft (card Boon, Famine's promise, Head Start)
			# only pays cards that can actually appear at that rarity:
			# make_card() lifts an event card to its min_rarity and an
			# evolution to Rare, so a forced Rare must not roll an Epic-only
			# event card.
			var floor_rarity := int(def.get("min_rarity", 0))
			if bool(def.get("evolution", false)):
				floor_rarity = maxi(floor_rarity, 2)
			if floor_rarity > max_rarity:
				continue
		if int(stack_counts.get(id, 0)) >= int(def.max_stacks):
			continue
		var ready := true
		for required_id in def.get("requires", {}):
			if int(stack_counts.get(required_id, 0)) < int(def.requires[required_id]):
				ready = false
				break
		if not ready:
			continue
		out.append(id)
	return out

func evolution_ids() -> Array:
	var out: Array = []
	for id in UPGRADES:
		if bool(UPGRADES[id].get("evolution", false)):
			out.append(id)
	return out

func roll_rarity(luck: float, boosted: bool = false, rng: RandomNumberGenerator = null) -> int:
	var weights: Array = []
	var total := 0.0
	for i in Balance.RARITY_BASE_WEIGHTS.size():
		var w: float = float(Balance.RARITY_BASE_WEIGHTS[i]) * (1.0 + luck * float(Balance.RARITY_LUCK_SHIFT[i]))
		if boosted:
			w *= float(Balance.CHEST_WEIGHT_MULT[i])
		weights.append(w)
		total += w
	var roll := (rng.randf() if rng != null else randf()) * total
	var acc := 0.0
	for i in weights.size():
		acc += float(weights[i])
		if roll <= acc:
			return i
	return 0

func make_card(id: String, rarity: int, stacks: int = 0) -> Dictionary:
	var def: Dictionary = UPGRADES.get(id, {})
	if def.is_empty():
		return {}
	var is_evolution := bool(def.get("evolution", false))
	if is_evolution:
		rarity = maxi(rarity, 2)
	if int(def.get("min_rarity", 0)) > rarity:
		rarity = int(def.min_rarity)
	var power: float = float(Balance.RARITY_POWER[rarity])
	var effects: Dictionary = {}
	for key in def.get("effects", {}):
		effects[key] = float(def.effects[key]) * power
	var value_text := format_effects(effects)
	if is_evolution:
		value_text = _evolution_value_text(id)
	var card := {
		"id": id,
		"name": def.get("name", id),
		"icon": def.get("icon", "damage"),
		"color": def.get("color", "#ffffff"),
		"flavor": def.get("flavor", ""),
		"max_stacks": int(def.get("max_stacks", 1)),
		"rarity": rarity,
		"rarity_name": "EVOLUTION" if is_evolution else Balance.RARITY_NAMES[rarity],
		"rarity_color": "#ffb86b" if is_evolution else Balance.rarity_color(rarity),
		"power": power,
		"effects": effects,
		"stacks": stacks,
		"value_text": value_text,
		"special": false,
		"evolution": is_evolution,
		"event": String(def.get("event", "")),
		"requires": def.get("requires", {}).duplicate(true),
		"requires_text": _requires_text(def.get("requires", {})),
	}
	return card

func _evolution_value_text(id: String) -> String:
	match id:
		"inferno_engine": return "Blasts +25% radius\nBurn ticks +55% damage"
		"railgun_engine": return "Shots pierce 8 targets\n+18% damage and speed"
		"storm_engine": return "Shockwaves chain twice\n+15% chain rate"
		"ossuary_colossus": return "+10 Armor\n+120 max HP\n+10% damage reduction"
		"requiem_engine": return "+1 shockwave power\n+30 shield\n+5% damage reduction"
		"absolute_zero": return "4 cold hits freeze zombies\nFrozen take +25% damage\nKills shatter for 75% in a burst"
		"carpet_bomb": return "Explosions scatter 4 delayed bomblets\nBomblets: 45% radius, 28% damage"
		"breach_volley": return "Each shot becomes 3 bolts\nBolts pierce +1 and break shields\nMarked targets take +15% damage"
		_: return "Evolves this weapon path"

func pick_weighted(ids: Array, rng: RandomNumberGenerator = null) -> String:
	if ids.is_empty():
		return ""
	var total := 0.0
	for id in ids:
		total += float(UPGRADES[id].get("weight", 10.0))
	var roll := (rng.randf() if rng != null else randf()) * total
	var acc := 0.0
	for id in ids:
		acc += float(UPGRADES[id].get("weight", 10.0))
		if roll <= acc:
			return id
	return ids[ids.size() - 1]

# ---------------------------------------------------------------------------
# Human readable effect values used on cards and tooltips.
# ---------------------------------------------------------------------------
func format_effects(effects: Dictionary) -> String:
	var parts: Array = []
	for key in effects:
		parts.append(format_effect(key, float(effects[key])))
	return "\n".join(parts)

func format_effect(key: String, v: float) -> String:
	match key:
		"damage_add": return "+%s damage" % _num(v, 1)
		"max_hp_add": return "+%s max HP" % _num(v, 0)
		"regen_add": return "+%s HP / sec" % _num(v, 2)
		"projectile_add": return "+%d projectile%s" % [maxi(1, int(round(v))), "" if int(round(v)) == 1 else "s"]
		"pierce_add": return "+%d pierce" % int(round(v))
		"sunder_add": return "+%d sunder\n+%d%% damage vs shielded" % [
			int(round(v)), int(round(v * 35.0))]
		"ricochet_add": return "+%d ricochet" % int(round(v))
		"crit_chance_add": return "+%s%% crit chance" % _num(v * 100.0, 1)
		"crit_mult_add": return "+%s%% crit damage" % _num(v * 100.0, 0)
		"luck_add": return "+%s Luck" % _num(v, 0)
		"armor_add": return "+%s Armor" % _num(v, 0)
		"shield_add": return "+%s Shield" % _num(v, 0)
		"damage_reduction_add": return "+%s%% damage reduction" % _num(v * 100.0, 0)
		"pickup_radius_add": return "+%s pickup radius" % _num(v, 0)
		"lifesteal_add": return "+%s HP per kill" % _num(v, 2)
		"explosive_add": return "+%s explosion power" % _num(v, 2)
		"slow_add": return "+%s%% slow on hit" % _num(v * 100.0, 0)
		"burn_add": return "+%s burn damage / sec\n+%d%% of hit damage" % [
			_num(v, 1), int(round(Balance.BURN_HIT_DAMAGE_FRACTION * 100.0))]
		"damage_pct": return "+%s%% damage" % _num(v * 100.0, 0)
		"fire_rate_pct": return "+%s%% fire rate" % _num(v * 100.0, 0)
		"move_speed_pct": return "+%s%% move speed" % _num(v * 100.0, 0)
		"bullet_speed_pct": return "+%s%% bullet speed" % _num(v * 100.0, 0)
		"range_pct": return "+%s%% range" % _num(v * 100.0, 0)
		"xp_gain_pct": return "+%s%% XP gain" % _num(v * 100.0, 0)
		"soul_gain_pct": return "+%s%% Soul gain" % _num(v * 100.0, 0)
		"skill_cost_pct": return "-%s%% skill tree costs" % _num(v * 100.0, 0)
		"second_wind_add": return "+%d revive%s" % [maxi(0, int(round(v))), "" if int(round(v)) == 1 else "s"]
		"orbit_add": return "+%d orbiting blade%s" % [maxi(0, int(round(v))), "" if int(round(v)) == 1 else "s"]
		"shockwave_add": return "+%s shockwave power" % _num(v, 2)
		"chain_add": return "Chain every %d hits" % maxi(1, int(round(1.0 / maxf(v, 0.001))))
		"cluster_add": return "Explosions split into %d bomblet%s" % [int(round(v)) + 1, "" if int(round(v)) == 0 else "s"]
		"cryo_add": return "Hits chill zombies nearby"
		"evolve_inferno": return "EVOLUTION: explosions become infernos"
		"evolve_railgun": return "EVOLUTION: shots become railgun rounds"
		"evolve_storm": return "EVOLUTION: shockwaves chain twice"
		"evolve_absolute_zero": return "EVOLUTION: cold hits freeze and shatter"
		"evolve_carpet_bomb": return "EVOLUTION: explosions scatter bomblets"
		"evolve_breach_volley": return "EVOLUTION: shots become a three-bolt volley"
		"healing_pct": return "%s%% healing" % _num(v * 100.0, 0)
		"soul_drop_chance_add": return "+%s%% Soul drop chance" % _num(v * 100.0, 0)
		"soul_drop_value_add": return "+%s Soul per drop" % _num(v, 0)
		# v2.1 skill-tree keys (Chaos draft odds, Descent payouts).
		"chest_pct": return "+%s%% chest chance" % _num(v * 100.0, 0)
		"golden_pct": return "+%s%% Golden Zombie chance" % _num(v * 100.0, 0)
		"route_rerolls_add": return "+%d Gate route reroll%s" % [maxi(0, int(round(v))), "" if maxi(0, int(round(v))) == 1 else "s"]
		"boon_pct": return "+%s%% Boon power" % _num(v * 100.0, 1)
		"threat_soul_pct": return "+%s%% Souls at Threat 1+" % _num(v * 100.0, 1)
		"contract_soul_pct": return "+%s%% Souls with a Contract active" % _num(v * 100.0, 1)
		"act_soul_pct": return "+%s%% Souls per Act cleared" % _num(v * 100.0, 1)
		_: return "+%s %s" % [_num(v, 1), key.replace("_", " ")]

func _num(v: float, decimals: int) -> String:
	var fmt := "%." + str(decimals) + "f"
	var s := fmt % v
	if decimals > 0 and "." in s:
		while s.ends_with("0"):
			s = s.substr(0, s.length() - 1)
		if s.ends_with("."):
			s = s.substr(0, s.length() - 1)
	return s

func _requires_text(requires: Dictionary) -> String:
	var parts: Array = []
	for id in requires:
		var name := String(UPGRADES.get(id, {}).get("name", id)).to_upper()
		parts.append("%s x%d" % [name, int(requires[id])])
	return "  +  ".join(parts)
