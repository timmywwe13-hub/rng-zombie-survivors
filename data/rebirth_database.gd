extends Node
## REBIRTH DATABASE - permanent global upgrades bought with Rebirth Points.
## These never reset (except the Soul balance and skill tree do).
## Add one dictionary entry to add a new rebirth upgrade.

const UPGRADES := {
	"rb_damage": {
		"name": "Primal Fury", "icon": "damage", "color": "#ff6b6b",
		"desc": "+8% damage per rank, applied to every future run.",
		"max_rank": 10, "base_cost": 1, "cost_growth": 1.50,
		"effects": {"damage_pct": 0.08},
	},
	"rb_health": {
		"name": "Ancestral Vigor", "icon": "hp", "color": "#ff7088",
		"desc": "+8% max HP per rank.",
		"max_rank": 10, "base_cost": 1, "cost_growth": 1.50,
		"effects": {"max_hp_pct": 0.08},
	},
	"rb_xp": {
		"name": "Old Knowledge", "icon": "xp", "color": "#6ee7ff",
		"desc": "+10% XP gain per rank.",
		"max_rank": 10, "base_cost": 1, "cost_growth": 1.50,
		"effects": {"xp_gain_pct": 0.10},
	},
	"rb_souls": {
		"name": "Soul Conduit", "icon": "soul", "color": "#ffd43b",
		"desc": "+10% Souls from every source per rank.",
		"max_rank": 10, "base_cost": 1, "cost_growth": 1.50,
		"effects": {"soul_gain_pct": 0.10},
	},
	"rb_start_level": {
		"name": "Born Ready", "icon": "level", "color": "#c3f584",
		"desc": "Start each run 1 level higher with a free upgrade.",
		"max_rank": 10, "base_cost": 2, "cost_growth": 1.55,
		"effects": {"start_level_add": 1},
	},
	"rb_start_wave": {
		"name": "Deep Start", "icon": "danger", "color": "#ff922b",
		"desc": "Start each run 1 wave higher. Riskier and much faster.",
		"max_rank": 10, "base_cost": 3, "cost_growth": 1.60,
		"effects": {"start_wave_add": 1},
	},
	"rb_rerolls": {
		"name": "Fate Twister", "icon": "reroll", "color": "#96f2d7",
		"desc": "+1 reroll at the start of every run.",
		"max_rank": 5, "base_cost": 2, "cost_growth": 1.70,
		"effects": {"rerolls_add": 1},
	},
	"rb_discount": {
		"name": "Eternal Memory", "icon": "soul", "color": "#a5d8ff",
		"desc": "Skill tree nodes cost 5% less per rank.",
		"max_rank": 8, "base_cost": 2, "cost_growth": 1.60,
		"effects": {"skill_cost_pct": 0.05},
	},
	"rb_luck": {
		"name": "Favored by Chaos", "icon": "luck", "color": "#c3f584",
		"desc": "+5 Luck per rank. Better rarity odds and drops.",
		"max_rank": 10, "base_cost": 1, "cost_growth": 1.55,
		"effects": {"luck_add": 5},
	},
	"rb_crit": {
		"name": "Precision Ancestry", "icon": "crit", "color": "#ffd166",
		"desc": "+3% crit chance and +8% crit damage per rank.",
		"max_rank": 8, "base_cost": 2, "cost_growth": 1.60,
		"effects": {"crit_chance_add": 0.03, "crit_mult_add": 0.08},
	},
	"rb_speed5": {
		"name": "Temporal Rush", "icon": "speed", "color": "#89c2ff",
		"desc": "Unlocks the 5x game speed option.",
		"max_rank": 1, "base_cost": 4, "cost_growth": 2.0,
		"effects": {"unlock_speed5": 1},
	},
	"rb_auto_pick": {
		"name": "Auto-Pilot", "icon": "card", "color": "#bd7bff",
		"desc": "Unlocks Auto-Pick upgrades (priority list in Settings).",
		"max_rank": 1, "base_cost": 3, "cost_growth": 2.0,
		"effects": {"unlock_auto_pick": 1},
	},
}

func get_upgrade(id: String) -> Dictionary:
	return UPGRADES.get(id, {})

func cost(id: String, rank: int) -> int:
	var def: Dictionary = UPGRADES.get(id, {})
	if def.is_empty():
		return 999999
	return maxi(1, int(ceil(float(def.base_cost) * pow(float(def.cost_growth), float(rank)))))

func next_effect_text(id: String) -> String:
	var def: Dictionary = UPGRADES.get(id, {})
	if def.is_empty():
		return ""
	return UpgradeDatabase.format_effects(def.get("effects", {}))

func total_multiplier(ranks: Dictionary) -> float:
	# Display-only product of the four core global multipliers.
	var damage := 1.0
	var health := 1.0
	var xp := 1.0
	var souls := 1.0
	for id in UPGRADES:
		var rank := int(ranks.get(id, 0))
		if rank <= 0:
			continue
		var def: Dictionary = UPGRADES[id]
		for key in def.get("effects", {}):
			match key:
				"damage_pct": damage += float(def.effects[key]) * rank
				"max_hp_pct": health += float(def.effects[key]) * rank
				"xp_gain_pct": xp += float(def.effects[key]) * rank
				"soul_gain_pct": souls += float(def.effects[key]) * rank
	return damage * health * xp * souls
