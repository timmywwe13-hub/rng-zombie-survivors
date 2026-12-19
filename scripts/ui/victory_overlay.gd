extends Control
## v1.9 - the Descent clear panel. Clearing Act IV is a milestone, not a forced
## ending: the player can bank the run or continue into Endless.

signal continue_requested
signal end_requested
signal menu_requested

var _results: Dictionary = {}

func setup(results: Dictionary, auto_continue: bool = false) -> void:
	_results = results.duplicate(true)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.get_theme()
	_build()
	if auto_continue:
		call_deferred("_auto")

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.02, 0.04, 0.94)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 430)
	panel.add_theme_stylebox_override("panel", UiKit.box(Color("#0c121a"), UiKit.GOLD.darkened(0.25), 18, 2, 28, 26))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var kicker := Label.new()
	kicker.text = "THE DESCENT"
	kicker.add_theme_font_size_override("font_size", 13)
	kicker.add_theme_color_override("font_color", UiKit.GOLD)
	box.add_child(kicker)
	var title := Label.new()
	title.text = "SUNLESS"
	title.add_theme_font_size_override("font_size", 44)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Act IV is clear. The Hollow Sun is out.\nBank the run to submit it to the global ladder."
	sub.add_theme_color_override("font_color", UiKit.MUTED)
	box.add_child(sub)
	var stats := Label.new()
	stats.text = "Threat %d   ·   Wave %d   ·   %d Souls in the run\nClear bonus +%d   ·   %d Contracts   ·   %d Boons" % [
		int(_results.get("threat", 0)), int(_results.get("wave", 40)),
		int(_results.get("run_souls", 0)), int(_results.get("clear_bonus", Balance.CLEAR_SOUL_BONUS)),
		int(_results.get("contracts", 0)), int(_results.get("boons", 0))]
	stats.add_theme_font_size_override("font_size", 17)
	box.add_child(stats)
	if not String(_results.get("daily_share", "")).is_empty():
		var share := Label.new()
		share.text = String(_results.daily_share)
		share.add_theme_color_override("font_color", UiKit.CYAN)
		box.add_child(share)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	var cont := Button.new()
	cont.text = "CONTINUE INTO ENDLESS"
	cont.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cont.custom_minimum_size = Vector2(0, 52)
	cont.pressed.connect(func(): continue_requested.emit())
	buttons.add_child(cont)
	var end := Button.new()
	end.text = "BANK RUN"
	end.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end.custom_minimum_size = Vector2(0, 52)
	end.pressed.connect(func(): end_requested.emit())
	buttons.add_child(end)
	var menu := Button.new()
	menu.text = "MAIN MENU"
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.custom_minimum_size = Vector2(0, 52)
	menu.pressed.connect(func(): menu_requested.emit())
	buttons.add_child(menu)

func _auto() -> void:
	await get_tree().process_frame
	if is_inside_tree():
		continue_requested.emit()
