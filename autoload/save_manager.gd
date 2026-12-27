extends Node
## SAVE MANAGER - JSON save in the Godot user data folder.
## Missing, malformed or partially corrupted files fall back to defaults without
## crashing. A .bak copy is kept for the previous successful save.

signal progress_reset
signal save_loaded(is_new: bool)

var data: Dictionary = {}
var last_load_error := ""
var save_file := Balance.SAVE_FILE

const DescentDb := preload("res://data/descent_database.gd")
const LivingGame := preload("res://data/living_game.gd")
const KNOWN_TITLES := ["bellbreaker", "sunless", "bell_march", "nightfall"]

const DEFAULTS := {
	"version": 2,
	"tutorial_seen": false,
	"discovered_synergies": [],
	"discovered_evolutions": [],
	"discovered_enemies": [
		"walker", "runner", "tank", "spitter", "exploder", "boss", "golden",
	],
	"souls": 0.0,
	"rebirth_points": 0,
	"rebirth_count": 0,
	"highest_wave": 1,
	"total_kills": 0,
	"total_bosses": 0,
	"total_golden": 0,
	"total_runs": 0,
	"total_souls_earned": 0.0,
	"life_souls": 0.0,
	"life_best_wave": 1,
	"total_play_seconds": 0.0,
	"event_cards_found": [],
	"achievements": [],
	"selected_pact": "",
	"presets": [{}, {}, {}],
	"active_preset": -1,
	"total_elites": 0,
	"total_chests": 0,
	"bosses_seen": [],
	"keystones_seen": [],
	"pact_runs": 0,
	# v2.5 The Arsenal: deepest Cursed Contract wave taken (0 = never). Additive.
	"cursed_depth": 0,
	"run_history": [],
	"total_chests_opened": 0,
	"winterfest": {
		"runs": 0,
		"gifts": 0,
		"bosses": [],
		"collection_claimed": false,
		# v2.4 season records: additive keys, backfilled on load.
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
	},
	# v2.4 Blood Moon season block. Mirrors the Winterfest block; local only.
	"blood_moon": {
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
	},
	"skill_ranks": {},
	"rebirth_upgrades": {},
	"unlocked": {
		"rebirth": false,
		"speed5": false,
		"auto_pick": false,
	},
	"settings": {
		"music_volume": 0.55,
		"music_track": -1,
		"sfx_volume": 0.85,
		"muted": false,
		"screen_shake": 1.0,
		"damage_numbers": true,
		"fullscreen": false,
		"auto_restart": false,
		"auto_pick": false,
		"low_end_mode": false,
		"auto_pick_priority": [
			"damage_up", "fire_rate_up", "max_hp_up", "extra_projectile", "armor_up",
			"move_speed_up", "hp_regen", "second_wind", "crit_chance_up",
			"crit_damage_up", "pierce_up", "sunder_rounds", "ricochet", "explosive_rounds", "burn",
			"chain_lightning", "lifesteal", "range_up", "bullet_speed_up",
			"magnet_up", "xp_gain_up", "luck_up", "slow_on_hit", "shockwave",
			"orbit_blades", "cluster_payload", "cryo_nova", "inferno_engine",
			"railgun_engine", "storm_engine", "absolute_zero", "carpet_bomb", "breach_volley",
		],
		"show_counters": false,
		# v1.7 access pass: presentation and readability controls.
		"reduced_motion": false,
		"signal_mode": false,
		"ui_scale": 1.0,
		"flourishes": true,
		"audio_preset": "standard",
		"high_contrast": false,
		"ui_sounds": true,
		# v1.7 records pass: lifetime and per-biome tracking, additive only.
		"total_play_seconds": 0,
		"day_streak": 0,
		"last_play_day": "",
		# v2.1 Deep Constellation: skill-tree bulk buy selector. 0 = 1x,
		# 1 = 5x, 2 = Max. 1x on a fresh save so nobody mass-spends by accident.
		"bulk_buy_mode": 0,
	},
	# Online identity + cloud save state. The device key is a random bearer
	# token generated on first use; it is never shown on the leaderboard.
	"online": {
		"device_key": "",
		"name": "",
		"last_backup": 0,
		"last_submit": 0,
	},
	"biome_bests": {},
	"descent": {
		"deepest_act": 0,
		"cleared": false,
		"clears": 0,
		"threat_unlocked": 0,
		"threat_cleared": -1,
		"contracts_seen": [],
		# v2.5: Cursed Contracts seen at Endless Gates (Codex progress).
		"cursed_seen": [],
		"titles": [],
		"bone_orchard_cleared": false,
		"gates_taken": 0,
		"threat_selected": 0,
		"daily": {
			"date": "",
			"seed": 0,
			"attempts": 0,
			"total_attempts": 0,
			"best_wave": 0,
			"best_act": 0,
			"best_souls": 0,
			"best_cleared": false,
			"banked": false,
			"days": 0,
			"last_day": "",
			"build": "",
		},
		# v2.0: local Daily archive. date -> {best_wave,best_act,best_souls,
		# cleared,attempts}. Record-only; nothing here pays Souls.
		"daily_archive": {},
	},
}

