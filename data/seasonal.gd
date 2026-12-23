extends Node
## SEASONAL - data-driven registry of limited-time events.
##
## Each season is one dictionary in SEASONS: its local-time window, palette,
## biome, bosses, cards, rewards, Codex tab and optional event-scoped rule.
## Adding a third event is a data pack here plus its content rows (biome,
## bosses, cards, art) - never a code fork. One season is active at a time;
## outside its window the content stays in the data but is hidden from drafts,
## biome rolls, boss rotations, Gates and the hub.
##
## Command-line overrides exist for captures and testing:
##   godot --path . -- --event              force Winterfest live
##   godot --path . -- --event=blood_moon   force one season live
##   godot --path . -- --no-event           force every season offline
##   godot --path . -- --date 2026-10-15    test clock (local date)

signal event_state_changed

const WINTERFEST := "winterfest"
const BLOOD_MOON := "blood_moon"
## Legacy alias: Winterfest's id. New code should use active_id().
const EVENT_ID := WINTERFEST
const EVENT_NAME := "Winterfest"

const SEASON_ORDER := ["winterfest", "blood_moon"]

## Shared save-block shape. Every season owns one block (winterfest /
## blood_moon) with these keys; old saves backfill the missing ones on load.
const BLOCK_DEFAULTS := {
	"runs": 0,
	"gifts": 0,
	"bosses": [],
	"collection_claimed": false,
	"cards": [],
	"entered": false,
	"best_wave": 0,
	"best_act": 0,
	"best_souls": 0,
	"best_cleared": false,
	"biome_best_wave": 0,
	"track_paid": [],
	"track_claimed": false,
	"badge": false,
	"title": false,
}

