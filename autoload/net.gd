extends Node
## NET - two-player online co-op over Supabase Realtime.
##
## Transport: a Phoenix channel WebSocket to Supabase's Realtime server
## (wss://<project>/realtime/v1/websocket?apikey=<publishable>&vsn=1.0.0). The
## publishable key is already shipped with the game for the ladder; Realtime
## accepts it for broadcast channels without any extra server code. Backend,
## lobby codes, host-authoritative snapshots and events all live here so the
## game and the lobby UI only call the small API below.
##
## Roles: the HOST simulates the whole world and sends snapshots (12 Hz) plus
## one-shot events; the GUEST sends its input, draft picks and ability
## requests, and renders what the host says. Each machine keeps its own save.

signal lobby_changed
signal connected_changed
signal status_changed
signal error_occurred(text: String)
signal host_left
signal run_started_host
signal run_started_guest(data: Dictionary)
signal snapshot_received(snap: Dictionary)
signal event_received(kind: String, data: Dictionary)
signal input_received(from_id: int, data: Dictionary)
signal guest_action(action: String, data: Dictionary)
signal draft_received(draft: Dictionary)
signal draft_done_received(draft: Dictionary)
signal run_over_received(results: Dictionary)
signal ping_updated(from_id: int, data: Dictionary)

const CoopCodec := preload("res://scripts/net/coop_codec.gd")

const CODE_ALPHABET := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
const CODE_LEN := 5
const TOPIC_PREFIX := "realtime:room:"
const SNAPSHOT_HZ := 12.0
const INPUT_HZ := 12.0
const PING_INTERVAL := 2.0
const CONNECT_TIMEOUT := 12.0
# Free relay hosts (Render/Railway) sleep when idle and can take up to a minute
# to wake on the first connection, so the relay path waits much longer.
const RELAY_CONNECT_TIMEOUT := 75.0
const MAX_PAYLOAD_BYTES := 6000
const ROOM_PREFIX := "rngcoop"
const ROOM_TTL_MS := 10 * 60 * 1000
const MAX_GUESTS := 1

var active := false
var role := ""                 # "host" | "guest" | ""
var room_code := ""
var my_id := 1                 # 1 host, 2 guest
var host_id := 1
var guest_id := 0
var connected := false
var connecting := false
var status_text := ""
var last_error := ""

# --- WebSocket / Phoenix channel state -------------------------------------
var _ws: WebSocketPeer = null
var _join_ref := 1
var _ref := 1
var _heartbeat_ms := 0
var _topic := ""
var _pending_topic := ""
var _joined := false
var _join_deadline_ms := 0

# --- HTTP long-poll fallback transport (for networks that block WebSockets) --
# Same relay, same frames. Every HTTPRequest channel POSTs outgoing frames to
# /poll/send and gets queued incoming frames back in the same response. When
# nothing is waiting to be sent, one channel POSTs an empty body with wait=ms
# and the relay holds it as a classic long-poll. Several channels run at once
# so a frame rarely queues behind an in-flight round trip (a school proxy can
# take ~300 ms per request; with one queueing channel ping climbed past 1 s).
const POLL_SEND_CHANNELS := 6
const POLL_SEND_COALESCE_MS := 20
const POLL_IDLE_WAIT_MS := 2500
var _poll_mode := false
var _poll_id := ""
var _poll_token := ""
var _poll_send_https: Array = []
var _poll_send_busy: Array = []
var _poll_send_batches: Array = []
var _poll_send_idle: Array = []
var _poll_send_started_ms: Array = []
var _poll_outbox: Array = []
var _poll_closed := false
var _poll_send_failures := 0
var _poll_last_err := ""
var _poll_send_next_ms := 0
var _poll_idle_next_ms := 0

# --- Lobby state ------------------------------------------------------------
var lobby_members: Dictionary = {}   # id -> {id, name, meta, pact, ready, level, ping_ms, last_seen_ms}
var room_created_ms := 0
var _lobby_keepalive_ms := 0

# --- Run state (both roles) -------------------------------------------------
var in_run := false
var run_start_ms := 0
var last_snapshot: Dictionary = {}
var last_snapshot_ms := 0
var snapshot_count := 0
var tick := 0
var _next_snapshot_ms := 0
var _next_input_ms := 0
var _next_ping_ms := 0
var _last_input: Dictionary = {}
var _events: Array = []        # queued one-shot events while in run (host -> guest)
var my_draft: Dictionary = {}
var draft_pending := false
var _host_draft: Dictionary = {}
var _host_draft_deadline := 0
var _host_draft_ack: Dictionary = {}
var _run_over: Dictionary = {}
var _local_meta_blob: Dictionary = {}
var _local_pact_id := ""
var _local_name := ""
var _last_guest_msg_ms := 0
var _guest_ping_ms := -1.0
var _auto_test := false
var _reconnecting := false
var _reconnect_attempt := 0
var _reconnect_at_ms := 0
var run_code := ""
var _start_acked := false
var _last_start: Dictionary = {}

# --- Relay (school/network filter bypass) -----------------------------------
# Some networks (e.g. iboss) block the host name *.supabase.co, so the direct
# WebSocket never opens. A small relay on an allowed host name forwards the
# frames to Supabase (see relay/server.js). When a relay URL is configured
# (--relay=..., ?relay=... on web, RNG_RELAY_URL, or the PARTY CO-OP panel),
# co-op connects through it; otherwise the direct connection is used.
var relay_url := ""
var via_relay := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if "--coop-lobby-gate" in OS.get_cmdline_user_args() or "--coop-gate" in OS.get_cmdline_user_args():
		# The harness drives hosting/joining itself; the gate flag enables the
		# network for a headless process.
		_auto_test = true
	_load_default_relay()

## Normalizes a relay URL: https://x -> wss://x, http://x -> ws://x, no
## trailing slash. Returns "" when the value is not a usable ws(s)/http(s) URL.
func normalize_relay_url(raw: String) -> String:
	var u := raw.strip_edges()
	if u.is_empty():
		return ""
	if u.begins_with("https://"):
		u = "wss://" + u.substr(8)
	elif u.begins_with("http://"):
		u = "ws://" + u.substr(7)
	if not (u.begins_with("wss://") or u.begins_with("ws://")):
		if u.find("://") < 0:
			u = "wss://" + u
		else:
			return ""
	while u.ends_with("/"):
		u = u.substr(0, u.length() - 1)
	return u if u.length() > 8 else ""

