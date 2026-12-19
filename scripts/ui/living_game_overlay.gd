extends Control
## v2.0 LIVING GAME (offline) - one overlay with the three local tools:
##   BACKUP  export the save as a checksummed document and import one back;
##   CODES   turn the current lobby settings into a challenge code, or paste one
##           in and run it;
##   ARCHIVE the local calendar of past Daily dates and their bests.
## Everything is local. Nothing here makes a network call.

signal closed

const UiKit := preload("res://scripts/ui/ui_kit.gd")
const LivingGame := preload("res://data/living_game.gd")

var export_field: LineEdit
var import_field: LineEdit
var code_field: LineEdit
var run_code_field: LineEdit
var status_label: Label
var archive_list: ItemList
var _base_y := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	build()

func build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.03, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := Panel.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(680, 560)
	add_child(panel)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 20; box.offset_top = 16; box.offset_right = -20; box.offset_bottom = -16
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	box.add_child(_heading("LIVING GAME  ·  OFFLINE"))
	box.add_child(_note("Back up your save, share a run as a code, replay a Daily you missed. No account, no server."))

	# ---------------------------------------------------------------- BACKUP
	box.add_child(_subheading("BACKUP"))
	export_field = _readout()
	box.add_child(export_field)
	var export_row := HBoxContainer.new()
	export_row.add_theme_constant_override("separation", 8)
	export_row.add_child(_button("COPY JSON", func(): _copy(export_field.text, "JSON copied.")))
	export_row.add_child(_button("COPY BASE64", func():
		export_field.text = SaveManager.export_text(true)
		_copy(export_field.text, "Base64 copied.")))
	export_row.add_child(_button("MAKE JSON", func(): export_field.text = SaveManager.export_text(false)))
	box.add_child(export_row)

	import_field = _field("Paste a save file or base64 code, then Preview")
	box.add_child(import_field)
	var import_row := HBoxContainer.new()
	import_row.add_theme_constant_override("separation", 8)
	import_row.add_child(_button("PREVIEW", _on_preview))
	import_row.add_child(_button("IMPORT", _on_import))
	box.add_child(import_row)

	# ---------------------------------------------------------------- CODES
	box.add_child(_subheading("CHALLENGE CODES"))
	code_field = _readout()
	box.add_child(code_field)
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 8)
	code_row.add_child(_button("MAKE CODE FROM LOBBY", _on_make_code))
	code_row.add_child(_button("COPY CODE", func(): _copy(code_field.text, "Code copied.")))
	box.add_child(code_row)
	run_code_field = _field("Paste a challenge code, then Preview")
	box.add_child(run_code_field)
	var run_row := HBoxContainer.new()
	run_row.add_theme_constant_override("separation", 8)
	run_row.add_child(_button("PREVIEW CODE", _on_preview_code))
	run_row.add_child(_button("START RUN WITH CODE", _on_start_code))
	box.add_child(run_row)

	# ---------------------------------------------------------------- ARCHIVE
	box.add_child(_subheading("DAILY ARCHIVE  ·  LOCAL RECORD"))
	archive_list = ItemList.new()
	archive_list.custom_minimum_size = Vector2(0, 150)
	archive_list.add_theme_constant_override("v_item_separator", 2)
	box.add_child(archive_list)
	var arch_row := HBoxContainer.new()
	arch_row.add_theme_constant_override("separation", 8)
	arch_row.add_child(_button("REPLAY SELECTED", _on_replay))
	arch_row.add_child(_button("CLOSE", func(): closed.emit(); queue_free()))
	box.add_child(arch_row)

	status_label = UiKit.label("", 8, Color(0.62, 0.74, 0.80))
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(0, 30)
	box.add_child(status_label)
	_refresh_archive()

func _heading(t: String) -> Label:
	var l := UiKit.label(t, 15, Color(0.92, 0.96, 1.0))
	return l

func _subheading(t: String) -> Label:
	return UiKit.label(t, 10, Color(0.55, 0.72, 0.66))

