extends Control
## ONLINE - global Daily / Descent ladder and cloud save panel.
## Reads and writes only through the Online autoload (Supabase RPCs). Every
## action is best-effort: with no connection the panel says so and the local
## game keeps working untouched.

signal closed

const UiKit := preload("res://scripts/ui/ui_kit.gd")

const C_BG := Color("#0b131a")
const C_EDGE := Color(0.30, 0.74, 0.55, 0.55)
const C_ACCENT := Color("#4ee0a2")
const C_GOLD := Color("#f2c14e")
const C_TEXT := Color(0.91, 0.95, 1.0)
const C_MUTED := Color(0.52, 0.63, 0.72)
const C_DIM := Color(0.36, 0.45, 0.55)

var board := "daily"
var name_field: LineEdit
var name_button: Button
var daily_tab: Button
var descent_tab: Button
var refresh_button: Button
var info_label: Label
var rows_box: VBoxContainer
var empty_label: Label
var my_rank_label: Label
var status_label: Label
var stats_label: Label
var backup_button: Button
var restore_button: Button
var cloud_label: Label
var connection_label: Label
var _restore_armed_until := 0.0
var _closed := false
var _saving_name := false
var _cloud_busy := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.get_theme()
	_build()
	Online.status_changed.connect(_on_status_changed)
	Online.leaderboard_updated.connect(_on_leaderboard_updated)
	Online.my_rank_updated.connect(_on_my_rank_updated)
	Online.stats_updated.connect(_on_stats_updated)
	Online.cloud_updated.connect(_on_cloud_updated)
	Online.name_updated.connect(_on_name_updated)
	Online.submit_finished.connect(_on_submit_finished)
	_load_identity()
	_on_status_changed()
	_refresh_all()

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
	panel.custom_minimum_size = Vector2(860, 630)
	panel.add_theme_stylebox_override("panel", UiKit.box(C_BG, C_EDGE, 18, 2, 24, 18))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	# Header ----------------------------------------------------------------
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	head.add_child(UiKit.label("ONLINE  |  GLOBAL LADDER", 18, C_TEXT))
	var spacer0 := Control.new()
	spacer0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer0)
	connection_label = UiKit.label("CONNECTING...", 9, C_GOLD)
	connection_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(connection_label)
	var note := UiKit.wrapped("Finished runs are submitted automatically. Your device key keeps your name and cloud backup private; it never appears on the ladder.", 10, C_MUTED)
	box.add_child(note)

	# Name ------------------------------------------------------------------
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	box.add_child(name_row)
	name_row.add_child(UiKit.label("SURVIVOR NAME", 9, C_MUTED))
	name_field = LineEdit.new()
	name_field.max_length = Online.NAME_MAX
	name_field.placeholder_text = "2-20 characters"
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_field.custom_minimum_size = Vector2(0, 30)
	name_row.add_child(name_field)
	name_button = _button("SAVE NAME", _on_save_name, Vector2(124, 30))
	name_row.add_child(name_button)

	# Board tabs ------------------------------------------------------------
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	box.add_child(tabs)
	daily_tab = _button("TODAY'S DAILY", func(): _set_board(Online.BOARD_DAILY), Vector2(180, 32))
	descent_tab = _button("ALL-TIME DESCENT", func(): _set_board(Online.BOARD_DESCENT), Vector2(200, 32))
	tabs.add_child(daily_tab)
	tabs.add_child(descent_tab)
	var spacer1 := Control.new()
	spacer1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer1)
	refresh_button = _button("REFRESH", func(): _refresh_all(), Vector2(110, 32))
	tabs.add_child(refresh_button)

	info_label = UiKit.label("", 10, C_GOLD)
	box.add_child(info_label)

	# Leaderboard table -----------------------------------------------------
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.05), 6, 1, 8, 3))
	box.add_child(header_panel)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 6)
	header_panel.add_child(header_row)
	header_row.add_child(_cell("RANK", 46, 9, C_MUTED))
	header_row.add_child(_cell("SURVIVOR", 0, 9, C_MUTED, false, true))
	header_row.add_child(_cell("RATING", 100, 9, C_MUTED, true))
	header_row.add_child(_cell("RUN", 190, 9, C_MUTED))
	header_row.add_child(_cell("SOULS", 96, 9, C_MUTED, true))
	header_row.add_child(_cell("TIME", 56, 9, C_MUTED, true))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 236)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	rows_box = VBoxContainer.new()
	rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_box.add_theme_constant_override("separation", 3)
	scroll.add_child(rows_box)
	empty_label = UiKit.label("Loading the ladder...", 11, C_MUTED)
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_label.custom_minimum_size = Vector2(0, 40)
	rows_box.add_child(empty_label)

	my_rank_label = UiKit.label("", 11, C_ACCENT)
	my_rank_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(my_rank_label)

	# Cloud save ------------------------------------------------------------
	var cloud_row := HBoxContainer.new()
	cloud_row.add_theme_constant_override("separation", 8)
	box.add_child(cloud_row)
	cloud_row.add_child(UiKit.label("CLOUD SAVE", 9, C_MUTED))
	backup_button = _button("BACK UP SAVE", _on_backup, Vector2(150, 30))
	restore_button = _button("RESTORE FROM CLOUD", _on_restore, Vector2(200, 30))
	cloud_row.add_child(backup_button)
	cloud_row.add_child(restore_button)
	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cloud_row.add_child(spacer2)
	cloud_label = UiKit.label("", 9, C_MUTED)
	cloud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cloud_row.add_child(cloud_label)

	status_label = UiKit.wrapped("", 10, Color(0.62, 0.74, 0.80))
	status_label.custom_minimum_size = Vector2(0, 32)
	box.add_child(status_label)

	# Footer ----------------------------------------------------------------
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	box.add_child(foot)
	stats_label = UiKit.label("", 9, C_MUTED)
	stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(stats_label)
	foot.add_child(_button("CLOSE", _close, Vector2(110, 34)))