const SEASONS := {
	"winterfest": {
		"id": "winterfest",
		"name": "Winterfest",
		"title_format": "WINTERFEST %d",
		"start_month": 12, "start_day": 1,
		"end_month": 1, "end_day": 6,
		"date_range": "DEC 1 - JAN 6",
		"returns": "RETURNS DECEMBER 1",
		"short_returns": "RETURNS DEC 1",
		"save_key": "winterfest",
		"legacy_cards": true,
		"biome": "frostfall",
		"biome_short": "FROSTFALL",
		"bosses": ["krampus", "frost_king"],
		"boss_acts": ["krampus", "frost_king", "bellkeeper", "hollow_sun"],
		"cards": [
			"xmas_candy_cane", "xmas_snowball", "xmas_jingle_bells",
			"xmas_gift", "xmas_frostbite", "xmas_spirit",
		],
		"codex_tab": "WINTERFEST",
		"icon": "snow",
		"hud_tag": "WINTERFEST",
		"hud_color": "#94c8eb",
		"footer": "HAPPY WINTERFEST",
		"hats": true,
		"player_cosmetic": "santa",
		"collection_target": 3,
		"collection_reward": 120.0,
		"boss_reward": 80.0,
		"gift_souls": 25.0,
		"gift_souls_per_wave": 2.0,
		"gift_offer_title": "WINTER GIFT",
		"gift_label": "Winter gifts",
		"gift_notification": "Winter gift opened! Bonus Souls!",
		"card_notification": "WINTERFEST CARD: %s",
		"boss_notification": "WINTERFEST BOSS: %s - +80 Souls!",
		"collection_notification": "WINTERFEST COLLECTION: 3 cards found - +120 Souls!",
		"theme": {
			"red": Color("#ff5d73"),
			"green": Color("#4ade80"),
			"ice": Color("#9be7ff"),
			"gold": Color("#ffd166"),
			"snow": Color("#eaf6ff"),
			"deep": Color("#081420"),
		},
		"ambient": {
			"kind": "snow",
			"color": Color(0.92, 0.97, 1.0),
			"glow": Color(0.80, 0.93, 1.0),
			"density": 0.55,
		},
		"rule": {},
		"track": [],
		"badge": "",
		"badge_name": "",
		"title": "",
		"title_name": "",
		"overlay": {
			"kicker": "LIMITED EVENT  /  DEC 1 - JAN 6",
			"accent": Color("#ff7b54"),
			"panel": Color("#0b1219"),
			"border": Color(0.92, 0.46, 0.32, 0.42),
			"top": Color(0.95, 0.42, 0.32, 0.95),
			"top2": Color(0.45, 0.90, 0.62, 0.8),
			"title_color": Color("#ffd8a8"),
			"enter_label": "ENTER FROSTFALL",
			"cta_live": "Every run is a normal run - with snow, gifts and two seasonal bosses.",
			"cta_off": "Come back in December to play the Frostfall event.",
			"footer": "Cards you collect are listed in BUILD CODEX  >  WINTERFEST.",
			"columns": [
				{
					"kicker": "NEW MAP", "title": "FROSTFALL VILLAGE",
					"body": "A snowbound village of frozen pines, gift piles and lantern light. Icefall vents telegraph, then erupt in a freezing ring.",
					"bullets": ["6 LIMITED CARDS", "FESTIVE GIFT CHESTS", "SNOWFALL + SANTA HATS"],
					"accent": Color("#9be7ff"), "icon": "snow",
					"note": "The lake froze mid-wave. The village kept its lights on.",
				},
				{
					"kicker": "NEW BOSSES", "title": "KRAMPUS  +  FROST MONARCH",
					"body": "Krampus slams the ground and calls the whole pack. The Frost Monarch paints crossing ice lanes and fires fan volleys.",
					"bullets": ["2 EVENT BOSSES", "UNIQUE FIELD NOTES", "FIRST KILL  +80 SOULS"],
					"accent": Color("#ff8787"), "icon": "sword",
					"note": "Naughty list. Nice list. Neither one survives the night.",
				},
				{
					"kicker": "LIMITED CARDS", "title": "6 WINTERFEST UPGRADES",
					"body": "Candy Cane Rounds, Snowball Arsenal, Jingle Bell Blades, Gift of Giving, Frostbite Tips and Holiday Spirit.",
					"bullets": ["COLLECT 3  +120 SOULS", "EVENT-ONLY DRAFTS", "RETURNS NEXT DECEMBER"],
					"accent": Color("#ffd166"), "icon": "gift",
					"note": "Six gifts. Two stacks each. One season to use them.",
				},
			],
		},
	},
	"blood_moon": {
		"id": "blood_moon",
		"name": "Blood Moon",
		"title_format": "BLOOD MOON %d",
		"start_month": 10, "start_day": 1,
		"end_month": 10, "end_day": 31,
		"date_range": "OCT 1 - OCT 31",
		"returns": "RETURNS OCTOBER 1",
		"short_returns": "RETURNS OCT 1",
		"save_key": "blood_moon",
		"legacy_cards": false,
		"biome": "crimson_mire",
		"biome_short": "CRIMSON MIRE",
		"bosses": ["sanguine_stag", "mire_sovereign"],
		"boss_acts": ["sanguine_stag", "mire_sovereign", "bellkeeper", "hollow_sun"],
		"cards": [
			"moon_blood_tithe", "moon_crimson_edge", "moon_rot_bloom",
			"moon_grave_tide", "moon_night_hunt", "moon_blessing",
		],
		"codex_tab": "BLOOD MOON",
		"icon": "moon",
		"hud_tag": "BLOOD MOON",
		"hud_color": "#ff8787",
		"footer": "BEWARE THE BLOOD MOON",
		"hats": false,
		"player_cosmetic": "",
		"collection_target": 3,
		"collection_reward": 120.0,
		"boss_reward": 80.0,
		"gift_souls": 25.0,
		"gift_souls_per_wave": 2.0,
		"gift_offer_title": "BLOOD GIFT",
		"gift_label": "Blood gifts",
		"gift_notification": "Blood gift opened! Bonus Souls!",
		"card_notification": "BLOOD MOON CARD: %s",
		"boss_notification": "BLOOD MOON BOSS: %s - +80 Souls!",
		"collection_notification": "BLOOD MOON COLLECTION: 3 cards found - +120 Souls!",
		"track_notification": "BLOOD MOON TRACK COMPLETE: badge + title + 200 Souls!",
		"track_reward": 200.0,
		"badge": "blood_moon",
		"badge_name": "BLOOD MOON",
		"title": "mirewalker",
		"title_name": "Mirewalker",
		"theme": {
			"red": Color("#ff4d4d"),
			"green": Color("#8ce99a"),
			"ice": Color("#ffb4a2"),
			"gold": Color("#ffd166"),
			"snow": Color("#ffe3e3"),
			"deep": Color("#140808"),
		},
		"ambient": {
			"kind": "embers",
			"color": Color(1.0, 0.45, 0.35),
			"glow": Color(1.0, 0.30, 0.20),
			"density": 0.50,
		},
		"rule": {},
		"track": [
			{"id": "enter", "label": "Enter the Crimson Mire", "kind": "enter", "goal": 1, "souls": 40.0},
			{"id": "stag", "label": "Defeat the Sanguine Stag", "kind": "boss", "boss": "sanguine_stag", "goal": 1, "souls": 60.0},
			{"id": "sovereign", "label": "Defeat the Mire Sovereign", "kind": "boss", "boss": "mire_sovereign", "goal": 1, "souls": 80.0},
			{"id": "act2", "label": "Clear Act II in the Crimson Mire", "kind": "biome_wave", "goal": 21, "souls": 100.0},
			{"id": "cards3", "label": "Collect 3 Blood Moon cards", "kind": "cards", "goal": 3, "souls": 120.0},
			{"id": "gifts3", "label": "Open 3 Blood gifts", "kind": "gifts", "goal": 3, "souls": 60.0},
		],
		"overlay": {
			"kicker": "LIMITED EVENT  /  OCT 1 - OCT 31",
			"accent": Color("#e03131"),
			"panel": Color("#160b0b"),
			"border": Color(0.85, 0.30, 0.30, 0.42),
			"top": Color(0.95, 0.30, 0.30, 0.95),
			"top2": Color(0.95, 0.65, 0.35, 0.8),
			"title_color": Color("#ffd0c0"),
			"enter_label": "ENTER CRIMSON MIRE",
			"cta_live": "Every run is a normal run - with embers, blood gifts and two seasonal bosses.",
			"cta_off": "Come back in October to play the Crimson Mire event.",
			"footer": "Cards you collect are listed in BUILD CODEX  >  BLOOD MOON.",
			"columns": [
				{
					"kicker": "NEW MAP", "title": "CRIMSON MIRE",
					"body": "A drowned orchard of bone-white trees and red water. Bone rings telegraph, then sweep outward in a widening band.",
					"bullets": ["6 LIMITED CARDS", "BLOOD GIFT CHESTS", "EMBER DRIFT + RED MOON"],
					"accent": Color("#ff8787"), "icon": "moon",
					"note": "The moon came up red. The orchard answered.",
				},
				{
					"kicker": "NEW BOSSES", "title": "SANGUINE STAG  +  MIRE SOVEREIGN",
					"body": "The Stag charges down a telegraphed lane and calls a pack of runners. The Mire Sovereign paints blood rings and fires a fan volley.",
					"bullets": ["2 EVENT BOSSES", "UNIQUE FIELD NOTES", "FIRST KILL  +80 SOULS"],
					"accent": Color("#ff6b6b"), "icon": "sword",
					"note": "Antlers in the mist. A crown under the water.",
				},
				{
					"kicker": "LIMITED CARDS", "title": "6 BLOOD MOON UPGRADES",
					"body": "Blood Tithe, Crimson Edge, Rot Bloom, Grave Tide, Night Hunt and Blood Moon Blessing.",
					"bullets": ["COLLECT 3  +120 SOULS", "EVENT-ONLY DRAFTS", "RETURNS NEXT OCTOBER"],
					"accent": Color("#ffd166"), "icon": "gift",
					"note": "Six curses. Two stacks each. One red month to use them.",
				},
			],
		},
	},
}