## Relay URL from (in order): --relay=... CLI arg, ?relay=... on the web page,
## RNG_RELAY_URL environment, the saved PARTY CO-OP setting.
func _load_default_relay() -> void:
	var args := OS.get_cmdline_user_args()
	var found := ""
	for i in args.size():
		var a := String(args[i])
		if a.begins_with("--relay="):
			found = a.substr(8)
		elif a == "--relay" and i + 1 < args.size():
			found = String(args[i + 1])
	if found.is_empty() and OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var jb = Engine.get_singleton("JavaScriptBridge")
		if jb != null:
			var q = jb.call("eval", "(function(){try{return new URLSearchParams(window.location.search).get('relay')||''}catch(e){return ''}})()", true)
			if q != null:
				found = String(q)
	if found.is_empty():
		found = String(OS.get_environment("RNG_RELAY_URL"))
	if found.is_empty() and SaveManager != null and SaveManager.data != null:
		found = String(SaveManager.data.get("coop_relay", ""))
	relay_url = normalize_relay_url(found)

## Called by the PARTY CO-OP panel when the player edits the relay field.
func set_relay_url(raw: String) -> void:
	relay_url = normalize_relay_url(raw)
	if SaveManager != null and SaveManager.data != null:
		SaveManager.data["coop_relay"] = relay_url
		SaveManager.save_game()

## Headless runs never touch the network unless a co-op gate asks for it.
func auto_enabled() -> bool:
	return DisplayServer.get_name() != "headless" or _auto_test

# ---------------------------------------------------------------------------
# Identity helpers (shared with Online)
# ---------------------------------------------------------------------------
func _local_meta() -> Dictionary:
	var acc: Dictionary = {}
	if GameState != null:
		acc = GameState.meta_effects()
	return acc

func _current_pact() -> String:
	if GameState != null:
		return GameState.selected_pact()
	return ""

func _online_name() -> String:
	if Online != null and Online.has_method("current_name") and not String(Online.current_name()).is_empty():
		return String(Online.current_name())
	return "Survivor"

# ---------------------------------------------------------------------------
# Public lobby API
# ---------------------------------------------------------------------------
func new_code() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var s := ""
	for i in CODE_LEN:
		s += CODE_ALPHABET[rng.randi_range(0, CODE_ALPHABET.length() - 1)]
	return s

func sanitize_code(raw: String) -> String:
	var s := ""
	for i in raw.to_upper():
		if CODE_ALPHABET.find(i) >= 0 and s.length() < CODE_LEN:
			s += i
	return s

## Hosts a room. `code` may be empty to generate one.
func host_room(code: String, display_name: String, meta: Dictionary, pact: String) -> bool:
	if not auto_enabled() or connecting or connected:
		return false
	if _ws != null:
		_close_ws()
	room_code = sanitize_code(code)
	if room_code.length() != CODE_LEN:
		room_code = new_code()
	role = "host"
	my_id = host_id
	guest_id = 0
	_local_name = display_name
	_local_meta_blob = meta.duplicate(true)
	_local_pact_id = pact
	lobby_members = {
		my_id: {"id": my_id, "name": display_name, "meta": _local_meta_blob, "pact": _local_pact_id,
			"ready": true, "level": 1, "ping_ms": 0.0, "last_seen_ms": Time.get_ticks_msec()},
	}
	room_created_ms = Time.get_ticks_msec()
	last_error = ""
	status_text = "CONNECTING..."
	active = true
	via_relay = false
	_connect_ws()
	return true

## Joins an existing room.
func join_room(code: String, display_name: String, meta: Dictionary, pact: String) -> bool:
	if not auto_enabled() or connecting or connected:
		return false
	if _ws != null:
		_close_ws()
	var c := sanitize_code(code)
	if c.length() != CODE_LEN:
		last_error = "Enter a 5-character room code."
		error_occurred.emit(last_error)
		return false
	room_code = c
	role = "guest"
	my_id = 2
	_local_name = display_name
	_local_meta_blob = meta.duplicate(true)
	_local_pact_id = pact
	lobby_members = {}
	room_created_ms = Time.get_ticks_msec()
	last_error = ""
	status_text = "CONNECTING..."
	active = true
	if OS.get_cmdline_user_args().has("--coop-trace"):
		print("COOP_TRACE join_room role=%s code=%s" % [role, c])
	via_relay = false
	_connect_ws()
	return true

func leave() -> void:
	if not active and not connected and _ws == null and not _poll_mode:
		return
	if connected and _joined and not in_run:
		_broadcast("leave", {"id": my_id})
	_close_ws()
	_reconnecting = false
	_reconnect_attempt = 0
	active = false
	role = ""
	room_code = ""
	connected = false
	connecting = false
	in_run = false
	lobby_members = {}
	_joined = false
	_events.clear()
	my_draft = {}
	draft_pending = false
	_host_draft = {}
	_host_draft_ack = {}
	_run_over = {}
	last_snapshot = {}
	_guest_ping_ms = -1.0
	guest_id = 0
	via_relay = false
	status_text = ""
	connected_changed.emit()
	lobby_changed.emit()

func is_ready() -> bool:
	return connected and _joined

func is_host() -> bool:
	return role == "host"

func is_guest() -> bool:
	return role == "guest"

func member_count() -> int:
	return lobby_members.size()

func guest_member() -> Dictionary:
	if guest_id > 0 and lobby_members.has(guest_id):
		return lobby_members[guest_id]
	return {}

func _public_members() -> Array:
	var out: Array = []
	for id in lobby_members:
		var m: Dictionary = lobby_members[id]
		out.append({"id": int(m.get("id", 0)), "name": String(m.get("name", "Survivor")),
			"ready": bool(m.get("ready", false)), "level": int(m.get("level", 1)),
			"ping_ms": float(m.get("ping_ms", -1.0))})
	return out

