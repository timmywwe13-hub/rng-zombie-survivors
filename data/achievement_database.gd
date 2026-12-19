extends Node
## ACHIEVEMENT DATABASE - v1.6 milestone list. Every entry is earned by active
## play and is checked from gameplay events, never from a per-frame scan. Goals
## and badges only: no Souls, no stats and no unlocks.

const ACHIEVEMENTS := {
	"elite_25": {
		"name": "ELITE HUNTER", "group": "COMBAT", "desc": "Kill 25 elite zombies across all runs.", "icon": "pierce",
		"color": "#c084fc", "goal": 25,
	},
	"golden_5": {
		"name": "GOLD RUSH", "group": "COMBAT", "desc": "Catch 5 Golden Zombies.", "icon": "soul",
		"color": "#ffd43b", "goal": 5,
	},
	"boss_first": {
		"name": "GIANT FALL", "group": "COMBAT", "desc": "Defeat any boss.", "icon": "skull",
		"color": "#f87171", "goal": 1,
	},
	"alpha_down": {
		"name": "BRUTE FORCE", "group": "COMBAT", "desc": "Defeat the Alpha Brute.", "icon": "damage",
		"color": "#e8590c", "goal": 1, "boss": "boss",
	},
	"warden_down": {
		"name": "SIEGEBREAKER", "group": "COMBAT", "desc": "Defeat the Siege Warden.", "icon": "shield",
		"color": "#f59e0b", "goal": 1, "boss": "warden",
	},
	"evo_first": {
		"name": "EVOLUTION", "group": "BUILD", "desc": "Take any weapon evolution.", "icon": "star",
		"color": "#ffb86b", "goal": 1,
	},
	"evo_all": {
		"name": "FOUR FORMS", "group": "BUILD", "desc": "Take all four weapon evolutions.", "icon": "star",
		"color": "#ffa94d", "goal": 4,
	},
	"synergy_first": {
		"name": "COMBO", "group": "BUILD", "desc": "Discover any synergy.", "icon": "card",
		"color": "#ffd166", "goal": 1,
	},
	"synergy_all": {
		"name": "PERFECT BUILD", "group": "BUILD", "desc": "Discover all eight synergies.", "icon": "card",
		"color": "#fbbf24", "goal": 8,
	},
	"keystone_first": {
		"name": "FOUNDATION", "group": "BUILD", "desc": "Own any keystone.", "icon": "star",
		"color": "#a5d8ff", "goal": 1,
	},
	"wave_10": {
		"name": "WAVE TEN", "group": "SURVIVAL", "desc": "Reach wave 10.", "icon": "danger",
		"color": "#ff922b", "goal": 10,
	},
	"wave_20": {
		"name": "WAVE TWENTY", "group": "SURVIVAL", "desc": "Reach wave 20.", "icon": "danger",
		"color": "#f97316", "goal": 20,
	},
	"wave_30": {
		"name": "WAVE THIRTY", "group": "SURVIVAL", "desc": "Reach wave 30.", "icon": "star",
		"color": "#fbbf24", "goal": 30,
	},
	"wave_40": {
		"name": "WAVE FORTY", "group": "SURVIVAL", "desc": "Reach wave 40.", "icon": "star",
		"color": "#f59e0b", "goal": 40,
	},
	"wave_60": {
		"name": "WAVE SIXTY", "group": "SURVIVAL", "desc": "Reach wave 60.", "icon": "star",
		"color": "#ef4444", "goal": 60,
	},
	"bestiary_base": {
		"name": "FIELD GUIDE", "group": "DISCOVERY", "desc": "Discover all 11 base bestiary entries.", "icon": "book",
		"color": "#89c2ff", "goal": 11,
	},
	"event_cards_3": {
		"name": "WINTER CURIOS", "group": "DISCOVERY", "desc": "Collect 3 unique Winterfest cards.", "icon": "book",
		"color": "#9be7ff", "goal": 3,
	},
	"event_cards_6": {
		"name": "FULL COLLECTION", "group": "DISCOVERY", "desc": "Collect every Winterfest card.", "icon": "book",
		"color": "#74c0fc", "goal": 6,
	},
	"event_bosses_both": {
		"name": "SEASON'S END", "group": "DISCOVERY", "desc": "Defeat both Winterfest bosses.", "icon": "skull",
		"color": "#9be7ff", "goal": 2,
	},
	"event_collection": {
		"name": "WINTERFEST COMPLETE", "group": "DISCOVERY", "desc": "Claim the 3-card Winterfest collection reward.", "icon": "chest",
		"color": "#ffd166", "goal": 1,
	},
	# v1.9 Descent milestones.
	"first_gate": {
		"name": "CROSSROADS", "group": "DISCOVERY", "desc": "Choose a Gate route for the first time.", "icon": "book",
		"color": "#89c2ff", "goal": 1,
	},
	"act_three": {
		"name": "DEEP ENOUGH", "group": "SURVIVAL", "desc": "Reach Act III.", "icon": "danger",
		"color": "#b197fc", "goal": 3,
	},
	"descent_cleared": {
		"name": "THE DESCENT", "group": "SURVIVAL", "desc": "Clear Act IV at any Threat.", "icon": "star",
		"color": "#ffd166", "goal": 1,
	},
	"bellbreaker": {
		"name": "BELLBREAKER", "group": "COMBAT", "desc": "Defeat The Bellkeeper.", "icon": "skull",
		"color": "#d4a373", "goal": 1, "boss": "bellkeeper",
	},
	"sunless": {
		"name": "SUNLESS", "group": "COMBAT", "desc": "Defeat The Hollow Sun.", "icon": "skull",
		"color": "#ffd166", "goal": 1, "boss": "hollow_sun",
	},
	"threat_three": {
		"name": "PRESSED", "group": "SURVIVAL", "desc": "Clear Act IV at Threat 3 or higher.", "icon": "danger",
		"color": "#f97316", "goal": 3,
	},
	"threat_six": {
		"name": "BLACK SNOW", "group": "SURVIVAL", "desc": "Clear Act IV at Threat 6 or higher.", "icon": "danger",
		"color": "#e5e7eb", "goal": 6,
	},
	"contract_collector": {
		"name": "FINE PRINT", "group": "DISCOVERY", "desc": "Take 8 different Contracts across runs.", "icon": "card",
		"color": "#ffd8a8", "goal": 8,
	},
	"daily_regular": {
		"name": "CREATURE OF HABIT", "group": "DISCOVERY", "desc": "Play 10 Daily Descents.", "icon": "book",
		"color": "#9be7ff", "goal": 10,
	},
	"bone_orchard": {
		"name": "OSSUARY", "group": "DISCOVERY", "desc": "Clear an Act in the Bone Orchard.", "icon": "book",
		"color": "#e9d8a6", "goal": 1,
	},
}

func get_achievement(id: String) -> Dictionary:
	return ACHIEVEMENTS.get(id, {})

func all_ids() -> Array:
	return ACHIEVEMENTS.keys()

func count() -> int:
	return ACHIEVEMENTS.size()

func group_of(id: String) -> String:
	return String(get_achievement(id).get("group", "COMBAT"))

func groups() -> Array:
	return ["COMBAT", "BUILD", "SURVIVAL", "DISCOVERY"]