func _note(t: String) -> Label:
	var l := UiKit.label(t, 8, Color(0.46, 0.58, 0.60))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _readout() -> LineEdit:
	var e := LineEdit.new()
	e.editable = false
	e.custom_minimum_size = Vector2(0, 26)
	e.placeholder_text = "—"
	return e

func _field(placeholder: String) -> LineEdit:
	var e := LineEdit.new()
	e.custom_minimum_size = Vector2(0, 26)
	e.placeholder_text = placeholder
	return e

func _button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.pressed.connect(cb)
	return b

func _copy(text: String, msg: String) -> void:
	if text.is_empty():
		_set_status("Nothing to copy yet.")
		return
	DisplayServer.clipboard_set(text)
	_set_status(msg)

func _set_status(msg: String) -> void:
	if status_label != null:
		status_label.text = msg

# ------------------------------------------------------------------ backup
func _on_preview() -> void:
	var res := SaveManager.preview_import(import_field.text)
	if not bool(res.get("ok", false)):
		_set_status("REJECTED: " + String(res.get("reason", "")))
		return
	var p: Dictionary = res.get("preview", {})
	_set_status("OK to import: %d souls · wave %d · %d runs · threat %d unlocked. Import replaces this save (a .bak is kept)." % [
		int(p.get("souls", 0)), int(p.get("highest_wave", 1)), int(p.get("total_runs", 0)), int(p.get("threat_unlocked", 0))])

func _on_import() -> void:
	var res := SaveManager.apply_import(import_field.text)
	if not bool(res.get("ok", false)):
		_set_status("REJECTED: " + String(res.get("reason", "")))
		return
	_set_status("Imported. Your save is now the imported one.")

# ------------------------------------------------------------------- codes
func _on_make_code() -> void:
	var seed_roll := RandomNumberGenerator.new()
	seed_roll.randomize()
	var config := {
		"seed": seed_roll.randi() & 0x7fffffff,
		"threat": clampi(int(GameState.selected_threat), 0, 10),
		"pact": String(SaveManager.data.get("selected_pact", "")),
		"biome": "frostline",
	}
	code_field.text = LivingGame.encode_code(config)
	_set_status("Code made. Anyone with this build can run the same seed, Threat and pact.")

func _on_preview_code() -> void:
	var res := LivingGame.decode_code(run_code_field.text)
	if not bool(res.get("ok", false)):
		_set_status("REJECTED: " + String(res.get("reason", "")))
		return
	var c: Dictionary = res.get("config", {})
	_set_status("OK: seed %d · threat %d · pact %s · biome %s." % [
		int(c.get("seed", 0)), int(c.get("threat", 0)),
		String(c.get("pact", "")) if not String(c.get("pact", "")).is_empty() else "none",
		String(c.get("biome", "")) if not String(c.get("biome", "")).is_empty() else "random"])

func _on_start_code() -> void:
	var res := LivingGame.decode_code(run_code_field.text)
	if not bool(res.get("ok", false)):
		_set_status("REJECTED: " + String(res.get("reason", "")))
		return
	GameState.forced_code = res.get("config", {})
	closed.emit()
	get_tree().change_scene_to_file("res://scenes/game.tscn")

# ----------------------------------------------------------------- archive
func _refresh_archive() -> void:
	archive_list.clear()
	var archive = SaveManager.data.get("descent", {}).get("daily_archive", {})
	if typeof(archive) != TYPE_DICTIONARY:
		archive = {}
	for date in LivingGame.past_dates(90):
		var rec = archive.get(date, null)
		var text: String = String(date)
		if typeof(rec) == TYPE_DICTIONARY:
			text += "   ·   best wave %d · %d souls%s" % [
				int(rec.get("best_wave", 0)), int(rec.get("best_souls", 0)),
				" · cleared" if bool(rec.get("cleared", false)) else ""]
		else:
			text += "   ·   not played"
		archive_list.add_item(text)

func _on_replay() -> void:
	var idx := archive_list.get_selected_items()
	if idx.is_empty():
		_set_status("Pick a date first.")
		return
	var date := String(archive_list.get_item_text(int(idx[0]))).substr(0, 10)
	GameState.forced_daily_date = date
	closed.emit()
	get_tree().change_scene_to_file("res://scenes/game.tscn")