var _force_on := ""
var _force_off := false
var _force_date := ""
var _active_id := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		var arg := String(args[i])
		if arg == "--event":
			_force_on = WINTERFEST
		elif arg.begins_with("--event="):
			_force_on = arg.substr(8)
		elif arg == "--no-event":
			_force_off = true
		elif arg == "--date" and i + 1 < args.size():
			_force_date = String(args[i + 1])
		elif arg.begins_with("--date="):
			_force_date = arg.substr(7)
	refresh()

## Test-only clock. Gameplay never calls this; the real seasonal window still
## comes from the system clock.
func _date_dict() -> Dictionary:
	if not _force_date.is_empty():
		var parts := _force_date.split("-")
		if parts.size() == 3 and parts[0].is_valid_int() and parts[1].is_valid_int() and parts[2].is_valid_int():
			return {"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2]), "hour": 0, "minute": 0, "second": 0}
	return Time.get_datetime_dict_from_system()

func refresh() -> void:
	var was := _active_id
	_active_id = _compute_active_id()
	if was != _active_id:
		event_state_changed.emit()

func _compute_active_id() -> String:
	if _force_off:
		return ""
	if not _force_on.is_empty():
		return _force_on if SEASONS.has(_force_on) else ""
	var d := _date_dict()
	for id in SEASON_ORDER:
		if is_window_open(String(id), d):
			return String(id)
	return ""

## True when the date falls inside the season's local-time window. Windows may
## wrap the new year (Dec 1 - Jan 6) or sit inside one month (Oct 1 - Oct 31).
func is_window_open(id: String, d: Dictionary) -> bool:
	var s: Dictionary = SEASONS.get(id, {})
	if s.is_empty():
		return false
	var sm := int(s.start_month)
	var sd := int(s.start_day)
	var em := int(s.end_month)
	var ed := int(s.end_day)
	var m := int(d.get("month", 0))
	var day := int(d.get("day", 0))
	if sm <= em:
		return (m == sm and day >= sd) or (m > sm and m < em) or (m == em and day <= ed)
	return (m == sm and day >= sd) or m > sm or m < em or (m == em and day <= ed)

# ---------------------------------------------------------------------------
# RESOLVER
# ---------------------------------------------------------------------------
func active_id() -> String:
	return _active_id

func is_active() -> bool:
	return not _active_id.is_empty()

func active() -> Dictionary:
	return SEASONS.get(_active_id, {})

func season(id: String) -> Dictionary:
	return SEASONS.get(id, {})

func season_ids() -> Array:
	return SEASON_ORDER.duplicate()

func has(id: String) -> bool:
	return SEASONS.has(id)

## The season the hub and lobby feature: the live one, or the next to open.
func featured_id() -> String:
	if not _active_id.is_empty():
		return _active_id
	return next_id()

func featured() -> Dictionary:
	return SEASONS.get(featured_id(), {})

func next_id() -> String:
	var d := _date_dict()
	var best := ""
	var best_days := 1.0e9
	for id in SEASON_ORDER:
		var days := _days_until_start(String(id), d)
		if days < best_days:
			best_days = days
			best = String(id)
	return best

func _days_until_start(id: String, d: Dictionary) -> float:
	var s: Dictionary = SEASONS.get(id, {})
	if s.is_empty():
		return 1.0e9
	var year := int(d.get("year", 2026))
	var now := Time.get_unix_time_from_datetime_dict(d)
	var start := Time.get_unix_time_from_datetime_dict({
		"year": year, "month": int(s.start_month), "day": int(s.start_day),
		"hour": 0, "minute": 0, "second": 0,
	})
	if start <= now:
		start = Time.get_unix_time_from_datetime_dict({
			"year": year + 1, "month": int(s.start_month), "day": int(s.start_day),
			"hour": 0, "minute": 0, "second": 0,
		})
	return (start - now) / 86400.0

func _resolve(id: String) -> String:
	if not id.is_empty():
		return id if SEASONS.has(id) else ""
	if not _active_id.is_empty():
		return _active_id
	return featured_id()

## December belongs to the current year; the first days of January close out
## the previous year's season. A same-year window (October) names next year
## once this year's window has closed.
func season_year(id: String = "") -> int:
	var sid := _resolve(id)
	var s: Dictionary = SEASONS.get(sid, {})
	var d := _date_dict()
	var year := int(d.year)
	if s.is_empty():
		return year
	var m := int(d.month)
	var day := int(d.day)
	var sm := int(s.start_month)
	var em := int(s.end_month)
	if em < sm:
		if m == em and day <= int(s.end_day):
			return year - 1
		return year
	if m > em or (m == em and day > int(s.end_day)):
		return year + 1
	return year

func event_title(id: String = "") -> String:
	var sid := _resolve(id)
	var s: Dictionary = SEASONS.get(sid, {})
	if s.is_empty():
		return ""
	return String(s.title_format) % season_year(sid)

func _days_in_month(year: int, month: int) -> int:
	match month:
		1, 3, 5, 7, 8, 10, 12:
			return 31
		4, 6, 9, 11:
			return 30
		2:
			return 29 if (year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)) else 28
	return 30