# ---------------------------------------------------------------------------
# WebSocket / Phoenix channel plumbing
# ---------------------------------------------------------------------------
func _direct_ws_url() -> String:
	return "%s/realtime/v1/websocket?apikey=%s&vsn=1.0.0" % [Online.SUPABASE_URL.replace("https://", "wss://"), Online.SUPABASE_KEY]

## Base64url (no padding, URL-safe alphabet) - hides the blocked host name
## from network filters that inspect the request URL.
func _b64url(raw: String) -> String:
	var b := Marshalls.raw_to_base64(raw.to_utf8_buffer())
	b = b.replace("+", "-").replace("/", "_")
	while b.ends_with("="):
		b = b.substr(0, b.length() - 1)
	return b

## The relay endpoint: <relay>/ws?b=<base64url of the direct Supabase ws URL>.
func _relay_ws_url() -> String:
	return "%s/ws?b=%s" % [relay_url, _b64url(_direct_ws_url())]

func _ws_url() -> String:
	return _relay_ws_url() if via_relay else _direct_ws_url()

func _connect_ws() -> void:
	if _ws != null or _poll_mode:
		_close_ws()
	# A configured relay URL means the player (or the page) asked for it: use
	# it straight away. Without one, connect directly to Supabase.
	via_relay = relay_url != ""
	_topic = ""
	_joined = false
	_pending_topic = TOPIC_PREFIX + ROOM_PREFIX + "_" + room_code
	_join_ref += 1
	_ref = 1
	if via_relay and (OS.get_cmdline_user_args().has("--coop-poll") or OS.get_environment("RNG_FORCE_POLL") == "1"):
		# Test hook: go straight to the HTTP long-poll transport.
		_start_poll_transport()
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 256 * 1024
	_ws.outbound_buffer_size = 256 * 1024
	if OS.get_cmdline_user_args().has("--coop-trace"):
		print("COOP_TRACE connect url=%s relay=%s" % [_ws_url().substr(0, 90), str(via_relay)])
	var err := _ws.connect_to_url(_ws_url())
	if err != OK:
		_handle_connect_fail("WebSocket error %d" % err)
		return
	connecting = true
	connected = false
	status_text = "CONNECTING VIA RELAY..." if via_relay else "CONNECTING..."
	_join_deadline_ms = Time.get_ticks_msec() + int((RELAY_CONNECT_TIMEOUT if via_relay else CONNECT_TIMEOUT) * 1000.0)
	_heartbeat_ms = Time.get_ticks_msec() + 25000

func _close_ws() -> void:
	if _ws != null:
		_ws.close()
		_ws = null
	if _poll_mode:
		_poll_mode = false
		_poll_outbox.clear()
		_poll_closed = false
		_poll_cancel_sends()
	_joined = false
	connecting = false

func _handle_connect_fail(msg: String, allow_poll_fallback: bool = true) -> void:
	if allow_poll_fallback and active and via_relay and not _poll_mode:
		# The relay is configured but its WebSocket could not be opened. Many
		# school filters block WebSockets entirely, so switch to the relay's
		# HTTPS long-poll transport (same relay host, same frames).
		if _ws != null:
			_ws.close()
			_ws = null
		_start_poll_transport()
		return
	if active and via_relay:
		msg = msg + " The relay host (%s) could not be reached (WebSocket and HTTPS both failed), or it is still waking up - wait a few seconds and try again." % relay_url.get_slice("://", 1).get_slice("/", 0)
	elif active and relay_url == "":
		# Direct only and nothing else to try: explain the likely cause.
		msg = msg + " If a school or work filter blocks supabase.co, put a RELAY URL in this panel (or add ?relay=wss://host to the page link)."
	last_error = msg
	status_text = "CONNECTION FAILED"
	connecting = false
	connected = false
	if _ws != null:
		_ws.close()
		_ws = null
	if _poll_mode:
		_poll_mode = false
		_poll_outbox.clear()
		_poll_cancel_sends()
	error_occurred.emit(msg)
	status_changed.emit()
	connected_changed.emit()

# --- HTTP long-poll transport ------------------------------------------------
func _poll_http_base() -> String:
	if relay_url.begins_with("wss://"):
		return "https://" + relay_url.substr(6)
	if relay_url.begins_with("ws://"):
		return "http://" + relay_url.substr(5)
	return relay_url

func _ensure_poll_nodes() -> void:
	if not _poll_send_https.is_empty():
		return
	for i in POLL_SEND_CHANNELS:
		var h := HTTPRequest.new()
		h.timeout = 10.0
		add_child(h)
		h.request_completed.connect(_on_poll_send_done.bind(i))
		_poll_send_https.append(h)
		_poll_send_busy.append(false)
		_poll_send_batches.append([])
		_poll_send_idle.append(false)
		_poll_send_started_ms.append(0)

func _poll_reset_sends() -> void:
	for i in _poll_send_busy.size():
		_poll_send_busy[i] = false
		_poll_send_batches[i] = []
		_poll_send_idle[i] = false
		_poll_send_started_ms[i] = 0
	_poll_idle_next_ms = 0

func _poll_cancel_sends() -> void:
	for i in _poll_send_https.size():
		if bool(_poll_send_busy[i]) and _poll_send_https[i] != null:
			_poll_send_https[i].cancel_request()
	_poll_reset_sends()

func _poll_free_send_channel() -> int:
	for i in _poll_send_busy.size():
		if not bool(_poll_send_busy[i]):
			return i
	return -1

func _poll_idle_poll_busy() -> bool:
	for i in _poll_send_busy.size():
		if bool(_poll_send_busy[i]) and bool(_poll_send_idle[i]):
			return true
	return false

func _poll_transport_ready() -> bool:
	return _poll_mode and active and not _poll_closed and (connecting or connected)