func _ready() -> void:
	if "--test-save" in OS.get_cmdline_user_args():
		save_file = "user://rng_zombie_survivors_test_save.json"
	data = _load_or_default()
	call_deferred("_apply_window_settings")
	save_loaded.emit(false)

# ---------------------------------------------------------------------------
func _load_or_default() -> Dictionary:
	var fresh: Dictionary = DEFAULTS.duplicate(true)
	if not FileAccess.file_exists(save_file):
		return fresh
	var parsed := _read_json(save_file)
	if parsed.is_empty():
		_preserve_corrupt(save_file)
		var bak := _read_json(save_file + ".bak")
		if not bak.is_empty():
			last_load_error = "Main save was corrupted. Loaded backup."
			return _normalize(_merge_with_defaults(fresh, bak))
		last_load_error = "Save could not be read. Started a fresh save."
		return fresh
	return _normalize(_merge_with_defaults(fresh, parsed))

# Keep the damaged file instead of silently deleting someone's progress.
func _preserve_corrupt(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".corrupt")

# Repair additive fields on load: exactly three presets, de-duplicated string
# arrays and a known pact id. Unknown keys survive so future versions are safe.
func _normalize(out: Dictionary) -> Dictionary:
	out["version"] = int(DEFAULTS.get("version", 2))
	out["achievements"] = _unique_strings(out.get("achievements", []))
	out["bosses_seen"] = _unique_strings(out.get("bosses_seen", []))
	out["keystones_seen"] = _unique_strings(out.get("keystones_seen", []))
	var presets: Array = []
	var raw: Array = out.get("presets", [])
	for i in 3:
		var slot = raw[i] if i < raw.size() else {}
		presets.append(slot.duplicate(true) if typeof(slot) == TYPE_DICTIONARY else {})
	out["presets"] = presets
	if typeof(out.get("selected_pact", "")) != TYPE_STRING:
		out["selected_pact"] = ""
	out["run_history"] = _sanitize_history(out.get("run_history", []))
	var raw_cursed = out.get("cursed_depth", 0)
	out["cursed_depth"] = maxi(0, int(raw_cursed)) if (typeof(raw_cursed) == TYPE_INT or typeof(raw_cursed) == TYPE_FLOAT) else 0
	out["descent"] = _sanitize_descent(out.get("descent", {}))
	out["online"] = _sanitize_online(out.get("online", {}))
	out["winterfest"] = _sanitize_season_block(out.get("winterfest", {}), DEFAULTS.winterfest)
	out["blood_moon"] = _sanitize_season_block(out.get("blood_moon", {}), DEFAULTS.blood_moon)
	return out

## v2.4 season blocks are additive and untrusted on load: unknown keys survive,
## known keys are coerced back to their default shape, and a malformed block
## falls back to defaults instead of crashing.
func _sanitize_season_block(value, defaults: Dictionary) -> Dictionary:
	var out: Dictionary = defaults.duplicate(true)
	if typeof(value) != TYPE_DICTIONARY:
		return out
	for key in value:
		if not out.has(key):
			out[key] = value[key]
			continue
		var def = out[key]
		var raw = value[key]
		if typeof(def) == TYPE_ARRAY:
			out[key] = _unique_strings(raw)
		elif typeof(def) == TYPE_BOOL:
			out[key] = bool(raw) if typeof(raw) == TYPE_BOOL else def
		elif typeof(def) == TYPE_INT:
			out[key] = maxi(0, int(raw)) if (typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT) else def
		elif typeof(def) == TYPE_STRING:
			out[key] = String(raw) if typeof(raw) == TYPE_STRING else def
		else:
			out[key] = raw
	return out

## Online state is additive and untrusted on load: unknown shapes fall back to
## defaults, a malformed key is dropped (a fresh one is minted on first use) and
## timestamps are non-negative integers.
func _sanitize_online(value) -> Dictionary:
	var out: Dictionary = DEFAULTS.online.duplicate(true)
	if typeof(value) != TYPE_DICTIONARY:
		return out
	var key := String(value.get("device_key", ""))
	if key.length() >= 16 and key.length() <= 128:
		out["device_key"] = key
	out["name"] = String(value.get("name", "")).substr(0, 20)
	out["last_backup"] = maxi(0, int(value.get("last_backup", 0)))
	out["last_submit"] = maxi(0, int(value.get("last_submit", 0)))
	return out