func days_left(id: String = "") -> int:
	var sid := _resolve(id)
	if sid.is_empty() or sid != _active_id:
		return 0
	var s: Dictionary = SEASONS[sid]
	var d := _date_dict()
	var year := int(d.year)
	var end_year := year
	if int(s.end_month) < int(s.start_month) and int(d.month) >= int(s.start_month):
		end_year = year + 1
	# The window closes at midnight after its last day; roll month/year over
	# when the last day is the end of a month (Oct 31 -> Nov 1, Dec 31 -> Jan 1).
	var end_month := int(s.end_month)
	var end_day := int(s.end_day) + 1
	if end_day > _days_in_month(end_year, end_month):
		end_day = 1
		end_month += 1
		if end_month > 12:
			end_month = 1
			end_year += 1
	var now := Time.get_unix_time_from_datetime_dict(d)
	var end := Time.get_unix_time_from_datetime_dict({
		"year": end_year, "month": end_month, "day": end_day,
		"hour": 0, "minute": 0, "second": 0,
	})
	return maxi(0, int(ceil((end - now) / 86400.0)))

func countdown_text(id: String = "") -> String:
	var sid := _resolve(id)
	var s: Dictionary = SEASONS.get(sid, {})
	if s.is_empty():
		return ""
	if sid != _active_id:
		return String(s.returns)
	var left := days_left(sid)
	if left <= 0:
		return "LAST DAY"
	return "%d DAY%s LEFT" % [left, "" if left == 1 else "S"]