func _button(text: String, cb: Callable, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 10)
	b.add_theme_stylebox_override("normal", UiKit.box(Color(0.07, 0.11, 0.15), Color(1, 1, 1, 0.10), 9, 1, 10, 4))
	b.add_theme_stylebox_override("hover", UiKit.box(Color(0.10, 0.16, 0.21), C_ACCENT, 9, 1, 10, 4))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color(0.05, 0.10, 0.09), C_ACCENT, 9, 2, 10, 4))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, Color(C_ACCENT.r, C_ACCENT.g, C_ACCENT.b, 0.9), 9, 2, 10, 4))
	b.add_theme_stylebox_override("disabled", UiKit.box(Color(0.05, 0.07, 0.09), Color(1, 1, 1, 0.05), 9, 1, 10, 4))
	b.pressed.connect(cb)
	return b

func _cell(text: String, width: float, size: int, color: Color, right: bool = false, expand: bool = false) -> Label:
	var l := UiKit.label(text, size, color)
	if width > 0.0:
		l.custom_minimum_size = Vector2(width, 0)
	l.clip_text = true
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if right:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l

# ---------------------------------------------------------------------------
# Data flow
# ---------------------------------------------------------------------------
func _load_identity() -> void:
	var id := Online.ensure_identity()
	name_field.text = String(id.get("name", ""))

func _set_status(text: String, color: Color = Color(0.62, 0.74, 0.80)) -> void:
	if status_label != null:
		status_label.text = text
		status_label.add_theme_color_override("font_color", color)

func _refresh_all() -> void:
	_set_board_buttons()
	_render_board()
	_render_cloud()
	_render_stats()
	Online.touch_presence()
	Online.refresh_stats()
	Online.fetch_leaderboard(board)
	Online.fetch_my_rank(board)
	if _board_key_now().is_empty() or not Online.leaderboards.has(_board_key_now()):
		_set_status("Loading the global ladder...")