func _start_poll_transport() -> void:
	_ws = null
	_poll_mode = true
	_poll_id = "c%d_%d_%d" % [my_id, Time.get_ticks_usec(), randi() % 100000]
	_poll_token = _b64url(_direct_ws_url())
	_poll_outbox.clear()
	_poll_reset_sends()
	_poll_closed = false
	_poll_send_failures = 0
	_poll_last_err = ""
	_poll_send_next_ms = 0
	_joined = false
	connecting = true
	connected = false
	status_text = "CONNECTING VIA RELAY..."
	_join_deadline_ms = Time.get_ticks_msec() + int(RELAY_CONNECT_TIMEOUT * 1000.0)
	_heartbeat_ms = Time.get_ticks_msec() + 25000
	_ensure_poll_nodes()
	if OS.get_cmdline_user_args().has("--coop-trace"):
		print("COOP_TRACE poll transport start id=%s base=%s" % [_poll_id, _poll_http_base()])
	# Send the channel join straight away (queued in the outbox until flushed).
	_send_join()

## Push queued frames out on any free channel. Called every frame and also
## right when a frame is queued, so a ping/frame never waits for a frame tick.
func _poll_dispatch_now() -> void:
	if _poll_outbox.is_empty():
		return
	if Time.get_ticks_msec() < _poll_send_next_ms:
		return
	var slot := _poll_free_send_channel()
	if slot >= 0:
		_start_poll_send(slot)

func _poll_transport_poll() -> void:
	if not _poll_mode or not active:
		return
	var now := Time.get_ticks_msec()
	if not connected and now > _join_deadline_ms:
		_handle_connect_fail("Connection timed out.", false)
		return
	if not _poll_outbox.is_empty():
		_poll_dispatch_now()
	else:
		# Keep one listener long-poll parked so incoming frames are pushed the
		# instant the relay gets them, even while the other channels are busy
		# sending (the relay stores messages until a request picks them up).
		if not _poll_idle_poll_busy() and now >= _poll_idle_next_ms:
			var idle_slot := _poll_free_send_channel()
			if idle_slot >= 0:
				_start_poll_idle(idle_slot)
	# Safety net: abandon any request stuck far longer than a poll can take.
	for i in _poll_send_busy.size():
		if bool(_poll_send_busy[i]) and now - int(_poll_send_started_ms[i]) > 9000:
			_poll_send_https[i].cancel_request()
			_poll_send_busy[i] = false
			_poll_send_idle[i] = false
			var stuck: Array = _poll_send_batches[i]
			_poll_send_batches[i] = []
			_poll_send_failures += 1
			_poll_note_failure("poll stale", -1)
			_requeue_poll_batch(stuck)
			_poll_send_next_ms = now + 200
	if not connected and _poll_send_failures >= 3:
		_handle_connect_fail(_poll_fail_message(), false)

func _poll_fail_message() -> String:
	return "Connection failed (HTTPS %s)." % (_poll_last_err if not _poll_last_err.is_empty() else "error")

func _poll_note_failure(what: String, code: int, result: int = 0) -> void:
	if code > 0:
		_poll_last_err = "%s HTTP %d" % [what, code]
	elif result != 0:
		_poll_last_err = "%s result %d" % [what, result]
	else:
		_poll_last_err = "%s no response" % what

## Idle channel: empty body, held by the relay for up to POLL_IDLE_WAIT_MS,
## returns as soon as the upstream channel delivers something.
func _start_poll_idle(slot: int) -> void:
	_poll_idle_next_ms = Time.get_ticks_msec() + 60
	_poll_send_busy[slot] = true
	_poll_send_batches[slot] = []
	_poll_send_idle[slot] = true
	_poll_send_started_ms[slot] = Time.get_ticks_msec()
	var url := "%s/poll/send?c=%s&b=%s&wait=%d" % [_poll_http_base(), _poll_id, _poll_token, POLL_IDLE_WAIT_MS]
	var err: int = _poll_send_https[slot].request(url, PackedStringArray(["Content-Type: text/plain;charset=UTF-8"]), HTTPClient.METHOD_POST, "[]")
	if err != OK:
		_poll_send_busy[slot] = false
		_poll_send_idle[slot] = false
		_poll_send_failures += 1
		_poll_note_failure("poll", -2, err)
		_poll_idle_next_ms = Time.get_ticks_msec() + 500

func _start_poll_send(slot: int) -> void:
	_poll_send_next_ms = Time.get_ticks_msec() + POLL_SEND_COALESCE_MS
	var batch: Array = []
	var total := 0
	while not _poll_outbox.is_empty() and batch.size() < 40:
		var t: String = _poll_outbox[0]
		if not batch.is_empty() and total + t.length() > 48000:
			break
		batch.append(t)
		total += t.length()
		_poll_outbox.pop_front()
	_poll_send_busy[slot] = true
	_poll_send_batches[slot] = batch
	_poll_send_idle[slot] = false
	_poll_send_started_ms[slot] = Time.get_ticks_msec()
	var body := JSON.stringify(batch)
	var url := "%s/poll/send?c=%s&b=%s" % [_poll_http_base(), _poll_id, _poll_token]
	var err: int = _poll_send_https[slot].request(url, PackedStringArray(["Content-Type: text/plain;charset=UTF-8"]), HTTPClient.METHOD_POST, body)
	if err != OK:
		_poll_send_busy[slot] = false
		_poll_send_batches[slot] = []
		_poll_send_failures += 1
		_poll_note_failure("send", -2, err)
		_requeue_poll_batch(batch)
		_poll_send_next_ms = Time.get_ticks_msec() + 300

func _requeue_poll_batch(batch: Array) -> void:
	if batch.is_empty():
		return
	for i in range(batch.size() - 1, -1, -1):
		_poll_outbox.push_front(batch[i])
	while _poll_outbox.size() > 120:
		_poll_outbox.pop_front()

func _on_poll_send_done(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, slot: int) -> void:
	_poll_send_busy[slot] = false
	_poll_send_idle[slot] = false
	var batch: Array = _poll_send_batches[slot]
	_poll_send_batches[slot] = []
	if not _poll_mode:
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_poll_send_failures += 1
		_poll_note_failure("poll", response_code, result)
		_requeue_poll_batch(batch)
		_poll_send_next_ms = Time.get_ticks_msec() + 300
		if not connected and _poll_send_failures >= 3:
			_handle_connect_fail(_poll_fail_message(), false)
		return
	_poll_send_failures = 0
	var data = JSON.parse_string(body.get_string_from_utf8())
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	# Incoming frames ride back on every response (send or idle long-poll).
	var msgs = d.get("msgs", [])
	if msgs is Array:
		for m in msgs:
			if m is String:
				_handle_phoenix(m)
	if bool(d.get("closed", false)):
		_on_poll_upstream_closed()

