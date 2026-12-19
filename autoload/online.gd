extends Node
## ONLINE - global Daily / Descent leaderboards and cloud save backup, backed by
## Supabase. The publishable key is safe to ship in the client: every table is
## locked down with RLS and only the SECURITY DEFINER rpc functions in
## supabase/schema.sql are callable.
##
## The player's device key is a random bearer token kept in the save; it is the
## only credential needed to submit that device's runs or reach its cloud save.
## The game stays fully playable offline: every call here is best-effort and
## failures surface as a readable status, never a blocking error.

signal status_changed
signal leaderboard_updated(board: String, day: String, data: Dictionary)
signal my_rank_updated(board: String, day: String, data: Dictionary)
signal submit_finished(board: String, data: Dictionary)
signal cloud_updated(kind: String, result: Dictionary)
signal stats_updated(data: Dictionary)
signal name_updated(ok: bool, data: Dictionary)

const SUPABASE_URL := "https://wrnsgderoroqvommsskp.supabase.co"
const SUPABASE_KEY := "sb_publishable_I8IzmI1anP_A8c1jqjeFVQ_Q9rO5VYA"
const BOARD_DAILY := "daily"
const BOARD_DESCENT := "descent"
const REQUEST_TIMEOUT := 15.0
const TOP_LIMIT := 25
const NAME_MIN := 2
const NAME_MAX := 20

var connected := false
var last_error := ""
var leaderboards: Dictionary = {}
var my_ranks: Dictionary = {}
var stats: Dictionary = {}
var last_submit: Dictionary = {}
var requests_in_flight := 0

var _queue: Array = []
var _current: Dictionary = {}
var _http: HTTPRequest
var _bootstrapped := false
var _pending_submits: Array = []

# Web transport: Godot's web HTTPRequest can fail to decode gzip-encoded
# responses (Supabase/Cloudflare gzip their JSON). On Web we use the browser's
# own fetch() through JavaScriptBridge, which transparently decodes bodies.
var _web_checked := false
var _web_ok := false
var _js_bridge: Object = null
var _web_window = null
var _web_callback = null
var _web_pending: Dictionary = {}
var _web_next_id := 1

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	call_deferred("_bootstrap")

func _bootstrap() -> void:
	if _bootstrapped:
		return
	_bootstrapped = true
	if not auto_enabled():
		return
	ensure_identity()
	touch_presence()
	refresh_stats()
	# If a run finishes before the lobby is reachable (the player went straight
	# from death screen into RETRY), its submission is held until we can send it.
	if not _pending_submits.is_empty():
		var held := _pending_submits.duplicate()
		_pending_submits.clear()
		for results in held:
			submit_run(results, true)

## Headless regression harnesses must not touch the network unless they are the
## dedicated online gate (which calls the API explicitly). Desktop and web
## builds always run online.
func auto_enabled() -> bool:
	var args := OS.get_cmdline_user_args()
	if "--no-online" in args:
		return false
	if DisplayServer.get_name() == "headless":
		return false
	return true

# ---------------------------------------------------------------------------
# Identity
# ---------------------------------------------------------------------------
func clean_name(raw: String) -> String:
	var s := raw.replace("<", "").replace(">", "")
	var out := ""
	var last_space := false
	for i in s.length():
		var ch := s.unicode_at(i)
		if ch < 32 or ch == 127 or ch == 9 or ch == 32 or ch == 160 or ch == 0x2000 or ch == 0x2001 or ch == 0x2002 or ch == 0x2003 or ch == 0x2004 or ch == 0x2005 or ch == 0x2006 or ch == 0x2007 or ch == 0x2008 or ch == 0x2009 or ch == 0x200a or ch == 0x2028 or ch == 0x2029 or ch == 0x202f or ch == 0x205f or ch == 0x3000:
			if not last_space and out.length() > 0:
				out += " "
				last_space = true
		else:
			out += s[i]
			last_space = false
	out = out.strip_edges()
	if out.length() > NAME_MAX:
		out = out.substr(0, NAME_MAX).strip_edges()
	return out

func _new_device_key() -> String:
	var crypto := Crypto.new()
	var bytes := crypto.generate_random_bytes(24)
	var key := bytes.hex_encode()
	if key.length() < 16:
		key = ("%d-%d-%d" % [Time.get_ticks_usec(), int(Time.get_unix_time_from_system() * 1000.0), randi()]).sha256_text().substr(0, 48)
	return key

## Returns {device_key, name}. Generates a key and a default name on first use,
## and persists them to the save.
func ensure_identity() -> Dictionary:
	var online: Dictionary = SaveManager.data.get("online", {})
	if typeof(online) != TYPE_DICTIONARY:
		online = {}
	var changed := false
	var key := String(online.get("device_key", ""))
	if key.length() < 16 or key.length() > 128:
		key = _new_device_key()
		online["device_key"] = key
		changed = true
	var name := clean_name(String(online.get("name", "")))
	if name.length() < NAME_MIN:
		name = "Survivor-%s" % key.substr(0, 4).to_upper()
		online["name"] = name
		changed = true
	SaveManager.data["online"] = online
	if changed:
		SaveManager.save_game()
	return {"device_key": key, "name": name}