func _board_key_now() -> String:
	return board + "|" + (DailyRun.today() if board == Online.BOARD_DAILY else "")

func _set_board(which: String) -> void:
	if which == board:
		return
	board = which
	_set_board_buttons()
	_disarm_restore()
	Online.fetch_leaderboard(board)
	Online.fetch_my_rank(board)
	_render_board()
	_set_status("Loading %s..." % ("today's Daily" if board == Online.BOARD_DAILY else "the all-time Descent"))

func _set_board_buttons() -> void:
	_tab_look(daily_tab, board == Online.BOARD_DAILY)
	_tab_look(descent_tab, board == Online.BOARD_DESCENT)

func _tab_look(b: Button, active: bool) -> void:
	if active:
		b.add_theme_stylebox_override("normal", UiKit.box(Color(0.09, 0.24, 0.18), C_ACCENT, 9, 1, 10, 4))
		b.add_theme_color_override("font_color", Color(0.86, 1.0, 0.92))
	else:
		b.add_theme_stylebox_override("normal", UiKit.box(Color(0.07, 0.11, 0.15), Color(1, 1, 1, 0.10), 9, 1, 10, 4))
		b.add_theme_color_override("font_color", C_MUTED)

func _render_board() -> void:
	if rows_box == null:
		return
	var data: Dictionary = Online.cached_leaderboard(board)
	var entries: Array = data.get("entries", []) if typeof(data.get("entries", [])) == TYPE_ARRAY else []
	for child in rows_box.get_children():
		rows_box.remove_child(child)
		child.queue_free()
	if entries.is_empty():
		empty_label = UiKit.label("No runs on this board yet - be the first!", 11, C_MUTED)
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_label.custom_minimum_size = Vector2(0, 44)
		rows_box.add_child(empty_label)
	else:
		var idx := 0
		for item in entries:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			_add_entry_row(item, idx)
			idx += 1
	var today := String(data.get("day", DailyRun.today()))
	var total := int(data.get("total", entries.size()))
	if board == Online.BOARD_DAILY:
		info_label.text = "TODAY'S DAILY  |  %s UTC  |  %d on the board  |  Top %d" % [today, total, Online.TOP_LIMIT]
	else:
		info_label.text = "ALL-TIME DESCENT  |  best run per survivor  |  %d on the board  |  Top %d" % [total, Online.TOP_LIMIT]
	_render_my_rank()

func _add_entry_row(item: Dictionary, idx: int) -> void:
	var rp := PanelContainer.new()
	var bg := Color(1, 1, 1, 0.032) if idx % 2 == 0 else Color(1, 1, 1, 0.014)
	rp.add_theme_stylebox_override("panel", UiKit.box(bg, Color(1, 1, 1, 0.04), 6, 1, 8, 3))
	rows_box.add_child(rp)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	rp.add_child(row)
	var rank := int(item.get("rank", idx + 1))
	var rank_col := C_GOLD if rank == 1 else (Color(0.80, 0.86, 0.92) if rank == 2 else (Color(0.80, 0.62, 0.42) if rank == 3 else C_DIM))
	row.add_child(_cell("#%d" % rank, 46, 11, rank_col))
	row.add_child(_cell(String(item.get("name", "Survivor")), 0, 12, C_TEXT, false, true))
	row.add_child(_cell(_fmt(int(item.get("score", 0))), 100, 12, C_GOLD, true))
	var cleared := bool(item.get("cleared", false))
	var act := int(item.get("act", 1))
	var wave := int(item.get("wave", 1))
	var threat := int(item.get("threat", 0))
	var run_text := ("CLEAR  A%d" % act) if cleared else ("A%d  W%d" % [act, wave])
	if threat > 0:
		run_text += "  T%d" % threat
	row.add_child(_cell(run_text, 190, 10, C_ACCENT if cleared else Color(0.66, 0.80, 0.72)))
	row.add_child(_cell(_fmt(int(item.get("souls", 0))), 96, 11, Color(0.82, 0.88, 0.96), true))
	row.add_child(_cell(_fmt_time(int(item.get("duration_s", 0))), 56, 10, C_MUTED, true))