func _on_poll_upstream_closed() -> void:
	if not _poll_mode:
		return
	_poll_mode = false
	_poll_closed = true
	_poll_outbox.clear()
	_poll_reset_sends()
	_joined = false
	var was_connecting := connecting
	connecting = false
	var was_connected := connected
	connected = false
	if not was_connected and was_connecting and active:
		_handle_connect_fail("Connection failed.", false)
	elif was_connected or active:
		_handle_disconnect("Connection closed.")
	connected_changed.emit()
	status_changed.emit()

func _poll_ws() -> void:
	if _ws == null:
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_CONNECTING:
		if Time.get_ticks_msec() > _join_deadline_ms:
			_handle_connect_fail("Connection timed out.")
		return
	if state == WebSocketPeer.STATE_OPEN:
		if not _joined:
			_send_join()
		while _ws != null and _ws.get_available_packet_count() > 0:
			var pkt := _ws.get_packet()
			_handle_phoenix(pkt.get_string_from_utf8())
		return
	if state == WebSocketPeer.STATE_CLOSING:
		return
	if state == WebSocketPeer.STATE_CLOSED:
		var reason := _ws.get_close_reason()
		_ws = null
		_joined = false
		var was_connecting := connecting
		connecting = false
		var was_connected := connected
		connected = false
		if not was_connected and was_connecting and active:
			# Never got a connection: a blocked host name or refused socket
			# looks like this (often with an empty close reason).
			_handle_connect_fail(reason if not reason.is_empty() else "Connection failed.")
		elif was_connected or active:
			_handle_disconnect(reason if not reason.is_empty() else "Connection closed.")
		connected_changed.emit()
		status_changed.emit()

func _send_join() -> void:
	_topic = _pending_topic
	var payload := {
		"config": {"broadcast": {"self": false, "ack": false}, "presence": {"key": str(my_id)}, "private": false},
		"access_token": Online.SUPABASE_KEY,
	}
	_send_phoenix(_topic, "phx_join", payload, str(_join_ref))
	_joined = true  # provisional until phx_reply ok

func _send_phoenix(topic: String, event: String, payload: Dictionary, ref: String = "") -> void:
	var msg := {"topic": topic, "event": event, "payload": payload, "ref": ref}
	var text := JSON.stringify(msg)
	if text.to_utf8_buffer().size() > MAX_PAYLOAD_BYTES:
		return
	if _poll_mode:
		if _poll_transport_ready():
			var was_empty := _poll_outbox.is_empty()
			_poll_outbox.append(text)
			while _poll_outbox.size() > 200:
				_poll_outbox.pop_front()
			# A frame produced after a quiet gap (or a ping/pong probe) skips
			# the batch window and goes out on the next free channel at once.
			if was_empty:
				_poll_send_next_ms = 0
			elif event == "broadcast" and String(payload.get("type", "")) == "broadcast":
				var inner := String(payload.get("event", ""))
				if inner == "ping" or inner == "pong":
					_poll_send_next_ms = 0
			_poll_dispatch_now()
		return
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_ws.send_text(text)

func _broadcast(event: String, payload: Dictionary) -> void:
	if not connected or not _joined or _topic.is_empty():
		return
	_send_phoenix(_topic, "broadcast", {"type": "broadcast", "event": event, "payload": payload})

func _handle_phoenix(text: String) -> void:
	if text == "ok" or text.is_empty():
		return
	var data = JSON.parse_string(text)
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	var event := String(d.get("event", ""))
	var payload = d.get("payload", {})
	if not (payload is Dictionary):
		payload = {}
	if event == "phx_reply":
		_handle_reply(payload)
	elif event == "broadcast":
		_handle_broadcast(payload)

func _handle_reply(payload: Dictionary) -> void:
	var status := String(payload.get("status", ""))
	if status != "ok":
		var resp = payload.get("response", {})
		var reason := String(resp.get("reason", "channel join failed")) if resp is Dictionary else "channel join failed"
		_handle_connect_fail("Room refused: %s" % reason, false)
		return
	if not connected:
		connected = true
		connecting = false
		_reconnecting = false
		_reconnect_attempt = 0
		status_text = "CONNECTED VIA RELAY" if via_relay else "CONNECTED"
		status_changed.emit()
		connected_changed.emit()
		if is_host():
			_send_lobby_state()
		else:
			_send_join_request()

func _send_join_request() -> void:
	_broadcast("join_req", {"id": my_id, "name": _local_name, "meta": _local_meta_blob, "pact": _local_pact_id,
		"level": 1, "ready": false})

func _handle_broadcast(payload: Dictionary) -> void:
	var ev := String(payload.get("event", ""))
	var body = payload.get("payload", {})
	if not (body is Dictionary):
		return
	var b: Dictionary = body
	if OS.get_cmdline_user_args().has("--coop-trace") and ev != "snap" and ev != "input" and ev != "pong":
		print("COOP_TRACE rx %s %s role=%s my_id=%d conn=%s joined=%s" % [ev, str(b).substr(0, 120), role, my_id, str(connected), str(_joined)])
	match ev:
		"join_req":
			_on_join_req(b)
		"join_ok":
			_on_join_ok(b)
		"join_fail":
			_on_join_fail(b)
		"leave":
			_on_leave(b)
		"lobby":
			_on_lobby(b)
		"ready":
			_on_ready(b)
		"start":
			_on_start(b)
		"start_cmd":
			_on_start_cmd(b)
		"start_ack":
			_start_acked = true
			_pending_start_resend_ms = 0
			_pending_start_packet = {}
		"snap":
			_on_snap(b)
		"input":
			_on_input(b)
		"act":
			_on_action(b)
		"draft":
			_on_draft(b)
		"draft_pick":
			_on_draft_pick(b)
		"over":
			_on_over(b)
		"ping":
			_on_ping(b)
		"pong":
			_on_pong(b)

