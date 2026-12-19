extends Control
## PARTY CO-OP - host or join a two-player run over Supabase Realtime.
## Talks only to the Net autoload: create a room (code shown large), type a
## code to join, read the roster, mark ready, start. When the host starts,
## both machines leave for the arena scene.

signal closed

const UiKit := preload("res://scripts/ui/ui_kit.gd")

const C_BG := Color("#0b131a")
const C_EDGE := Color(0.30, 0.74, 0.55, 0.55)
const C_ACCENT := Color("#4ee0a2")
const C_GOLD := Color("#f2c14e")
const C_TEXT := Color(0.91, 0.95, 1.0)
const C_MUTED := Color(0.52, 0.63, 0.72)
const C_DIM := Color(0.36, 0.45, 0.55)

var name_field: LineEdit
var code_field: LineEdit
var relay_field: LineEdit
var relay_apply_button: Button
var host_button: Button
var join_button: Button
var leave_button: Button
var ready_button: Button
var start_button: Button
var close_button: Button
var room_label: Label
var status_label: Label
var error_label: Label
var roster_box: VBoxContainer
var hint_label: Label
var _closed := false
var _leaving_for_run := false
var _copied_flash := 0.0
var _ready_on := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.get_theme()
	_build()
	Net.lobby_changed.connect(_refresh)
	Net.status_changed.connect(_refresh)
	Net.error_occurred.connect(_on_error)
	Net.connected_changed.connect(_refresh)
	Net.run_started_host.connect(_on_run_started_host)
	Net.run_started_guest.connect(_on_run_started_guest)
	Net.host_left.connect(_on_host_left)
	_fill_name()
	relay_field.text = Net.relay_url
	_refresh()


func _fill_name() -> void:
	var nm := ""
	if Online != null and Online.has_method("current_name"):
		nm = String(Online.current_name())
	if nm.is_empty():
		nm = String(SaveManager.data.get("online_name", ""))
	name_field.text = nm if not nm.is_empty() else "SURVIVOR"


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------
func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.03, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 560)
	panel.add_theme_stylebox_override("panel", UiKit.box(C_BG, C_EDGE, 18, 2, 24, 18))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	# Header ----------------------------------------------------------------
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	head.add_child(UiKit.label("PARTY CO-OP  |  TWO SURVIVORS, ONE ARENA", 18, C_TEXT))
	var spacer0 := Control.new()
	spacer0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer0)
	status_label = UiKit.label("OFFLINE", 9, C_GOLD)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(status_label)

	var note := UiKit.wrapped("Both players play the same run together: the host simulates the arena and the guest fights inside it. Share the room code with your friend. Each machine keeps its own save and banks its own rewards.", 10, C_MUTED)
	box.add_child(note)

	# Name ------------------------------------------------------------------
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	box.add_child(name_row)
	name_row.add_child(UiKit.label("YOUR NAME", 9, C_MUTED))
	name_field = LineEdit.new()
	name_field.max_length = 20
	name_field.placeholder_text = "2-20 characters"
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_field.custom_minimum_size = Vector2(0, 30)
	name_row.add_child(name_field)

	# Host / join -----------------------------------------------------------
	var room_row := HBoxContainer.new()
	room_row.add_theme_constant_override("separation", 8)
	box.add_child(room_row)
	host_button = _button("HOST A ROOM", _on_host, Vector2(150, 34))
	room_row.add_child(host_button)
	var join_lbl := UiKit.label("OR JOIN:", 9, C_MUTED)
	room_row.add_child(join_lbl)
	code_field = LineEdit.new()
	code_field.max_length = 5
	code_field.placeholder_text = "CODE"
	code_field.custom_minimum_size = Vector2(110, 30)
	code_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_field.text_changed.connect(_on_code_changed)
	room_row.add_child(code_field)
	join_button = _button("JOIN ROOM", _on_join, Vector2(124, 34))
	room_row.add_child(join_button)
	var spacer1 := Control.new()
	spacer1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_row.add_child(spacer1)
	leave_button = _button("LEAVE", _on_leave, Vector2(92, 34))
	room_row.add_child(leave_button)

	# Relay ---------------------------------------------------------------
	# Optional: some school/work filters block *.supabase.co. A relay on an
	# allowed host name carries the same co-op traffic (see relay/server.js).
	var relay_row := HBoxContainer.new()
	relay_row.add_theme_constant_override("separation", 8)
	box.add_child(relay_row)
	relay_row.add_child(UiKit.label("RELAY URL", 9, C_MUTED))
	relay_field = LineEdit.new()
	relay_field.placeholder_text = "optional - wss://your-relay-host (if a blocker stops co-op)"
	relay_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	relay_field.custom_minimum_size = Vector2(0, 28)
	relay_field.tooltip_text = "If a school/network filter blocks supabase.co, run or deploy relay/server.js and paste its wss:// address here (e.g. wss://rng-coop-relay.onrender.com). Leave blank to connect directly."
	relay_row.add_child(relay_field)
	relay_apply_button = _button("USE", _on_relay_apply, Vector2(70, 28))
	relay_row.add_child(relay_apply_button)

	# Room code -------------------------------------------------------------
	room_label = UiKit.label("", 26, C_GOLD)
	room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(room_label)
	hint_label = UiKit.label("", 10, C_MUTED)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint_label)

	# Roster ----------------------------------------------------------------
	var roster_panel := PanelContainer.new()
	roster_panel.custom_minimum_size = Vector2(0, 208)
	roster_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_panel.add_theme_stylebox_override("panel", UiKit.box(Color(0.04, 0.06, 0.09), Color(1, 1, 1, 0.08), 12, 1, 16, 10))
	box.add_child(roster_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roster_panel.add_child(scroll)
	roster_box = VBoxContainer.new()
	roster_box.add_theme_constant_override("separation", 6)
	roster_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(roster_box)

	# Actions ---------------------------------------------------------------
	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 8)
	box.add_child(act)
	ready_button = _button("READY UP", _on_ready, Vector2(160, 38))
	act.add_child(ready_button)
	start_button = _button("START RUN", _on_start, Vector2(180, 38))
	act.add_child(start_button)
	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act.add_child(spacer2)
	close_button = _button("CLOSE", _close, Vector2(110, 38))
	act.add_child(close_button)

	error_label = UiKit.wrapped("", 10, Color("#ff8787"))
	box.add_child(error_label)