func _render_my_rank() -> void:
	if my_rank_label == null:
		return
	var mine: Dictionary = Online.cached_my_rank(board)
	var entry = mine.get("entry", null)
	if typeof(entry) != TYPE_DICTIONARY:
		my_rank_label.text = "YOUR BEST: no run on this board yet." if not mine.is_empty() else "YOUR BEST: loading..."
		my_rank_label.add_theme_color_override("font_color", C_MUTED)
		return
	var rank := int(mine.get("rank", 0))
	var total := int(mine.get("total", 0))
	var run_text := "CLEAR A%d" % int(entry.get("act", 1)) if bool(entry.get("cleared", false)) else "ACT %d WAVE %d" % [int(entry.get("act", 1)), int(entry.get("wave", 1))]
	if int(entry.get("threat", 0)) > 0:
		run_text += " T%d" % int(entry.get("threat", 0))
	my_rank_label.text = "YOUR BEST: #%d of %d  |  %s  |  %s  |  %s SOULS" % [
		rank, total, String(entry.get("name", "")), run_text, _fmt(int(entry.get("souls", 0)))]
	my_rank_label.add_theme_color_override("font_color", C_ACCENT)

func _render_cloud() -> void:
	if cloud_label == null:
		return
	var ts := Online.last_backup_at()
	if ts > 0:
		cloud_label.text = "Last backup: %s" % _fmt_stamp(ts)
	else:
		cloud_label.text = "No backup from this device yet"

func _render_stats() -> void:
	if stats_label == null:
		return
	if Online.stats.is_empty():
		stats_label.text = "Runs stay local when offline and sync when you reconnect."
		return
	var s := Online.stats
	stats_label.text = "%d SURVIVORS  |  %d ACTIVE  |  %d RUNS  |  %d DAILY TODAY" % [
		int(s.get("players", 0)), int(s.get("active", 0)), int(s.get("runs", 0)), int(s.get("daily_entries", 0))]

# ---------------------------------------------------------------------------
# Signal handlers
# ---------------------------------------------------------------------------
func _on_status_changed() -> void:
	if connection_label == null:
		return
	if Online.connected:
		connection_label.text = "ONLINE"
		connection_label.add_theme_color_override("font_color", C_ACCENT)
	elif Online.last_error.is_empty():
		connection_label.text = "CONNECTING..."
		connection_label.add_theme_color_override("font_color", C_GOLD)
	else:
		connection_label.text = "OFFLINE"
		connection_label.add_theme_color_override("font_color", Color("#ff7b85"))
		_set_status("Could not reach the online ladder (%s). Local play and saves are unaffected." % Online.last_error, Color("#ffb3ba"))

func _on_leaderboard_updated(b: String, d: String, _data: Dictionary) -> void:
	var want_day := DailyRun.today() if board == Online.BOARD_DAILY else ""
	if b == board and d == want_day and is_inside_tree():
		_render_board()
		_set_status("Ladder updated.")

func _on_my_rank_updated(b: String, d: String, _data: Dictionary) -> void:
	var want_day := DailyRun.today() if board == Online.BOARD_DAILY else ""
	if b == board and d == want_day and is_inside_tree():
		_render_my_rank()

func _on_stats_updated(_data: Dictionary) -> void:
	if is_inside_tree():
		_render_stats()

func _on_submit_finished(_b: String, _data: Dictionary) -> void:
	pass

