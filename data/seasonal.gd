extends Node
## SEASONAL - one small, date-driven gate for limited-time content.
## Winterfest runs December 1 through January 6 (local time) every year.
## Command-line overrides exist for captures and testing:
##   godot --path . -- --event        force the event live
##   godot --path . -- --no-event     force the event offline

signal event_state_changed

const EVENT_ID := "winterfest"
const EVENT_NAME := "Winterfest"
const START_MONTH := 12
const START_DAY := 1
const END_MONTH := 1
const END_DAY := 6

var _force_on := false
var _force_off := false
var _force_date := ""
var _active := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		var arg := String(args[i])
		if arg == "--event":
			_force_on = true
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
	var was := _active
	_active = _compute_active()
	if was != _active:
		event_state_changed.emit()

func _compute_active() -> bool:
	if _force_off:
		return false
	if _force_on:
		return true
	var d := _date_dict()
	var month := int(d.month)
	var day := int(d.day)
	return month == START_MONTH or (month == END_MONTH and day <= END_DAY)

func is_active() -> bool:
	return _active

func event_title() -> String:
	return "WINTERFEST %d" % season_year()

## December belongs to the current year; the first days of January close out
## the previous year's season. Outside the window, name the upcoming season
## instead of showing a stale year on the event hub.
func season_year() -> int:
	var d := _date_dict()
	var year := int(d.year)
	if int(d.month) == END_MONTH and int(d.day) <= END_DAY:
		return year - 1
	return year

func days_left() -> int:
	if not _active:
		return 0
	var d := _date_dict()
	var year := int(d.year)
	# December's window closes in the *next* calendar year.
	var end_year := year + 1 if int(d.month) == 12 else year
	var now := Time.get_unix_time_from_datetime_dict(_date_dict())
	var end := Time.get_unix_time_from_datetime_dict({
		"year": end_year, "month": 1, "day": END_DAY + 1,
		"hour": 0, "minute": 0, "second": 0,
	})
	return maxi(0, int(ceil((end - now) / 86400.0)))

func countdown_text() -> String:
	if not _active:
		return "RETURNS DECEMBER 1"
	var left := days_left()
	if left <= 0:
		return "LAST DAY"
	return "%d DAY%s LEFT" % [left, "" if left == 1 else "S"]

func date_range_text() -> String:
	return "DEC 1 - JAN 6"

func theme() -> Dictionary:
	return {
		"red": Color("#ff5d73"),
		"green": Color("#4ade80"),
		"ice": Color("#9be7ff"),
		"gold": Color("#ffd166"),
		"snow": Color("#eaf6ff"),
		"deep": Color("#081420"),
	}

func is_event_biome(id: String) -> bool:
	return String(Balance.BIOMES.get(id, {}).get("event", "")) == EVENT_ID

func event_biome_id() -> String:
	return "frostfall"