func _handle_disconnect(reason: String) -> void:
	var had_run := in_run
	connected = false
	connecting = false
	_joined = false
	status_text = "DISCONNECTED"
	last_error = reason
	error_occurred.emit(reason)
	if had_run:
		in_run = false
		host_left.emit()
	elif active and not _reconnecting and role != "" and room_code.length() == CODE_LEN:
		# The lobby socket dropped (network blip, sleeping tab). Rejoin the
		# same channel automatically; the host answers join_req like a fresh
		# guest, the guest re-sends join_req to the existing host.
		_schedule_reconnect()

func _schedule_reconnect() -> void:
	_reconnecting = true
	_reconnect_attempt += 1
	_reconnect_at_ms = Time.get_ticks_msec() + 1200 * _reconnect_attempt
	status_text = "RECONNECTING..."

func _try_reconnect() -> void:
	if connected or connecting or _ws != null:
		return
	if _reconnecting and Time.get_ticks_msec() >= _reconnect_at_ms:
		_connect_ws()

# ---------------------------------------------------------------------------
# Lobby protocol
# ---------------------------------------------------------------------------
func _send_lobby_state() -> void:
	_broadcast("lobby", {"members": _public_members()})

func _on_join_req(b: Dictionary) -> void:
	if not is_host():
		return
	if not auto_enabled():
		# A headless process with the network disabled must not leave the
		# guest staring at a spinning lobby: say the room is unavailable.
		_broadcast("join_fail", {"reason": "Host is not accepting players."})
		return
	if in_run:
		_broadcast("join_fail", {"reason": "That room is already in a run."})
		return
	var id := int(b.get("id", 2))
	if id == my_id:
		id = 2
	if guest_id != 0 and guest_id != id:
		_broadcast("join_fail", {"reason": "Room is full."})
		return
	guest_id = id
	if OS.get_cmdline_user_args().has("--coop-trace"):
		print("COOP_TRACE host_join_req id=%d name=%s" % [id, String(b.get("name", ""))])
	lobby_members[id] = {
		"id": id, "name": String(b.get("name", "Survivor")), "meta": _sanitize_meta(b.get("meta", {})),
		"pact": String(b.get("pact", "")), "ready": false, "level": int(b.get("level", 1)),
		"ping_ms": -1.0, "last_seen_ms": Time.get_ticks_msec(),
	}
	_broadcast("join_ok", {"id": id, "host_name": String(lobby_members[my_id].get("name", "Host")), "room": room_code})
	_send_lobby_state()
	AudioManager.play("ui")
	lobby_changed.emit()

func _sanitize_meta(raw) -> Dictionary:
	var out: Dictionary = {}
	if raw is Dictionary:
		for k in raw:
			var v = raw[k]
			if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
				out[String(k)] = float(v)
	return out

func _on_join_ok(b: Dictionary) -> void:
	if not is_guest():
		return
	my_id = int(b.get("id", 2))
	lobby_members = {
		host_id: {"id": host_id, "name": String(b.get("host_name", "Host")), "meta": {}, "pact": "",
			"ready": true, "level": 1, "ping_ms": -1.0, "last_seen_ms": Time.get_ticks_msec()},
		my_id: {"id": my_id, "name": _local_name, "meta": _local_meta_blob, "pact": _local_pact_id,
			"ready": false, "level": 1, "ping_ms": -1.0, "last_seen_ms": Time.get_ticks_msec()},
	}
	status_text = "CONNECTED"
	lobby_changed.emit()
	connected_changed.emit()

func _on_join_fail(b: Dictionary) -> void:
	if not is_guest():
		return
	last_error = String(b.get("reason", "Could not join."))
	status_text = "JOIN FAILED"
	error_occurred.emit(last_error)
	leave()

func _on_leave(b: Dictionary) -> void:
	var id := int(b.get("id", 0))
	if OS.get_cmdline_user_args().has("--coop-trace"):
		print("COOP_TRACE leave id=%d my_id=%d in_run=%s" % [id, my_id, str(in_run)])
	if id == 0 or id == my_id:
		return
	if is_host():
		lobby_members.erase(id)
		if id == guest_id:
			guest_id = 0
		if in_run:
			var p = GameState.player(id)
			if p != null:
				p.disconnected = true
			_events.append({"k": "left", "d": {"id": id}})
		_send_lobby_state()
		lobby_changed.emit()
	elif is_guest() and id == host_id:
		# The host left the lobby: the room is gone. (Inside a run the host
		# leaving is reported through the snapshot watchdog or a socket close,
		# not through this lobby broadcast.)
		if not in_run:
			host_left.emit()
			leave()

func _on_lobby(b: Dictionary) -> void:
	if is_host() or not connected:
		return
	var arr = b.get("members", [])
	if not (arr is Array):
		return
	var merged: Dictionary = {}
	for m in arr:
		if m is Dictionary:
			var id := int(m.get("id", 0))
			var old: Dictionary = lobby_members.get(id, {})
			var is_me := id == my_id
			merged[id] = {"id": id, "name": String(m.get("name", "Survivor")),
				"meta": old.get("meta", {}) if not is_me else _local_meta_blob,
				"pact": old.get("pact", "") if not is_me else _local_pact_id,
				"ready": bool(m.get("ready", false)), "level": int(m.get("level", 1)),
				"ping_ms": float(m.get("ping_ms", -1.0))}
	lobby_members = merged
	lobby_changed.emit()

func _on_ready(b: Dictionary) -> void:
	var id := int(b.get("id", 0))
	if OS.get_cmdline_user_args().has("--coop-trace"):
		print("COOP_TRACE ready id=%d on=%s host=%s" % [id, str(b.get("ready", false)), str(is_host())])
	if lobby_members.has(id):
		lobby_members[id]["ready"] = bool(b.get("ready", false))
		lobby_changed.emit()
	if is_host():
		_send_lobby_state()

func set_ready(on: bool) -> void:
	if not connected:
		return
	if lobby_members.has(my_id):
		lobby_members[my_id]["ready"] = on
	_broadcast("ready", {"id": my_id, "ready": on})
	lobby_changed.emit()

