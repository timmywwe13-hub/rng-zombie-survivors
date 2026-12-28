extends Node
## v1.9 DESCENT DATABASE
## Act, Gate, Contract, Boon and Threat data. All of it is local and static;
## gameplay reads this through GameState so a save can never invent a rule.

const ACT_WAVES := 10
const MAX_ACT := 4

const CONTRACTS := {
	"bloodrush": {
		"name": "Bloodrush", "risk": 1, "souls": 0.15,
		"rule": "Enemy move speed +18%; contact damage +10%.",
		"effects": {"enemy_speed": 1.18, "enemy_damage": 1.10},
		"boon_tier": 1,
	},
	"iron_horde": {
		"name": "Iron Horde", "risk": 1, "souls": 0.20,
		"rule": "Enemy HP +30%; slightly fewer bodies.",
		"effects": {"enemy_hp": 1.30, "spawn_interval": 1.12},
		"boon_tier": 1,
	},
	"open_season": {
		"name": "Open Season", "risk": 2, "souls": 0.20,
		"rule": "Elite chance +8%; elite HP +25%; elites drop +1 Soul.",
		"effects": {"elite_chance_bonus": 0.08, "elite_hp": 1.25, "elite_souls_add": 1.0},
		"boon_tier": 2,
	},
	"thin_rations": {
		"name": "Thin Rations", "risk": 2, "souls": 0.25,
		"rule": "All healing and regeneration -40%.",
		"effects": {"healing": 0.60},
		"boon_tier": 2, "gate_rerolls": 1,
	},
	"emberfall": {
		"name": "Emberfall", "risk": 2, "souls": 0.20,
		"rule": "Hazards fire 25% more often and deal +30% damage.",
		"effects": {"hazard_interval": 0.80, "hazard_damage": 1.30},
		"boon_tier": 2,
	},
	"boss_due": {
		"name": "Boss's Due", "risk": 2, "souls": 0.40,
		"rule": "Boss HP +35%; boss cooldowns -20%.",
		"effects": {"boss_hp": 1.35, "boss_cooldown": 0.80, "boss_souls": 1.40},
		"boon_tier": 2,
	},
	"swarm": {
		"name": "Swarm", "risk": 2, "souls": 0.15,
		"rule": "Spawn count +20%; enemy cap -10.",
		"effects": {"spawn_count": 1.20, "enemy_cap_add": -10, "xp_gain": 1.15},
		"boon_tier": 2,
	},
	"famine": {
		"name": "Famine", "risk": 3, "souls": 0.30,
		"rule": "XP -25%; chest chance -50%. Next Gate pays a Rare card.",
		"effects": {"xp_gain": 0.75, "chest_chance": 0.50},
		"boon_tier": 3, "guaranteed_rare": true,
	},
	"golden_hunt": {
		"name": "Golden Hunt", "risk": 2, "souls": 0.10,
		"rule": "Golden chance x4; Golden escape time -40%.",
		"effects": {"golden_chance": 4.0, "golden_escape": 0.60, "golden_souls_add": 100.0},
		"boon_tier": 2,
	},
	"blood_debt": {
		"name": "Blood Debt", "risk": 3, "souls": 0.25,
		"rule": "Max HP -25%; damage +15%.",
		"effects": {"max_hp": 0.75, "damage": 1.15},
		"boon_tier": 3, "gate_revives": 1,
	},
}

## v2.5 CURSED CONTRACTS - Endless opt-in curses offered at Gates from wave 50.
## One active per run; taking a new one replaces the old. Depth rises every 10
## waves (50 = depth 1, 60 = depth 2, 70+ = depth 3, capped). Each depth has an
## explicit row so the numbers are readable and bounded.
const CURSED_DEPTH_START := 50
const CURSED_DEPTH_STEP := 10
const CURSED_MAX_DEPTH := 3

