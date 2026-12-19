extends Node
## PACT DATABASE - v1.6 post-rebirth vows. Exactly one pact can be active.
## A pact is a real bargain: a clear bonus paired with a permanent cost for the
## whole run. Pact effects are folded into stats once per run, never stacked.

const PACTS := {
"pact_berserker": {
"name": "BERSERKER", "icon": "damage", "color": "#ff5c5c",
"bonus": "+35% damage",
"cost": "-20% max HP",
"desc": "Hit harder than anything in the yard can hit back.",
"effects": {"damage_pct": 0.35, "max_hp_pct": -0.20},
},
"pact_swift": {
"name": "WINDRUNNER", "icon": "speed", "color": "#4dabf7",
"bonus": "+25% move speed",
"cost": "-15% fire rate",
"desc": "Outrun the horde and make every shot count.",
"effects": {"move_speed_pct": 0.25, "fire_rate_pct": -0.15},
},
"pact_soulbound": {
"name": "SOULBOUND", "icon": "soul", "color": "#ffd43b",
"bonus": "+50% Souls, +1 reroll",
"cost": "-25% XP gain",
"desc": "Trade faster levels for a much richer harvest.",
"effects": {"soul_gain_pct": 0.50, "rerolls_add": 1, "xp_gain_pct": -0.25},
},
"pact_bulwark": {
"name": "BULWARK", "icon": "shield", "color": "#96f2d7",
"bonus": "+40% max HP, +4 armor",
"cost": "-20% move speed, -10% damage",
"desc": "Become the wall the horde breaks against.",
"effects": {"max_hp_pct": 0.40, "armor_add": 4.0, "move_speed_pct": -0.20, "damage_pct": -0.10},
},
}

const NO_PACT := ""

func get_pact(id: String) -> Dictionary:
	return PACTS.get(id, {})

func all_ids() -> Array:
	return PACTS.keys()

func is_valid(id: String) -> bool:
	return id.is_empty() or PACTS.has(id)

func effect_text(id: String) -> String:
	var def: Dictionary = get_pact(id)
	if def.is_empty():
		return "No pact. A clean run with no extra cost."
	return "%s  ·  %s" % [String(def.get("bonus", "")), String(def.get("cost", ""))]