## Host starts the run. A guest in the room must be ready.
func host_start() -> bool:
	if not is_host() or not connected or in_run:
		return false
	if guest_id != 0:
		if not lobby_members.has(guest_id) or not bool(lobby_members[guest_id].get("ready", false)):
			return false
	var start := _build_start_packet(guest_id != 0)
	# Give the broadcast a moment to reach the guest before this process moves
	# on to the arena scene; a quick re-broadcast covers a dropped frame.
	_broadcast("start_cmd", start)
	if OS.get_cmdline_user_args().has("--coop-trace"):
		print("COOP_TRACE host_start_cmd guest=%d code=%s" % [guest_id, room_code])
	_on_start(start)
	_pending_start_resend_ms = Time.get_ticks_msec() + 400
	_pending_start_packet = start
	return true

var _pending_start_resend_ms := 0
var _pending_start_packet: Dictionary = {}

func _build_start_packet(has_guest: bool) -> Dictionary:
	var players: Dictionary = {}
	for id in lobby_members:
		var m: Dictionary = lobby_members[id]
		players[int(id)] = {"id": int(id), "name": String(m.get("name", "Survivor")),
			"meta": m.get("meta", {}), "pact": String(m.get("pact", "")),
			"level": int(m.get("level", 1))}
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return {
		"code": room_code, "host": my_id, "seed": rng.randi() & 0x7fffffff,
		"biome": Balance.pick_biome(rng.randf(), Seasonal.is_active()),
		"players": players, "guest": (2 if has_guest else 0),
	}

func _on_start_cmd(b: Dictionary) -> void:
	if not is_guest():
		return
	if OS.get_cmdline_user_args().has("--coop-trace"):
		print("COOP_TRACE guest_start_cmd code=%s in_run=%s" % [str(b.get("code", "")), str(in_run)])
	if in_run and run_code == String(b.get("code", "")):
		return
	_broadcast("start_ack", {"id": my_id})
	_on_start(b)

func _on_start(b: Dictionary) -> void:
	_start_acked = false
	_last_start = b.duplicate(true)
	run_code = String(b.get("code", room_code))
	in_run = true
	run_start_ms = Time.get_ticks_msec()
	tick = 0
	_events.clear()
	_host_draft = {}
	_host_draft_ack = {}
	_run_over = {}
	draft_pending = false
	my_draft = {}
	last_snapshot_ms = Time.get_ticks_msec()
	_next_snapshot_ms = Time.get_ticks_msec()
	_next_input_ms = Time.get_ticks_msec()
	_next_ping_ms = Time.get_ticks_msec() + int(PING_INTERVAL * 1000.0)
	if is_host():
		run_started_host.emit()
	else:
		run_started_guest.emit(b)

# ---------------------------------------------------------------------------
# In-run messages
# ---------------------------------------------------------------------------
## Host: queue a one-shot event for the guest. Dropped when no guest exists.
func send_event(kind: String, data: Dictionary) -> void:
	if not is_host() or not in_run or guest_id == 0:
		return
	_events.append({"k": kind, "d": data})

## Host: build the snapshot from the game scene and broadcast it at SNAPSHOT_HZ.
func host_tick(game: Node, now_ms: int) -> void:
	if not is_host() or not in_run or not connected or guest_id == 0:
		return
	if now_ms >= _heartbeat_ms:
		_heartbeat_ms = now_ms + 25000
		_send_phoenix(_topic, "heartbeat", {}, "")
	# Guest silence watchdog: a closed tab never sends "leave", so the host
	# notices the missing inputs after several seconds and carries on solo.
	if _last_guest_msg_ms > 0 and now_ms - _last_guest_msg_ms > 8000:
		var gone := guest_id
		guest_id = 0
		lobby_members.erase(gone)
		var gp = GameState.player(gone)
		if gp != null:
			gp.disconnected = true
		_send_lobby_state()
		lobby_changed.emit()
	if game == null or not game.has_method("coop_build_snapshot"):
		return
	if now_ms >= _next_snapshot_ms:
		_next_snapshot_ms = now_ms + int(1000.0 / SNAPSHOT_HZ)
		var raw: Dictionary = game.coop_build_snapshot()
		if not raw.is_empty():
			var snap := {"s": CoopCodec.encode_snapshot(raw)}
			if not _events.is_empty():
				snap["e"] = _events.duplicate()
				_events.clear()
			_broadcast("snap", snap)
			snapshot_count += 1
			last_snapshot_ms = now_ms
			if OS.get_cmdline_user_args().has("--coop-trace") and snapshot_count <= 3:
				print("COOP_TRACE host_snap n=%d bytes=%d evts=%d guest=%d" % [snapshot_count, String(snap.s).to_utf8_buffer().size(), _events.size(), guest_id])
	if not _host_draft.is_empty() and now_ms >= _host_draft_deadline and not _host_draft_ack.has(guest_id):
		_host_draft_ack[guest_id] = {"type": "auto"}
		_emit_draft_done()

func _guest_present() -> bool:
	return guest_id != 0 and lobby_members.has(guest_id)

## Guest: send the local input and read the latest snapshot/events.
func guest_tick(now_ms: int, player: Node2D, aim_angle: float, downed: bool, out: bool) -> void:
	if not is_guest() or not in_run or not connected:
		return
	if player == null or not is_instance_valid(player):
		return
	if now_ms >= _next_input_ms:
		_next_input_ms = now_ms + int(1000.0 / INPUT_HZ)
		var mv: Vector2 = player.current_move_input() if player.has_method("current_move_input") else Vector2.ZERO
		var payload := {
			"id": my_id, "x": snappedf(player.global_position.x, 0.1), "y": snappedf(player.global_position.y, 0.1),
			"a": snappedf(aim_angle, 0.01), "dx": snappedf(mv.x, 0.01), "dy": snappedf(mv.y, 0.01),
			"d": 1 if downed else 0, "o": 1 if out else 0,
			# Link RTT as measured by the guest (seconds -1 = unknown yet), so
			# the host's party row shows the same latency number the guest sees.
			"r": snappedf(_guest_ping_ms, 1.0),
		}
		_last_input = payload
		_broadcast("input", payload)
	if now_ms >= _next_ping_ms:
		_next_ping_ms = now_ms + int(PING_INTERVAL * 1000.0)
		_broadcast("ping", {"id": my_id, "t": now_ms})