const CURSED_CONTRACTS := {
	"blood_price": {
		"name": "Blood Price", "risk": 2,
		"effects": [
			{"enemy_damage": 1.20}, {"enemy_damage": 1.30}, {"enemy_damage": 1.40},
		],
		"souls": [0.25, 0.40, 0.55],
		"rules": [
			"Enemy damage +20%; Cursed Souls +25%.",
			"Enemy damage +30%; Cursed Souls +40%.",
			"Enemy damage +40%; Cursed Souls +55%.",
		],
	},
	"iron_veil": {
		"name": "Iron Veil", "risk": 2,
		"effects": [
			{"enemy_hp": 1.25}, {"enemy_hp": 1.40}, {"enemy_hp": 1.55},
		],
		"souls": [0.20, 0.35, 0.50],
		"rules": [
			"Enemy HP +25%; Cursed Souls +20%.",
			"Enemy HP +40%; Cursed Souls +35%.",
			"Enemy HP +55%; Cursed Souls +50%.",
		],
	},
	"swarmfall": {
		"name": "Swarmfall", "risk": 2,
		"effects": [
			{"spawn_count": 1.25}, {"spawn_count": 1.40}, {"spawn_count": 1.55},
		],
		"souls": [0.20, 0.35, 0.50],
		"rules": [
			"Spawn count +25%; Cursed Souls +20%.",
			"Spawn count +40%; Cursed Souls +35%.",
			"Spawn count +55%; Cursed Souls +50%.",
		],
	},
	"hunger": {
		"name": "Hunger", "risk": 2,
		"effects": [
			{"healing": 0.70}, {"healing": 0.55}, {"healing": 0.40},
		],
		"souls": [0.25, 0.40, 0.55],
		"rules": [
			"Healing -30%; Cursed Souls +25%.",
			"Healing -45%; Cursed Souls +40%.",
			"Healing -60%; Cursed Souls +55%.",
		],
	},
	"ember_storm": {
		"name": "Ember Storm", "risk": 3,
		"effects": [
			{"hazard_interval": 0.80, "hazard_damage": 1.20},
			{"hazard_interval": 0.70, "hazard_damage": 1.30},
			{"hazard_interval": 0.60, "hazard_damage": 1.40},
		],
		"souls": [0.20, 0.35, 0.50],
		"rules": [
			"Hazards fire 25% more often, +20% damage; Cursed Souls +20%.",
			"Hazards fire 43% more often, +30% damage; Cursed Souls +35%.",
			"Hazards fire 67% more often, +40% damage; Cursed Souls +50%.",
		],
	},
}

const THREATS := [
	{"name": "Descent", "desc": "The run as it was.", "effects": {}, "souls": 0.0},
	{"name": "Chill", "desc": "Enemy HP +10%.", "effects": {"enemy_hp": 1.10}, "souls": 0.12},
	{"name": "Pressure", "desc": "Enemy damage +10%.", "effects": {"enemy_damage": 1.10}, "souls": 0.24},
	{"name": "Pack", "desc": "Elite chance +5%.", "effects": {"elite_chance_bonus": 0.05}, "souls": 0.36},
	{"name": "Rush", "desc": "Enemy speed +6%.", "effects": {"enemy_speed": 1.06}, "souls": 0.48},
	{"name": "Bell March", "desc": "Boss HP +20%.", "effects": {"boss_hp": 1.20}, "souls": 0.60, "title": "bell_march"},
	{"name": "Ember Wind", "desc": "Hazards fire 15% more often.", "effects": {"hazard_interval": 0.85}, "souls": 0.72},
	{"name": "Hunger", "desc": "Healing -20%.", "effects": {"healing": 0.80}, "souls": 0.84},
	{"name": "Black Snow", "desc": "Enemy HP +15%, damage +10%.", "effects": {"enemy_hp": 1.15, "enemy_damage": 1.10}, "souls": 0.96, "achievement": "threat_six"},
	{"name": "Siege", "desc": "Spawn interval -10%.", "effects": {"spawn_interval": 0.90}, "souls": 1.08},
	{"name": "Nightfall", "desc": "Boss cooldowns -20%, enemy speed +10%.", "effects": {"boss_cooldown": 0.80, "enemy_speed": 1.10}, "souls": 1.20, "title": "nightfall"},
]

const BOONS := {
	0: [
		{"id": "souls_25", "name": "+25 Souls", "kind": "souls", "value": 25},
		{"id": "heal_20", "name": "Heal 20%", "kind": "heal", "value": 0.20},
	],
	1: [
		{"id": "souls_50", "name": "+50 Souls", "kind": "souls", "value": 50},
		{"id": "heal_35", "name": "Heal 35%", "kind": "heal", "value": 0.35},
		{"id": "max_hp_10", "name": "+10 Max HP", "kind": "max_hp", "value": 10},
	],
	2: [
		{"id": "reroll_1", "name": "+1 Reroll", "kind": "reroll", "value": 1},
		{"id": "banish_1", "name": "+1 Banish", "kind": "banish", "value": 1},
		{"id": "card_common", "name": "Free Common Card", "kind": "card", "value": 0},
	],
	3: [
		{"id": "revive_1", "name": "+1 Second Wind", "kind": "revive", "value": 1},
		{"id": "shield_full", "name": "Full Shield", "kind": "shield", "value": 1.0},
		# v1.9.1: Rare is rarity index 2 (Balance.RARITY_NAMES). This was 3, which
		# is Epic, so the "Free Rare Card" Boon silently paid an Epic card - and
		# the promised Rare from Famine's `rare_gate_pending` did the same.
		{"id": "card_rare", "name": "Free Rare Card", "kind": "card", "value": 2},
	],
}

const GATE_BIOMES := ["bone_orchard", "the_hive"]
const NORMAL_BIOMES := ["frostline", "ash_yard"]