func date_range_text(id: String = "") -> String:
	return String(SEASONS.get(_resolve(id), {}).get("date_range", ""))

func returns_text(id: String = "") -> String:
	return String(SEASONS.get(_resolve(id), {}).get("returns", ""))

func short_returns_text(id: String = "") -> String:
	return String(SEASONS.get(_resolve(id), {}).get("short_returns", ""))

func theme(id: String = "") -> Dictionary:
	return SEASONS.get(_resolve(id), {}).get("theme", {})

func ambient(id: String = "") -> Dictionary:
	return SEASONS.get(_resolve(id), {}).get("ambient", {})

func biome(id: String = "") -> String:
	return String(SEASONS.get(_resolve(id), {}).get("biome", ""))

func event_biome_id(id: String = "") -> String:
	return biome(id)

func biome_short(id: String = "") -> String:
	return String(SEASONS.get(_resolve(id), {}).get("biome_short", ""))

func bosses(id: String = "") -> Array:
	return SEASONS.get(_resolve(id), {}).get("bosses", [])

func boss_acts(id: String = "") -> Array:
	return SEASONS.get(_resolve(id), {}).get("boss_acts", [])

func cards(id: String = "") -> Array:
	return SEASONS.get(_resolve(id), {}).get("cards", [])

func codex_tab(id: String = "") -> String:
	return String(SEASONS.get(_resolve(id), {}).get("codex_tab", ""))

func codex_tabs() -> Array:
	var out: Array = []
	for id in SEASON_ORDER:
		out.append(codex_tab(String(id)))
	return out

func rule(id: String = "") -> Dictionary:
	return SEASONS.get(_resolve(id), {}).get("rule", {})

func track(id: String = "") -> Array:
	return SEASONS.get(_resolve(id), {}).get("track", [])

func is_event_biome(biome_id: String) -> bool:
	var ev := String(Balance.BIOMES.get(biome_id, {}).get("event", ""))
	return not ev.is_empty() and ev == _active_id

func is_active_biome(biome_id: String) -> bool:
	return is_event_biome(biome_id)

# ---------------------------------------------------------------------------
# SAVE BLOCKS
# ---------------------------------------------------------------------------
func save_key(id: String) -> String:
	return String(SEASONS.get(id, {}).get("save_key", id))