func _button(text: String, cb: Callable, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_stylebox_override("normal", UiKit.box(Color(0.07, 0.11, 0.15), Color(1, 1, 1, 0.10), 9, 1, 10, 5))
	b.add_theme_stylebox_override("hover", UiKit.box(Color(0.10, 0.16, 0.21), C_ACCENT, 9, 1, 10, 5))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color(0.05, 0.10, 0.09), C_ACCENT, 9, 2, 10, 5))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, Color(C_ACCENT.r, C_ACCENT.g, C_ACCENT.b, 0.9), 9, 2, 10, 5))
	b.add_theme_stylebox_override("disabled", UiKit.box(Color(0.05, 0.07, 0.09), Color(1, 1, 1, 0.05), 9, 1, 10, 5))
	b.pressed.connect(cb)
	return b


# ---------------------------------------------------------------------------
# Actions
# ---------------------------------------------------------------------------
func _on_code_changed(_t: String) -> void:
	# Uppercase + strip anything outside the code alphabet as the player types.
	var clean := Net.sanitize_code(code_field.text)
	if clean != code_field.text:
		code_field.text = clean
		code_field.caret_column = clean.length()


func _on_relay_apply() -> void:
	var raw := relay_field.text.strip_edges()
	var norm := Net.normalize_relay_url(raw)
	if raw != "" and norm == "":
		_on_error("Relay URL must look like wss://your-relay-host (or https://...).")
		return
	error_label.text = ""
	Net.set_relay_url(raw)
	relay_field.text = Net.relay_url
	_on_error("Relay set: co-op will connect through %s" % Net.relay_url if Net.relay_url != "" else "Relay cleared: co-op will connect directly.")
	_refresh()


func _on_host() -> void:
	error_label.text = ""
	if not Net.auto_enabled():
		_on_error("Online co-op is disabled in this build.")
		return
	# Whatever is typed in the relay field is the relay for this connection.
	Net.set_relay_url(relay_field.text)
	var nm := name_field.text.strip_edges()
	if nm.is_empty():
		nm = "SURVIVOR"
	_ready_on = true
	Net.host_room("", nm, GameState.meta_effects(), GameState.selected_pact())
	_refresh()


func _on_join() -> void:
	error_label.text = ""
	if not Net.auto_enabled():
		_on_error("Online co-op is disabled in this build.")
		return
	var code := Net.sanitize_code(code_field.text)
	if code.length() != 5:
		_on_error("Enter the 5-character room code.")
		return
	Net.set_relay_url(relay_field.text)
	var nm := name_field.text.strip_edges()
	if nm.is_empty():
		nm = "SURVIVOR"
	_ready_on = false
	Net.join_room(code, nm, GameState.meta_effects(), GameState.selected_pact())
	_refresh()