func current_name() -> String:
	return String(ensure_identity().get("name", "Survivor"))

func _set_online_field(key: String, value) -> void:
	var online: Dictionary = SaveManager.data.get("online", {})
	if typeof(online) != TYPE_DICTIONARY:
		online = {}
	online[key] = value
	SaveManager.data["online"] = online
	SaveManager.save_game()

func last_backup_at() -> int:
	return int(SaveManager.data.get("online", {}).get("last_backup", 0))

# ---------------------------------------------------------------------------
# Transport: native uses a single HTTPRequest with a serial queue; web uses the
# browser's fetch(). Both feed the same parser and queue.
# ---------------------------------------------------------------------------
func _headers() -> PackedStringArray:
	return PackedStringArray([
		"apikey: " + SUPABASE_KEY,
		"Authorization: Bearer " + SUPABASE_KEY,
		"Content-Type: application/json",
		"Accept: application/json",
	])

func _rpc_url(fn: String) -> String:
	return SUPABASE_URL + "/rest/v1/rpc/" + fn

func _web_mode() -> bool:
	if _web_checked:
		return _web_ok
	_web_checked = true
	if not OS.has_feature("web"):
		return false
	if not Engine.has_singleton("JavaScriptBridge"):
		return false
	_js_bridge = Engine.get_singleton("JavaScriptBridge")
	if _js_bridge == null:
		return false
	_web_window = _js_bridge.call("get_interface", "window")
	if _web_window == null:
		return false
	_web_callback = _js_bridge.call("create_callback", Callable(self, "_on_web_response"))
	if _web_callback == null:
		return false
	_web_window.__rngOnlineResponse = _web_callback
	_js_bridge.call("eval", """
(function () {
	window.__rngOnlineFetch = function (url, apiKey, body, reqId) {
		fetch(url, {
			method: 'POST',
			headers: {
				'apikey': apiKey,
				'Authorization': 'Bearer ' + apiKey,
				'Content-Type': 'application/json',
				'Accept': 'application/json'
			},
			body: body
		}).then(function (resp) {
			return resp.text().then(function (text) {
				window.__rngOnlineResponse(reqId, resp.ok, resp.status, text);
			});
		}).catch(function (err) {
			window.__rngOnlineResponse(reqId, false, 0, '');
		});
	};
})();
""", true)
	_web_ok = true
	return true

func _web_request(url: String, payload: String, cb: Callable) -> void:
	if not _web_mode():
		cb.call(false, {"ok": false, "error": "web_bridge_unavailable"})
		return
	var req_id := _web_next_id
	_web_next_id += 1
	_web_pending[req_id] = {"cb": cb}
	var js := "window.__rngOnlineFetch(%s, %s, %s, %d);" % [
		JSON.stringify(url), JSON.stringify(SUPABASE_KEY), JSON.stringify(payload), req_id,
	]
	_js_bridge.call("eval", js, true)

func _on_web_response(args: Array) -> void:
	if args.size() < 4:
		return
	var req_id := int(float(args[0]))
	var ok_http := bool(args[1])
	var http_code := int(float(args[2]))
	var text := String(args[3])
	var entry: Dictionary = _web_pending.get(req_id, {})
	if entry.is_empty():
		return
	_web_pending.erase(req_id)
	var settled := _parse_response(ok_http, http_code, text)
	var cb: Callable = entry.get("cb", Callable())
	if cb.is_valid():
		cb.call(bool(settled.get("ok", false)), settled.get("data", {}))

func _parse_response(ok_http: bool, response_code: int, text: String) -> Dictionary:
	var parsed = JSON.parse_string(text) if not text.is_empty() else null
	var data: Dictionary = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
	var ok := ok_http and response_code >= 200 and response_code < 300
	if not ok:
		connected = false
		var err_text := String(data.get("message", ""))
		if err_text.is_empty():
			err_text = String(data.get("error", ""))
		if err_text.is_empty():
			err_text = "network_error" if response_code <= 0 else ("http_%d" % response_code)
		last_error = err_text
		data = {"ok": false, "error": "network" if response_code <= 0 else err_text}
	else:
		connected = true
		last_error = ""
		if data.is_empty():
			data = {"ok": false, "error": "bad_response"}
	return {"ok": ok, "data": data}

func rpc_call(fn: String, body: Dictionary, cb: Callable = Callable()) -> void:
	_queue.append({"fn": fn, "body": body, "cb": cb})
	_pump()