func act_for_wave(wave: int) -> int:
	return clampi((maxi(1, wave) - 1) / ACT_WAVES + 1, 1, 999)

func first_wave_of_act(act: int) -> int:
	return (maxi(1, act) - 1) * ACT_WAVES + 1

func is_act_boss_wave(wave: int) -> bool:
	return wave > 0 and wave % ACT_WAVES == 0

func contract(id: String) -> Dictionary:
	return CONTRACTS.get(id, {})

## v2.5 Cursed Contracts: offered at Gates on waves 50, 60, 70, ... (never on
## the Descent's own waves 1-40). Depth is derived from the wave and capped.
func is_cursed_gate_wave(wave: int) -> bool:
	return wave >= CURSED_DEPTH_START and wave % CURSED_DEPTH_STEP == 0

func cursed_depth_for_wave(wave: int) -> int:
	if wave < CURSED_DEPTH_START:
		return 0
	return clampi((wave - CURSED_DEPTH_START) / CURSED_DEPTH_STEP + 1, 1, CURSED_MAX_DEPTH)

func cursed_ids() -> Array:
	return CURSED_CONTRACTS.keys()

func cursed_contract(id: String, depth: int = 1) -> Dictionary:
	var def: Dictionary = CURSED_CONTRACTS.get(id, {})
	if def.is_empty():
		return {}
	var d := clampi(depth, 1, CURSED_MAX_DEPTH)
	var effects: Array = def.get("effects", [])
	var souls: Array = def.get("souls", [])
	var rules: Array = def.get("rules", [])
	return {
		"id": id,
		"name": String(def.get("name", id)),
		"risk": int(def.get("risk", 2)),
		"depth": d,
		"effects": (effects[d - 1] as Dictionary).duplicate(true) if d - 1 < effects.size() else {},
		"souls": float(souls[d - 1]) if d - 1 < souls.size() else 0.0,
		"rule": String(rules[d - 1]) if d - 1 < rules.size() else "",
	}

## Roll the Cursed Contract offered at a Gate on `wave`. Returns {} when the
## wave is not a Cursed Gate. The active curse is excluded from the pool so a
## new offer always changes the bargain; if every other curse has been seen
## the active one may come back.
func cursed_offer(wave: int, active_id: String, rng: RandomNumberGenerator) -> Dictionary:
	if not is_cursed_gate_wave(wave):
		return {}
	var depth := cursed_depth_for_wave(wave)
	var pool: Array = []
	for id in CURSED_CONTRACTS:
		if String(id) != active_id:
			pool.append(id)
	if pool.is_empty():
		pool = CURSED_CONTRACTS.keys()
	var pick := String(pool[rng.randi_range(0, pool.size() - 1)]) if rng != null else String(pool[randi() % pool.size()])
	var offer := cursed_contract(pick, depth)
	offer["wave"] = wave
	offer["replaces"] = active_id
	return offer

func threat(tier: int) -> Dictionary:
	return THREATS[clampi(tier, 0, THREATS.size() - 1)]

func gate_biomes(current: String, event_active = false) -> Array:
	var out: Array = []
	for id in GATE_BIOMES:
		out.append(id)
	for id in NORMAL_BIOMES:
		if id != current:
			out.append(id)
	var sid := ""
	if typeof(event_active) == TYPE_STRING:
		sid = String(event_active)
	elif bool(event_active):
		sid = Seasonal.active_id()
		if sid.is_empty():
			sid = Seasonal.WINTERFEST
	if not sid.is_empty():
		var event_biome := Seasonal.biome(sid)
		if not event_biome.is_empty() and current != event_biome:
			out.append(event_biome)
	for i in range(out.size() - 1, 0, -1):
		if String(out[i]) == current:
			out.remove_at(i)
	return out

func contract_ids_for_risk(min_risk: int, max_risk: int, used: Array) -> Array:
	var out: Array = []
	for id in CONTRACTS:
		var c: Dictionary = CONTRACTS[id]
		var risk := int(c.risk)
		if risk < min_risk or risk > max_risk:
			continue
		if id in used:
			continue
		out.append(id)
	return out

func boon_for_tier(tier: int, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = BOONS.get(clampi(tier, 0, 3), BOONS[0])
	return (pool[rng.randi_range(0, pool.size() - 1)] as Dictionary).duplicate(true)

## v1.9.1: card Boons name a rarity for display, and the card Boon carries the
## index in Balance.RARITY_NAMES. Nothing else may re-derive it.
func rarity_for_boon(boon: Dictionary) -> int:
	if String(boon.get("kind", "")) != "card":
		return -1
	return clampi(int(boon.get("value", 0)), 0, Balance.RARITY_NAMES.size() - 1)

func boon_name_for_rarity(rarity: int) -> String:
	var r := clampi(rarity, 0, Balance.RARITY_NAMES.size() - 1)
	return "Free %s Card" % String(Balance.RARITY_NAMES[r])