func _sanitize_descent(value) -> Dictionary:
	var d: Dictionary = DEFAULTS.descent.duplicate(true)
	if typeof(value) != TYPE_DICTIONARY:
		return d
	d["deepest_act"] = clampi(int(value.get("deepest_act", 0)), 0, 999)
	d["cleared"] = bool(value.get("cleared", false))
	d["clears"] = maxi(0, int(value.get("clears", 0)))
	d["threat_unlocked"] = clampi(int(value.get("threat_unlocked", 0)), 0, 10)
	d["threat_cleared"] = clampi(int(value.get("threat_cleared", -1)), -1, 10)
	d["contracts_seen"] = _known_strings(value.get("contracts_seen", []), DescentDb.CONTRACTS.keys())
	d["cursed_seen"] = _known_strings(value.get("cursed_seen", []), DescentDb.CURSED_CONTRACTS.keys())
	d["titles"] = _known_strings(value.get("titles", []), KNOWN_TITLES)
	d["bone_orchard_cleared"] = bool(value.get("bone_orchard_cleared", false))
	d["gates_taken"] = maxi(0, int(value.get("gates_taken", 0)))
	d["threat_selected"] = clampi(int(value.get("threat_selected", 0)), 0, int(d.threat_unlocked))
	var daily: Dictionary = d.daily
	var raw = value.get("daily", {})
	if typeof(raw) == TYPE_DICTIONARY:
		daily["date"] = String(raw.get("date", ""))
		daily["seed"] = maxi(0, int(raw.get("seed", 0)))
		daily["attempts"] = maxi(0, int(raw.get("attempts", 0)))
		daily["total_attempts"] = maxi(0, int(raw.get("total_attempts", 0)))
		daily["best_wave"] = maxi(0, int(raw.get("best_wave", 0)))
		daily["best_act"] = maxi(0, int(raw.get("best_act", 0)))
		daily["best_souls"] = maxi(0, int(raw.get("best_souls", 0)))
		daily["best_cleared"] = bool(raw.get("best_cleared", false))
		daily["banked"] = bool(raw.get("banked", false))
		daily["days"] = maxi(0, int(raw.get("days", 0)))
		daily["last_day"] = String(raw.get("last_day", ""))
		daily["build"] = String(raw.get("build", ""))
	d["daily"] = daily
	d["daily_archive"] = _sanitize_archive(d.get("daily_archive", {}))
	return d

## v2.0: the archive is a map of UTC date -> small record. Unknown shapes are
## dropped rather than trusted; a valid key is an 8-digit date.
func _sanitize_archive(value) -> Dictionary:
	var out: Dictionary = {}
	if typeof(value) != TYPE_DICTIONARY:
		return out
	for key in value:
		var d := DailyRun.normalize_date(String(key))
		if d.is_empty():
			continue
		var rec = value[key]
		if typeof(rec) != TYPE_DICTIONARY:
			rec = LivingGame.empty_record()
		out[d] = {
			"best_wave": maxi(0, int((rec as Dictionary).get("best_wave", 0))),
			"best_act": maxi(0, int((rec as Dictionary).get("best_act", 0))),
			"best_souls": maxi(0, int((rec as Dictionary).get("best_souls", 0))),
			"cleared": bool((rec as Dictionary).get("cleared", false)),
			"attempts": maxi(0, int((rec as Dictionary).get("attempts", 0))),
		}
	return out

## The lobby keeps the five most recent finished runs. A damaged or oversized
## history is trimmed rather than trusted: unknown keys are dropped, numbers are
## coerced, and newer entries win.
func _sanitize_history(value) -> Array:
	var out: Array = []
	if typeof(value) != TYPE_ARRAY:
		return out
	for item in value:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var entry := {
			"wave": int(maxf(1.0, float(item.get("wave", 1)))),
			"souls": int(maxf(0.0, float(item.get("souls", 0)))),
			"biome": String(item.get("biome", "")),
			"time": int(maxf(0.0, float(item.get("time", 0)))),
			"level": int(maxf(1.0, float(item.get("level", 1)))),
			"cause": String(item.get("cause", "")),
			"bosses": int(maxf(0.0, float(item.get("bosses", 0)))),
			"stamp": int(item.get("stamp", 0)),
			"act": clampi(int(item.get("act", 1)), 1, 999),
			"threat": clampi(int(item.get("threat", 0)), 0, 10),
			"daily": bool(item.get("daily", false)),
			"contracts": _unique_strings(item.get("contracts", [])),
			"cleared": bool(item.get("cleared", false)),
			"cursed_depth": maxi(0, int(item.get("cursed_depth", 0))),
			"cursed_id": String(item.get("cursed_id", "")) if DescentDb.CURSED_CONTRACTS.has(String(item.get("cursed_id", ""))) else "",
		}
		out.append(entry)
		if out.size() >= 5:
			break
	return out