func _on_name_updated(ok: bool, data: Dictionary) -> void:
	_saving_name = false
	if name_button != null:
		name_button.disabled = false
	if ok and bool(data.get("ok", false)):
		name_field.text = Online.current_name()
		_set_status("Saved. Future runs are submitted as %s." % name_field.text, C_ACCENT)
		Online.fetch_leaderboard(board)
		Online.fetch_my_rank(board)
	else:
		var err := String(data.get("error", Online.last_error))
		if err.is_empty():
			err = "network"
		_set_status("Name was not saved (%s)." % err, Color("#ffb3ba"))

func _on_cloud_updated(kind: String, result: Dictionary) -> void:
	_cloud_busy = false
	if backup_button != null:
		backup_button.disabled = false
	if restore_button != null:
		restore_button.disabled = false
	_disarm_restore()
	var ok := bool(result.get("ok", false))
	Online.refresh_stats()
	if kind == "backup":
		if ok:
			Online.touch_presence()
			_set_status("Cloud backup saved (%d bytes)." % int(result.get("size_bytes", 0)), C_ACCENT)
			_render_cloud()
		else:
			_set_status("Cloud backup failed (%s)." % String(result.get("error", "network")), Color("#ffb3ba"))
	else:
		if ok:
			Online.touch_presence()
			_set_status("Cloud save restored. Close this panel to see the restored progress.", C_ACCENT)
			_render_cloud()
		else:
			var err2 := String(result.get("error", "network"))
			if err2.is_empty():
				err2 = "network"
			if err2 == "not_found":
				_set_status("No cloud backup exists for this device yet.", C_GOLD)
			else:
				_set_status("Cloud restore failed (%s)." % err2, Color("#ffb3ba"))

# ---------------------------------------------------------------------------
# Actions
# ---------------------------------------------------------------------------
func _on_save_name() -> void:
	if _saving_name:
		return
	var nm := Online.clean_name(name_field.text)
	if nm.length() < Online.NAME_MIN:
		_set_status("Pick a name between 2 and 20 characters.", C_GOLD)
		return
	name_field.text = nm
	_saving_name = true
	name_button.disabled = true
	_disarm_restore()
	_set_status("Saving name...")
	Online.save_name(nm)

func _on_backup() -> void:
	if _cloud_busy:
		return
	_cloud_busy = true
	backup_button.disabled = true
	restore_button.disabled = true
	_disarm_restore()
	_set_status("Uploading cloud backup...")
	Online.cloud_backup()

func _on_restore() -> void:
	if _cloud_busy:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now > _restore_armed_until:
		restore_button.text = "CONFIRM RESTORE"
		_restore_armed_until = now + 6.0
		_set_status("Restore REPLACES your local save with the cloud copy (a .bak is kept). Click CONFIRM RESTORE to continue.", C_GOLD)
		return
	_disarm_restore()
	_cloud_busy = true
	backup_button.disabled = true
	restore_button.disabled = true
	_set_status("Downloading cloud save...")
	Online.cloud_restore()

func _disarm_restore() -> void:
	_restore_armed_until = 0.0
	if restore_button != null:
		restore_button.text = "RESTORE FROM CLOUD"

func _process(_delta: float) -> void:
	if _restore_armed_until > 0.0 and Time.get_ticks_msec() / 1000.0 > _restore_armed_until:
		_disarm_restore()
		_set_status("Restore cancelled.")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()

func _close() -> void:
	if _closed:
		return
	_closed = true
	closed.emit()
	queue_free()

# ---------------------------------------------------------------------------
# Formatting
# ---------------------------------------------------------------------------
func _fmt(n: int) -> String:
	var neg := n < 0
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	out = s + out
	return ("-" if neg else "") + out

func _fmt_time(seconds: int) -> String:
	var s := maxi(0, seconds)
	return "%d:%02d" % [s / 60, s % 60]

func _fmt_stamp(unix: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(unix)
	return "%04d-%02d-%02d %02d:%02d UTC" % [int(d.year), int(d.month), int(d.day), int(d.hour), int(d.minute)]