func _on_leave() -> void:
	_ready_on = false
	Net.leave()
	error_label.text = ""
	_refresh()


func _on_ready() -> void:
	_ready_on = not _ready_on
	Net.set_ready(_ready_on)
	_refresh()


func _on_start() -> void:
	error_label.text = ""
	if Net.is_host():
		if not Net.host_start():
			_on_error("Wait for your partner to READY UP first.")
			return
		# run_started_host signal fires and takes both machines into the arena.


func _on_run_started_host() -> void:
	_leaving_for_run = true
	var data: Dictionary = Net._last_start
	GameState.coop_start = {
		"host": true, "guest_id": int(Net.guest_id), "seed": int(data.get("seed", 0)),
		"biome": String(data.get("biome", "")), "players": data.get("players", {}),
	}
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _on_run_started_guest(data: Dictionary) -> void:
	_leaving_for_run = true
	GameState.coop_start = {
		"host": false, "guest_id": Net.my_id, "seed": int(data.get("seed", 0)),
		"biome": String(data.get("biome", "")), "players": data.get("players", {}),
	}
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _on_host_left() -> void:
	if _leaving_for_run:
		return
	error_label.text = "The host closed the room."
	_ready_on = false
	_refresh()


func _on_error(text: String) -> void:
	error_label.text = text


# ---------------------------------------------------------------------------
# Refresh
# ---------------------------------------------------------------------------
func _refresh() -> void:
	if not is_inside_tree():
		return
	var connected := Net.connected
	var in_room := Net.active and connected
	host_button.disabled = in_room or Net.connecting
	join_button.disabled = in_room or Net.connecting
	code_field.editable = not in_room and not Net.connecting
	leave_button.disabled = not Net.active
	ready_button.visible = Net.is_guest() and in_room
	start_button.visible = Net.is_host() and in_room
	var guest := Net.guest_member()
	var guest_ready := not guest.is_empty() and bool(guest.get("ready", false))
	start_button.disabled = not (Net.is_host() and in_room and (guest.is_empty() or guest_ready))
	ready_button.text = "UNREADY" if _ready_on else "READY UP"
	status_label.text = Net.status_text if not Net.status_text.is_empty() else ("OFFLINE" if not Net.active else "CONNECTING...")
	if in_room and not Net.room_code.is_empty():
		room_label.text = "ROOM CODE:  %s" % Net.room_code
	else:
		room_label.text = ""
	if Net.is_host() and in_room:
		hint_label.text = "Share this code with your friend, then start when they are READY." if not guest_ready else "Your partner is ready - START RUN when you are."
	elif Net.is_guest() and in_room:
		hint_label.text = "READY UP, then wait for the host to START RUN."
	elif Net.connecting:
		hint_label.text = "Connecting through the relay... (a free relay can take up to a minute to wake)" if Net.via_relay else "Connecting to the room..."
	else:
		hint_label.text = "HOST A ROOM to create a code, or type a friend's code and JOIN."
	# Roster rows.
	for c in roster_box.get_children():
		c.queue_free()
	if not in_room:
		var empty := UiKit.label("No room yet." if not Net.connecting else "Connecting...", 11, C_DIM)
		roster_box.add_child(empty)
		return
	var ids: Array = Net.lobby_members.keys()
	ids.sort()
	for id in ids:
		var m: Dictionary = Net.lobby_members[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var me := int(id) == int(Net.my_id)
		var tag := ("HOST" if int(id) == 1 else "GUEST") + ("  (YOU)" if me else "")
		var nm := UiKit.label(String(m.get("name", "SURVIVOR")).to_upper(), 13, C_TEXT if me else Color(0.8, 0.88, 0.95))
		nm.custom_minimum_size = Vector2(260, 0)
		row.add_child(nm)
		var tag_lbl := UiKit.label(tag, 9, C_MUTED)
		tag_lbl.custom_minimum_size = Vector2(150, 0)
		row.add_child(tag_lbl)
		var ready_txt := "READY" if bool(m.get("ready", false)) else "NOT READY"
		var ready_col := C_ACCENT if bool(m.get("ready", false)) else C_DIM
		row.add_child(UiKit.label(ready_txt, 10, ready_col))
		roster_box.add_child(row)
	if ids.size() < 2:
		var free_slot := UiKit.label("Waiting for a partner to join...", 11, C_DIM)
		roster_box.add_child(free_slot)


func _process(delta: float) -> void:
	if _copied_flash > 0.0:
		_copied_flash -= delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _close() -> void:
	if _closed:
		return
	_closed = true
	if not _leaving_for_run and Net.active and not Net.in_run:
		Net.leave()
	closed.emit()
	queue_free()