func _on_snap(b: Dictionary) -> void:
	if not is_guest():
		return
	if OS.get_cmdline_user_args().has("--coop-trace") and snapshot_count < 3:
		print("COOP_TRACE guest_snap n=%d bytes=%d" % [snapshot_count + 1, String(b.get("s", "")).to_utf8_buffer().size()])
	var text := String(b.get("s", ""))
	if text.is_empty():
		return
	var snap: Dictionary = CoopCodec.decode_snapshot(text)
	if snap.is_empty():
		return
	last_snapshot = snap
	last_snapshot_ms = Time.get_ticks_msec()
	snapshot_count += 1
	snapshot_received.emit(snap)
	var evts = b.get("e", [])
	if evts is Array:
		for e in evts:
			if e is Dictionary:
				event_received.emit(String(e.get("k", "")), e.get("d", {}))

func _on_input(b: Dictionary) -> void:
	if not is_host():
		return
	_last_guest_msg_ms = Time.get_ticks_msec()
	if lobby_members.has(guest_id):
		lobby_members[guest_id]["last_seen_ms"] = _last_guest_msg_ms
		var r := float(b.get("r", -1.0))
		if r >= 0.0:
			lobby_members[guest_id]["ping_ms"] = r
	input_received.emit(int(b.get("id", guest_id)), b)

func send_action(action: String, data: Dictionary) -> void:
	if not is_guest() or not in_run:
		return
	_broadcast("act", {"id": my_id, "k": action, "d": data})

func _on_action(b: Dictionary) -> void:
	if not is_host():
		return
	guest_action.emit(String(b.get("k", "")), b.get("d", {}))

## Host sends the guest's draft. `cards` is the guest's three cards.
func send_draft(cards: Array, title: String, deadline_ms: int, level: int) -> void:
	if not is_host() or not in_run or guest_id == 0:
		return
	_host_draft = {"cards": cards.duplicate(true), "title": title, "level": level}
	_host_draft_ack.clear()
	_host_draft_deadline = Time.get_ticks_msec() + deadline_ms
	_broadcast("draft", {"cards": cards, "title": title, "deadline_s": float(deadline_ms) / 1000.0, "level": level})

func _on_draft(b: Dictionary) -> void:
	if not is_guest():
		return
	var cards = b.get("cards", [])
	my_draft = {"cards": cards if cards is Array else [], "title": String(b.get("title", "LEVEL UP")),
		"level": int(b.get("level", 1)), "deadline_ms": Time.get_ticks_msec() + int(float(b.get("deadline_s", 20.0)) * 1000.0)}
	draft_pending = true
	draft_received.emit(my_draft)

func send_draft_pick(result: Dictionary) -> void:
	if not is_guest():
		return
	draft_pending = false
	my_draft = {}
	_broadcast("draft_pick", {"id": my_id, "r": result})

func _on_draft_pick(b: Dictionary) -> void:
	if not is_host():
		return
	if int(b.get("id", 0)) != guest_id or _host_draft.is_empty():
		return
	_host_draft_ack[guest_id] = b.get("r", {})
	_emit_draft_done()

func _emit_draft_done() -> void:
	var done := {"guest_result": _host_draft_ack.get(guest_id, {"type": "auto"}),
		"cards": _host_draft.get("cards", []),
		"title": String(_host_draft.get("title", "LEVEL UP")), "level": int(_host_draft.get("level", 1))}
	_host_draft = {}
	_host_draft_ack.clear()
	draft_done_received.emit(done)

func host_force_draft_done() -> void:
	if _host_draft.is_empty():
		return
	_host_draft_ack[guest_id] = {"type": "auto"}
	_emit_draft_done()

func send_run_over(results: Dictionary) -> void:
	if not is_host() or not in_run:
		return
	_run_over = results.duplicate(true)
	_broadcast("over", {"results": results})
	in_run = false

func _on_over(b: Dictionary) -> void:
	if not is_guest():
		return
	in_run = false
	var r = b.get("results", {})
	_run_over = r if r is Dictionary else {}
	run_over_received.emit(_run_over)

func _on_ping(b: Dictionary) -> void:
	var id := int(b.get("id", 0))
	if is_host():
		_broadcast("pong", {"id": id, "t": b.get("t", 0)})
		return
	if id == my_id:
		_guest_ping_ms = float(Time.get_ticks_msec() - int(b.get("t", 0)))
		if lobby_members.has(host_id):
			lobby_members[host_id]["ping_ms"] = _guest_ping_ms
			ping_updated.emit(host_id, {"ping_ms": _guest_ping_ms})

func _on_pong(b: Dictionary) -> void:
	if not is_guest() or int(b.get("id", 0)) != my_id:
		return
	_guest_ping_ms = float(Time.get_ticks_msec() - int(b.get("t", 0)))
	if lobby_members.has(host_id):
		lobby_members[host_id]["ping_ms"] = _guest_ping_ms
		ping_updated.emit(host_id, {"ping_ms": _guest_ping_ms})

func _process(_delta: float) -> void:
	if _reconnecting:
		_try_reconnect()
	if _poll_mode:
		_poll_transport_poll()
	elif _ws != null:
		_poll_ws()
	if not connected:
		return
	var now_p := Time.get_ticks_msec()
	if _pending_start_resend_ms > 0 and now_p >= _pending_start_resend_ms:
		_pending_start_resend_ms = now_p + 500
		if not _start_acked and String(_pending_start_packet.get("code", "")) == room_code:
			_broadcast("start_cmd", _pending_start_packet)
		else:
			_pending_start_resend_ms = 0
			_pending_start_packet = {}
	var now := Time.get_ticks_msec()
	if is_host():
		if now >= _heartbeat_ms:
			_heartbeat_ms = now + 25000
			_send_phoenix(_topic, "heartbeat", {}, "")
		if not in_run and now >= _lobby_keepalive_ms:
			_lobby_keepalive_ms = now + 4000
			_send_lobby_state()
		if not in_run and now - room_created_ms > ROOM_TTL_MS and lobby_members.size() <= 1:
			status_text = "ROOM EXPIRED"
			leave()
			return
	elif is_guest() and in_run and now - last_snapshot_ms > 8000:
		in_run = false
		host_left.emit()