func block_defaults(id: String) -> Dictionary:
	var out: Dictionary = BLOCK_DEFAULTS.duplicate(true)
	if not SEASONS.has(id):
		return out
	return out

## The season's save block with defaults merged in. Never writes: callers that
## change it write it back through save_block().
func block(id: String) -> Dictionary:
	if not SEASONS.has(id):
		return {}
	var raw = SaveManager.data.get(save_key(id), {})
	var out: Dictionary = block_defaults(id)
	if typeof(raw) == TYPE_DICTIONARY:
		for k in raw:
			out[k] = raw[k]
	return out

func save_block(id: String, value: Dictionary) -> void:
	if not SEASONS.has(id):
		return
	SaveManager.data[save_key(id)] = value

func cards_found(id: String) -> Array:
	var s: Dictionary = SEASONS.get(id, {})
	if s.is_empty():
		return []
	if bool(s.get("legacy_cards", false)):
		var legacy = SaveManager.data.get("event_cards_found", [])
		return legacy if typeof(legacy) == TYPE_ARRAY else []
	var found = block(id).get("cards", [])
	return found if typeof(found) == TYPE_ARRAY else []

func add_card_found(id: String, card_id: String) -> bool:
	if not SEASONS.has(id):
		return false
	var found := cards_found(id)
	if card_id in found:
		return false
	if bool(SEASONS[id].get("legacy_cards", false)):
		var list: Array = found.duplicate()
		list.append(card_id)
		SaveManager.data["event_cards_found"] = list
	else:
		var b := block(id)
		var list: Array = (b.get("cards", []) as Array).duplicate()
		list.append(card_id)
		b["cards"] = list
		save_block(id, b)
	return true

func bosses_defeated(id: String) -> Array:
	var bosses = block(id).get("bosses", [])
	return bosses if typeof(bosses) == TYPE_ARRAY else []

func collection_claimed(id: String) -> bool:
	return bool(block(id).get("collection_claimed", false))

func claim_collection(id: String) -> void:
	var b := block(id)
	b["collection_claimed"] = true
	save_block(id, b)

func record_run(id: String) -> void:
	var b := block(id)
	b["runs"] = int(b.get("runs", 0)) + 1
	save_block(id, b)

func record_gift(id: String) -> void:
	var b := block(id)
	b["gifts"] = int(b.get("gifts", 0)) + 1
	save_block(id, b)

func record_boss(id: String, type_id: String) -> bool:
	var b := block(id)
	var bosses: Array = (b.get("bosses", []) as Array).duplicate()
	var first := not (type_id in bosses)
	if first:
		bosses.append(type_id)
		b["bosses"] = bosses
		save_block(id, b)
	return first

func mark_entered(id: String) -> void:
	var b := block(id)
	if not bool(b.get("entered", false)):
		b["entered"] = true
		save_block(id, b)

func record_best_wave(id: String, wave: int, in_biome: bool = false) -> void:
	var b := block(id)
	var changed := false
	if wave > int(b.get("best_wave", 0)):
		b["best_wave"] = wave
		changed = true
	if in_biome and wave > int(b.get("biome_best_wave", 0)):
		b["biome_best_wave"] = wave
		changed = true
	if changed:
		save_block(id, b)

func record_best_run(id: String, results: Dictionary) -> void:
	var b := block(id)
	b["best_wave"] = maxi(int(b.get("best_wave", 0)), int(results.get("wave", 1)))
	b["best_act"] = maxi(int(b.get("best_act", 0)), int(results.get("act", 1)))
	b["best_souls"] = maxi(int(b.get("best_souls", 0)), int(results.get("total", 0)))
	b["best_cleared"] = bool(b.get("best_cleared", false)) or bool(results.get("cleared", false))
	save_block(id, b)

func best_run(id: String) -> Dictionary:
	var b := block(id)
	return {
		"wave": int(b.get("best_wave", 0)),
		"act": int(b.get("best_act", 0)),
		"souls": int(b.get("best_souls", 0)),
		"cleared": bool(b.get("best_cleared", false)),
	}