func _unique_strings(value) -> Array:
	var out: Array = []
	if typeof(value) != TYPE_ARRAY:
		return out
	for item in value:
		if typeof(item) != TYPE_STRING:
			continue
		if item.is_empty() or item in out:
			continue
		out.append(item)
	return out

func _known_strings(value, allowed: Array) -> Array:
	var out := _unique_strings(value)
	out = out.filter(func(id): return id in allowed)
	return out

func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data

func _merge_with_defaults(base: Dictionary, loaded: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for key in loaded:
		if not out.has(key):
			var extra = loaded[key]
			out[key] = extra.duplicate(true) if typeof(extra) == TYPE_DICTIONARY or typeof(extra) == TYPE_ARRAY else extra
			continue
		var default_value = out[key]
		var loaded_value = loaded[key]
		if typeof(default_value) == TYPE_DICTIONARY:
			if typeof(loaded_value) == TYPE_DICTIONARY:
				out[key] = _merge_with_defaults(default_value, loaded_value)
		elif typeof(default_value) == TYPE_ARRAY:
			if typeof(loaded_value) == TYPE_ARRAY:
				out[key] = loaded_value.duplicate(true)
		elif typeof(default_value) == TYPE_BOOL:
			if typeof(loaded_value) == TYPE_BOOL:
				out[key] = loaded_value
		elif typeof(default_value) == TYPE_STRING:
			if typeof(loaded_value) == TYPE_STRING:
				out[key] = loaded_value
		elif typeof(default_value) == TYPE_INT:
			if typeof(loaded_value) == TYPE_INT or typeof(loaded_value) == TYPE_FLOAT:
				out[key] = int(loaded_value)
		elif typeof(default_value) == TYPE_FLOAT:
			if typeof(loaded_value) == TYPE_INT or typeof(loaded_value) == TYPE_FLOAT:
				out[key] = float(loaded_value)
	return out

# ---------------------------------------------------------------------------
func save_game() -> void:
	if data.is_empty():
		return
	_normalize(data)
	if not data.has("settings"):
		data["settings"] = DEFAULTS.settings.duplicate(true)
	if FileAccess.file_exists(save_file):
		DirAccess.copy_absolute(save_file, save_file + ".bak")
	var f := FileAccess.open(save_file, FileAccess.WRITE)
	if f == null:
		last_load_error = "Could not write save file."
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()

# ---------------------------------------------------------------------------
# v2.0 LIVING GAME: save transfer (offline)
# ---------------------------------------------------------------------------
## The save as a checksummed document - plain JSON, or base64-wrapped for pasting
## into a chat window. Both decode to the same document.
func export_text(use_base64: bool = false) -> String:
	return LivingGame.export_text(data, use_base64)

## Validate an imported document WITHOUT touching the live save. Returns
## {ok, reason, preview}. A rejection changes nothing at all.
func preview_import(text: String) -> Dictionary:
	var check := LivingGame.validate_document(LivingGame.decode_document(text))
	if not bool(check.get("ok", false)):
		return {"ok": false, "reason": String(check.get("reason", ""))}
	return {"ok": true, "reason": "", "preview": LivingGame.preview_of(check.get("save", {}))}

## Replace the live save with an imported one. The file on disk is copied to
## .bak by save_game() before it is overwritten, so a replace is recoverable,
## and a rejected import never reaches this point.
func apply_import(text: String) -> Dictionary:
	var check := LivingGame.validate_document(LivingGame.decode_document(text))
	if not bool(check.get("ok", false)):
		return {"ok": false, "reason": String(check.get("reason", ""))}
	# Backfill against the current defaults so an older save loads and new
	# fields appear; unknown keys survive the merge.
	data = _normalize(_merge_with_defaults(DEFAULTS.duplicate(true), check.get("save", {})))
	save_game()
	return {"ok": true, "reason": ""}

func reset_progress() -> void:
	var keep_settings: Dictionary = data.get("settings", DEFAULTS.settings).duplicate(true)
	var keep_tutorial := bool(data.get("tutorial_seen", false))
	data = DEFAULTS.duplicate(true)
	data["settings"] = keep_settings
	data["tutorial_seen"] = keep_tutorial
	save_game()
	progress_reset.emit()

func setting(key: String, fallback = null):
	if not data.has("settings"):
		return fallback
	return data.settings.get(key, fallback)

func set_setting(key: String, value) -> void:
	if not data.has("settings"):
		data["settings"] = DEFAULTS.settings.duplicate(true)
	data.settings[key] = value
	if key == "fullscreen":
		_apply_window_settings()
	save_game()

func _apply_window_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want := bool(setting("fullscreen", false))
	var mode := DisplayServer.window_get_mode()
	if want and mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not want and mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