func _pump() -> void:
	if not _current.is_empty() or _queue.is_empty():
		return
	_current = _queue.pop_front()
	requests_in_flight = 1
	var url := _rpc_url(String(_current.fn))
	var payload := JSON.stringify(_current.body)
	if OS.has_feature("web"):
		_web_request(url, payload, _on_web_queue_completed)
		return
	var err := _http.request(url, _headers(), HTTPClient.METHOD_POST, payload)
	if err != OK:
		_finish_current(false, {"ok": false, "error": "request_start_failed", "code": err})

func _on_web_queue_completed(ok: bool, data: Dictionary) -> void:
	_finish_current(ok, data)
	status_changed.emit()

func _on_request_completed(result: int, response_code: int, _headers_in: PackedStringArray, body: PackedByteArray) -> void:
	var settled := _parse_response(result == HTTPRequest.RESULT_SUCCESS, response_code, body.get_string_from_utf8())
	_finish_current(bool(settled.get("ok", false)), settled.get("data", {}))
	status_changed.emit()

func _finish_current(ok: bool, data: Dictionary) -> void:
	var cur := _current
	_current = {}
	requests_in_flight = 0
	var cb: Callable = cur.get("cb", Callable())
	if cb.is_valid():
		cb.call(ok, data)
	_pump()