func codex_progress(id: String) -> Dictionary:
	var total := cards(id).size()
	var found := cards_found(id).size()
	return {"found": found, "total": total, "complete": total > 0 and found >= total}

func codex_complete(id: String) -> bool:
	return bool(codex_progress(id).get("complete", false))

# ---------------------------------------------------------------------------
# EVENT TRACK - derived from the season block, so old saves backfill and no
# separate progress counter can drift. Steps pay once (track_paid) and the
# whole track pays the badge + title once (track_claimed).
# ---------------------------------------------------------------------------
func track_step(id: String, step_id: String) -> Dictionary:
	for step in track(id):
		if String(step.get("id", "")) == step_id:
			return step
	return {}

func track_value(id: String, step: Dictionary) -> int:
	var b := block(id)
	match String(step.get("kind", "")):
		"enter":
			return 1 if bool(b.get("entered", false)) else 0
		"boss":
			return 1 if String(step.get("boss", "")) in (b.get("bosses", []) as Array) else 0
		"wave":
			return int(b.get("best_wave", 0))
		"biome_wave":
			return int(b.get("biome_best_wave", 0))
		"act":
			return int(b.get("best_act", 0))
		"cards":
			return cards_found(id).size()
		"gifts":
			return int(b.get("gifts", 0))
		"runs":
			return int(b.get("runs", 0))
	return 0

func track_step_done(id: String, step: Dictionary) -> bool:
	return track_value(id, step) >= int(step.get("goal", 1))

func track_progress(id: String) -> Dictionary:
	var steps := track(id)
	var done := 0
	for step in steps:
		if track_step_done(id, step):
			done += 1
	return {"done": done, "total": steps.size(), "complete": steps.size() > 0 and done >= steps.size()}

## Recompute the track from the block. Returns the steps that just completed
## (not yet paid) and whether the whole track is complete.
func sync_track(id: String) -> Dictionary:
	var steps := track(id)
	var out := {"new_steps": [], "complete": false, "just_completed": false}
	if steps.is_empty():
		return out
	var b := block(id)
	var paid = b.get("track_paid", [])
	if typeof(paid) != TYPE_ARRAY:
		paid = []
	var paid_now: Array = paid.duplicate()
	var all_done := true
	for step in steps:
		var sid := String(step.get("id", ""))
		var done := track_step_done(id, step)
		if not done:
			all_done = false
		if done and not (sid in paid_now):
			paid_now.append(sid)
			out.new_steps.append(step)
	if paid_now.size() != paid.size():
		b["track_paid"] = paid_now
		save_block(id, b)
	out.complete = all_done
	out.just_completed = all_done and not bool(b.get("track_claimed", false))
	return out

func track_claimed(id: String) -> bool:
	return bool(block(id).get("track_claimed", false))

func claim_track(id: String) -> bool:
	var s: Dictionary = SEASONS.get(id, {})
	if s.is_empty():
		return false
	var b := block(id)
	if bool(b.get("track_claimed", false)):
		return false
	b["track_claimed"] = true
	if not String(s.get("badge", "")).is_empty():
		b["badge"] = true
	if not String(s.get("title", "")).is_empty():
		b["title"] = true
	save_block(id, b)
	return true

func badge_earned(id: String) -> bool:
	return bool(block(id).get("badge", false))

func title_earned(id: String) -> bool:
	return bool(block(id).get("title", false))

func badge_name(id: String) -> String:
	return String(SEASONS.get(id, {}).get("badge_name", ""))

func title_name(id: String) -> String:
	return String(SEASONS.get(id, {}).get("title_name", ""))

# ---------------------------------------------------------------------------
# TEST HOOKS - the --season harness drives the clock and the force switches
# in-process; gameplay never calls these.
# ---------------------------------------------------------------------------
func set_test_date(date: String) -> void:
	_force_date = date
	refresh()

func set_test_force(mode: String) -> void:
	_force_off = false
	_force_on = ""
	if mode == "off":
		_force_off = true
	elif mode == "on":
		_force_on = WINTERFEST
	elif SEASONS.has(mode):
		_force_on = mode
	refresh()

func clear_test_overrides() -> void:
	_force_on = ""
	_force_off = false
	_force_date = ""
	refresh()