## Await a single RPC directly, bypassing the UI queue. Used by tests.
func rpc_await(fn: String, body: Dictionary) -> Dictionary:
	if OS.has_feature("web") and _web_mode():
		var holder := {"done": false, "data": {}}
		_web_request(_rpc_url(fn), JSON.stringify(body), func(_ok: bool, data: Dictionary):
			holder["data"] = data
			holder["done"] = true
		)
		while not bool(holder.done):
			await get_tree().process_frame
		return holder.data
	var req := HTTPRequest.new()
	req.timeout = REQUEST_TIMEOUT
	add_child(req)
	var err := req.request(_rpc_url(fn), _headers(), HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		req.queue_free()
		return {"ok": false, "error": "request_start_failed", "code": err}
	var res: Array = await req.request_completed
	req.queue_free()
	var code := int(res[1])
	var text := (res[3] as PackedByteArray).get_string_from_utf8()
	var parsed = JSON.parse_string(text) if not text.is_empty() else null
	var ok := int(res[0]) == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300
	connected = ok
	if not ok:
		last_error = "http_%d" % code if code > 0 else "network_error"
	else:
		last_error = ""
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {"ok": false, "error": "bad_response", "http": code}

# ---------------------------------------------------------------------------
# Presence / stats / name
# ---------------------------------------------------------------------------
func touch_presence(cb: Callable = Callable()) -> void:
	var id := ensure_identity()
	rpc_call("rng_player", {"p_device_key": id.device_key, "p_name": id.name}, func(ok: bool, data: Dictionary):
		if ok and bool(data.get("ok", false)):
			var server_name := clean_name(String(data.get("name", "")))
			if server_name.length() >= NAME_MIN:
				_set_online_field("name", server_name)
		if cb.is_valid():
			cb.call(ok, data)
	)

func refresh_stats(cb: Callable = Callable()) -> void:
	rpc_call("rng_stats", {}, func(ok: bool, data: Dictionary):
		if ok and bool(data.get("ok", false)):
			stats = data
			stats_updated.emit(stats)
		if cb.is_valid():
			cb.call(ok, data)
	)

func save_name(raw_name: String, cb: Callable = Callable()) -> void:
	var nm := clean_name(raw_name)
	if nm.length() < NAME_MIN:
		var bad := {"ok": false, "error": "name_too_short"}
		name_updated.emit(false, bad)
		if cb.is_valid():
			cb.call(false, bad)
		return
	var id := ensure_identity()
	rpc_call("rng_player", {"p_device_key": id.device_key, "p_name": nm}, func(ok: bool, data: Dictionary):
		if ok and bool(data.get("ok", false)):
			_set_online_field("name", clean_name(String(data.get("name", nm))))
		name_updated.emit(ok, data)
		if cb.is_valid():
			cb.call(ok, data)
	)

# ---------------------------------------------------------------------------
# Runs: leaderboard submission
# ---------------------------------------------------------------------------
func _board_day(board: String, day: String) -> String:
	if board == BOARD_DAILY:
		return DailyRun.normalize_date(day) if not day.is_empty() else DailyRun.today()
	return ""

func _board_key(board: String, day: String) -> String:
	return board + "|" + _board_day(board, day)

## Called from GameState.end_run(). Decides whether the finished run belongs on
## a board and sends it. Past-date Daily practice is never submitted.
func submit_run(results: Dictionary, force: bool = false) -> void:
	if not force and not auto_enabled():
		if not _bootstrapped:
			_pending_submits.append(results.duplicate(true))
		return
	if results.is_empty():
		return
	var board := BOARD_DESCENT
	var day := ""
	var is_daily := bool(results.get("daily", false))
	if is_daily:
		if bool(results.get("daily_practice", false)):
			return
		day = String(results.get("daily_date", ""))
		if day.is_empty() or day != DailyRun.today():
			return
		board = BOARD_DAILY
	var id := ensure_identity()
	var act := maxi(int(results.get("act", 1)), int(results.get("deepest_act", 1)))
	var total := float(results.get("total", 0))
	if is_daily:
		total = maxf(total, float(results.get("unbanked_souls", 0)))
	var body := {
		"p_device_key": id.device_key,
		"p_name": id.name,
		"p_board": board,
		"p_day": day,
		"p_cleared": bool(results.get("cleared", false)),
		"p_act": act,
		"p_wave": int(results.get("wave", 1)),
		"p_threat": int(results.get("threat", 0)),
		"p_kills": int(results.get("kills", 0)),
		"p_souls": int(maxf(0.0, total)),
		"p_duration_s": int(round(float(results.get("elapsed", 0.0)))),
		"p_build": String(Balance.GAME_VERSION),
	}
	rpc_call("rng_submit_score", body, func(ok: bool, data: Dictionary):
		var out := data
		if ok and bool(data.get("ok", false)):
			last_submit = data
			_set_online_field("last_submit", int(Time.get_unix_time_from_system()))
			my_ranks[_board_key(board, day)] = data
		elif ok:
			out = data
		submit_finished.emit(board, out)
	)

func fetch_leaderboard(board: String, day: String = "", cb: Callable = Callable()) -> void:
	var b := board if board in [BOARD_DAILY, BOARD_DESCENT] else BOARD_DESCENT
	var d := _board_day(b, day)
	rpc_call("rng_leaderboard", {"p_board": b, "p_day": d if b == BOARD_DAILY else "", "p_limit": TOP_LIMIT}, func(ok: bool, data: Dictionary):
		if ok and bool(data.get("ok", false)):
			var key := _board_key(b, d)
			leaderboards[key] = data
			leaderboard_updated.emit(b, d, data)
		if cb.is_valid():
			cb.call(ok, data)
	)

func fetch_my_rank(board: String, day: String = "", cb: Callable = Callable()) -> void:
	var b := board if board in [BOARD_DAILY, BOARD_DESCENT] else BOARD_DESCENT
	var d := _board_day(b, day)
	var id := ensure_identity()
	rpc_call("rng_my_rank", {"p_device_key": id.device_key, "p_board": b, "p_day": d if b == BOARD_DAILY else ""}, func(ok: bool, data: Dictionary):
		if ok and bool(data.get("ok", false)):
			var key := _board_key(b, d)
			my_ranks[key] = data
			my_rank_updated.emit(b, d, data)
		if cb.is_valid():
			cb.call(ok, data)
	)

func cached_leaderboard(board: String, day: String = "") -> Dictionary:
	return leaderboards.get(_board_key(board, day), {})

func cached_my_rank(board: String, day: String = "") -> Dictionary:
	return my_ranks.get(_board_key(board, day), {})

# ---------------------------------------------------------------------------
# Cloud save
# ---------------------------------------------------------------------------
func cloud_backup(cb: Callable = Callable()) -> void:
	var id := ensure_identity()
	var doc_text := SaveManager.export_text(false)
	var parsed = JSON.parse_string(doc_text)
	var checksum := ""
	if typeof(parsed) == TYPE_DICTIONARY:
		checksum = String(parsed.get("checksum", ""))
	rpc_call("rng_cloud_put", {
		"p_device_key": id.device_key,
		"p_name": id.name,
		"p_save": doc_text,
		"p_checksum": checksum,
	}, func(ok: bool, data: Dictionary):
		var out := data
		if ok and bool(data.get("ok", false)):
			_set_online_field("last_backup", int(Time.get_unix_time_from_system()))
		elif not ok:
			out = {"ok": false, "error": last_error if not last_error.is_empty() else "network"}
		cloud_updated.emit("backup", out)
		if cb.is_valid():
			cb.call(ok, out)
	)

func cloud_restore(cb: Callable = Callable()) -> void:
	var id := ensure_identity()
	rpc_call("rng_cloud_get", {"p_device_key": id.device_key}, func(ok: bool, data: Dictionary):
		var out := data
		if ok and bool(data.get("ok", false)):
			var res := SaveManager.apply_import(String(data.get("save", "")))
			out = {
				"ok": bool(res.get("ok", false)),
				"error": String(res.get("reason", "")),
				"updated_at": String(data.get("updated_at", "")),
			}
		elif not ok:
			out = {"ok": false, "error": last_error if not last_error.is_empty() else "network"}
		cloud_updated.emit("restore", out)
		if cb.is_valid():
			cb.call(ok, out)
	)
