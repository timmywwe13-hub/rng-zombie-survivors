extends Control
## SETTINGS - grouped options with a fixed header/footer and a scrolling body.

signal close_requested

const CreditsOverlayScript := preload("res://scripts/ui/credits_overlay.gd")

var embedded := false
var credits_overlay: Control = null
var cred_button: Button = null
var panel: PanelContainer
var scroll: ScrollContainer
var content: VBoxContainer
var confirm_layer: Control
var priority_box: VBoxContainer
var first_focus: Control = null

func _ready() -> void:
	UiKit.setup_menu_root(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiKit.get_theme()
	set_process_unhandled_input(true)
	_build()

func setup(is_embedded: bool = false) -> void:
	embedded = is_embedded
	if first_focus != null and is_inside_tree():
		first_focus.grab_focus()

func is_settings_menu() -> bool:
	return true

func _build() -> void:
	var touch := Mobile != null and Mobile.touch_ui
	var btn_h := 52.0 if touch else 44.0
	panel = UiKit.panel(Color("#0a111a"), Color(1, 1, 1, 0.10), 20, 30, 22)
	add_child(panel)
	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 12)
	panel.add_child(root_box)

	# Fixed header.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var head_text := VBoxContainer.new()
	head_text.add_theme_constant_override("separation", 2)
	head_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_text.add_child(UiKit.label("OPTIONS", 10, UiKit.ACCENT))
	head_text.add_child(UiKit.title("SETTINGS", 34))
	head_text.add_child(UiKit.muted("Changes apply immediately and are saved to this device.", 13))
	head.add_child(head_text)
	var close_x := UiKit.button("X", Vector2(52, 52) if touch else Vector2(38, 38), UiKit.MUTED)
	close_x.add_theme_font_size_override("font_size", 18 if touch else 14)
	close_x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_x.pressed.connect(_close)
	head.add_child(close_x)
	root_box.add_child(head)

	var rule := ColorRect.new()
	rule.color = Color(1, 1, 1, 0.07)
	rule.custom_minimum_size = Vector2(0, 1)
	root_box.add_child(rule)

	# Scrolling body.
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)

	var audio := _section("AUDIO", "Mix the soundtrack and effects.", content)
	var music := _slider_row(audio, "Music volume", "music_volume", 0.55, 0.0, 1.0, 0.01, true, true, false)
	first_focus = music
	_add_divider(audio)
	var track_row := HBoxContainer.new()
	track_row.add_theme_constant_override("separation", 8)
	var track_label := UiKit.label("Music track", 15)
	track_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track_row.add_child(track_label)
	var track_names := AudioManager.get_music_names()
	var track_buttons: Array[Button] = []
	# Named rather than a lambda: a multi-line lambda inside connect() silently
	# kept only its first statement, so the labels never refreshed after a click.
	var refresh_track_buttons := func():
		var sel := AudioManager.get_selected_music_track()
		for i in track_buttons.size():
			var b := track_buttons[i]
			var active := (i == sel)
			b.modulate = Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.68, 0.72, 0.78, 0.85)
			b.text = ("> " + str(track_names[i])) if active else str(track_names[i])
		track_label.text = "Music track (Locked)" if sel != -1 else "Music track (Cycle)"
	for i in track_names.size():
		var btn := UiKit.button(str(track_names[i]), Vector2(120, 32), Color("#9be7ff"))
		btn.add_theme_font_size_override("font_size", 11)
		btn.tooltip_text = "Click to play this track. Click again to unselect and cycle all tracks."
		btn.pressed.connect(_on_track_button_pressed.bind(i, refresh_track_buttons))
		track_row.add_child(btn)
		track_buttons.append(btn)
	refresh_track_buttons.call()
	audio.add_child(track_row)
	_add_divider(audio)
	var sfx := _slider_row(audio, "SFX volume", "sfx_volume", 0.85, 0.0, 1.0, 0.01, true, true, false)
	_add_divider(audio)
	var mute := _check_row(audio, "Mute all audio", "muted", false, false)
	mute.toggled.connect(func(_on): AudioManager.apply_settings())
	_add_divider(audio)
	var cred_row := HBoxContainer.new()
	cred_row.add_theme_constant_override("separation", 10)
	var cred_label := UiKit.label("Music & credits", 15)
	cred_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cred_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cred_row.add_child(cred_label)
	var cred_btn := UiKit.button("OPEN", Vector2(86, 32), Color("#9be7ff"))
	cred_btn.add_theme_font_size_override("font_size", 11)
	cred_btn.pressed.connect(_open_credits)
	cred_row.add_child(cred_btn)
	cred_button = cred_btn
	audio.add_child(cred_row)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(cols)
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 0)
	cols.add_child(left_col)
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 0)
	cols.add_child(right_col)

	var display := _section("DISPLAY", "", left_col)
	var low_end := _check_row(display, "Low-end device mode", "low_end_mode", false, true)
	low_end.tooltip_text = "Caps at 45 FPS and cuts effects, damage numbers and shake regardless of the sliders below. Gameplay is unchanged."
	low_end.toggled.connect(func(on: bool): GameState.set_low_end_mode(on))
	_add_divider(display)
	_check_row(display, "Fullscreen", "fullscreen", false, true)
	_add_divider(display)
	_check_row(display, "Damage numbers", "damage_numbers", true, true)
	_add_divider(display)
	_slider_row(display, "Screen shake", "screen_shake", 1.0, 0.0, 1.5, 0.05, true, false, true)
	_add_divider(display)
	_check_row(display, "FPS / entity counters", "show_counters", false, true)
	_add_divider(display)
	var autoq := _check_row(display, "Auto performance", "auto_quality", true, true)
	autoq.tooltip_text = "Drops effects before it drops frames when the frame rate falls."
	_add_divider(display)
	_slider_row(display, "Effects density", "effects_density", 1.0, 0.25, 1.0, 0.05, true, false, true)
	if Mobile != null:
		_add_divider(display)
		var stick := UiKit.check("On-screen stick", Mobile.touch_enabled())
		stick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stick.add_theme_font_size_override("font_size", 15)
		stick.toggled.connect(func(on: bool): Mobile.set_touch_enabled(on))
		display.add_child(stick)

	var play := _section("RUN FLOW", "", right_col)
	_check_row(play, "Auto-restart after death", "auto_restart", false, true)
	_add_divider(play)
	var auto_unlocked := GameState.has_auto_pick()
	var auto := _check_row(play, "Auto-pick cards", "auto_pick", false, true)
	auto.disabled = not auto_unlocked
	auto.tooltip_text = "Unlocked by the Auto-Pilot Rebirth upgrade." if not auto_unlocked else "Uses the priority list below."
	if not auto_unlocked:
		play.add_child(UiKit.wrapped("Locked - buy the Auto-Pilot Rebirth upgrade.", 10, Color(0.5, 0.57, 0.66)))
	else:
		play.add_child(UiKit.wrapped("Priority list - the top card is picked first.", 10, UiKit.MUTED))
		priority_box = VBoxContainer.new()
		priority_box.add_theme_constant_override("separation", 3)
		play.add_child(priority_box)
		_build_priority_list(priority_box)

	# v1.7 COMFORT & ACCESS. The lobby carries the same switches, but they are
	# useless there if a run is already in progress, so they live here too.
	var access := _section("COMFORT & ACCESS",
		"Presentation only. None of these change a single gameplay number.", content)
	var hc := _check_row(access, "High contrast outlines", "high_contrast", false, false)
	hc.tooltip_text = "Thickens and brightens every panel, card and bar in menus and the HUD."
	hc.toggled.connect(_on_contrast_toggled)
	_add_divider(access)
	_check_row(access, "Reduced motion", "reduced_motion", false, false)
	_add_divider(access)
	_check_row(access, "Signal mode (labels, not colour)", "signal_mode", false, false)
	_add_divider(access)
	_check_row(access, "Menu & UI sounds", "ui_sounds", true, false)
	_add_divider(access)
	_choice_row(access, "Menu text size",
		func() -> String: return "%d%%" % int(round(GameState.ui_text_scale() * 100.0)),
		func() -> void:
			var now: float = GameState.ui_text_scale()
			GameState.set_access("ui_scale", 1.15 if now < 1.1 else (1.3 if now < 1.25 else 1.0)))
	_add_divider(access)
	# Choice rows need their callables named: a multi-line lambda in argument
	# position drops everything after its first statement, so the label and
	# sliders would never follow the new preset.
	_choice_row(access, "Audio mix", _audio_mix_text, _cycle_audio_mix.bind(music, sfx))
	_add_divider(access)
	_check_row(access, "Skippable flourishes", "flourishes", true, false)

	# Quick key reference, pinned below the columns.
	var keys_panel := UiKit.panel(Color(0.045, 0.06, 0.08, 0.7), Color(1, 1, 1, 0.055), 8, 14, 7)
	keys_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 0)
	var keys_title := UiKit.label("QUICK KEYS", 9, Color(0.5, 0.58, 0.7))
	keys_title.custom_minimum_size = Vector2(94, 0)
	keys_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	keys.add_child(keys_title)
	var key_pairs := [["WASD / ARROWS", "move"], ["AUTO", "aim + fire"], ["1-3", "draft"], ["ESC", "pause"]]
	if Mobile != null and Mobile.touch_ui:
		key_pairs = [["DRAG", "move"], ["AUTO", "aim + fire"], ["TAP", "draft"], ["PAUSE", "top right"]]
	for pair in key_pairs:
		var group := HBoxContainer.new()
		group.alignment = BoxContainer.ALIGNMENT_CENTER
		group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		group.add_theme_constant_override("separation", 7)
		group.add_child(UiKit.label(String(pair[0]), 10, Color(0.76, 0.85, 0.96)))
		group.add_child(UiKit.label(String(pair[1]), 10, UiKit.MUTED))
		keys.add_child(group)
	keys_panel.add_child(keys)
	content.add_child(keys_panel)

	var bar := scroll.get_v_scroll_bar()
	bar.custom_minimum_size = Vector2(8, 0)
	bar.add_theme_stylebox_override("scroll", UiKit.box(Color(1, 1, 1, 0.04), Color.TRANSPARENT, 4, 0, 0, 2))
	bar.add_theme_stylebox_override("grabber", UiKit.box(Color(0.3, 0.4, 0.52, 0.55), Color.TRANSPARENT, 4, 0, 0, 2))

	# Fixed footer.
	var foot_rule := ColorRect.new()
	foot_rule.color = Color(1, 1, 1, 0.07)
	foot_rule.custom_minimum_size = Vector2(0, 1)
	root_box.add_child(foot_rule)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	var reset := UiKit.button("Reset Progress", Vector2(210, btn_h) if touch else Vector2(190, 44), UiKit.RED)
	reset.add_theme_font_size_override("font_size", 15)
	reset.pressed.connect(_open_confirm)
	foot.add_child(reset)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	var saved := UiKit.label("AUTO-SAVED", 9, Color(0.4, 0.48, 0.58))
	foot.add_child(saved)
	var back := UiKit.primary_button("Back", UiKit.ACCENT, Vector2(200, 56) if touch else Vector2(180, 46))
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(_close)
	foot.add_child(back)
	root_box.add_child(foot)

	_layout()

func _on_track_button_pressed(idx: int, refresh: Callable) -> void:
	var current := AudioManager.get_selected_music_track()
	AudioManager.set_music_track(-1 if current == idx else idx)
	AudioManager.play("ui")
	refresh.call()

func _open_credits() -> void:
	if credits_overlay != null:
		return
	AudioManager.play("ui")
	var overlay = CreditsOverlayScript.new()
	add_child(overlay)
	overlay.closed.connect(func():
		credits_overlay = null
		if cred_button != null and is_instance_valid(cred_button):
			cred_button.grab_focus())
	credits_overlay = overlay
	overlay.open()

func _section(title: String, subtitle: String, parent: VBoxContainer) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var bar := ColorRect.new()
	bar.color = UiKit.ACCENT_2
	bar.custom_minimum_size = Vector2(3, 12)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(UiKit.label(title, 10, Color(0.62, 0.78, 0.92)))
	if subtitle != "":
		var sub := UiKit.label(subtitle, 11, Color(0.4, 0.48, 0.58))
		sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(sub)
	wrap.add_child(row)
	var pc := UiKit.panel(Color(0.055, 0.072, 0.096, 0.92), Color(1, 1, 1, 0.06), 12, 14, 10)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.add_child(pc)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	pc.add_child(box)
	parent.add_child(wrap)
	return box

func _add_divider(box: VBoxContainer) -> void:
	var d := ColorRect.new()
	d.color = Color(1, 1, 1, 0.045)
	d.custom_minimum_size = Vector2(0, 1)
	box.add_child(d)

func _slider_row(box: VBoxContainer, text: String, setting: String, default: float,
		minv: float, maxv: float, step: float, as_percent: bool, audio: bool, narrow: bool) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10 if narrow else 14)
	var lab := UiKit.label(text, 14 if narrow else 15)
	lab.custom_minimum_size = Vector2(126 if narrow else 190, 0)
	lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(lab)
	var s := UiKit.slider(minv, maxv, step, float(GameState.get_setting(setting, default)))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(120 if narrow else 240, 26)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var val := UiKit.label(_format_value(s.value, as_percent), 12 if narrow else 13, UiKit.MUTED)
	val.custom_minimum_size = Vector2(44 if narrow else 54, 0)
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)
	box.add_child(row)
	s.value_changed.connect(func(v: float):
		GameState.set_setting(setting, v)
		val.text = _format_value(v, as_percent)
		if audio:
			AudioManager.apply_settings()
	)
	return s

func _format_value(v: float, as_percent: bool) -> String:
	if as_percent:
		return "%d%%" % int(round(v * 100.0))
	return "%.2f" % v

func _check_row(box: VBoxContainer, text: String, setting: String, default: bool, narrow: bool) -> CheckButton:
	var c := UiKit.check(text, bool(GameState.get_setting(setting, default)))
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_font_size_override("font_size", 14 if narrow else 15)
	c.toggled.connect(func(on: bool): GameState.set_setting(setting, on))
	box.add_child(c)
	return c

## A row whose right-hand control is a button that cycles through values. Used
## for the two access options that are not simple booleans.
func _choice_row(box: VBoxContainer, text: String, value_text: Callable, on_press: Callable) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lab := UiKit.label(text, 15)
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(lab)
	var btn := UiKit.button(String(value_text.call()), Vector2(122, 32), Color("#9be7ff"))
	btn.add_theme_font_size_override("font_size", 12)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(_on_choice_pressed.bind(btn, value_text, on_press))
	row.add_child(btn)
	box.add_child(row)
	return btn


## Named rather than a lambda: a multi-line lambda inside connect() silently
## kept only its first statement, so the button label never refreshed.
## Rebuilding the shared theme in place is not observable by controls that are
## already drawn, so tell the open screen its theme changed.
func _on_contrast_toggled(on: bool) -> void:
	GameState.set_access("high_contrast", on)
	propagate_notification(NOTIFICATION_THEME_CHANGED)


func _on_choice_pressed(btn: Button, value_text: Callable, on_press: Callable) -> void:
	on_press.call()
	btn.text = String(value_text.call())

func _build_priority_list(box: VBoxContainer) -> void:
	for child in box.get_children():
		child.queue_free()
	var priority := GameState.get_auto_priority()
	for i in priority.size():
		var id: String = priority[i]
		var def := UpgradeDatabase.get_upgrade(id)
		if def.is_empty():
			continue
		var row := HBoxContainer.new()
		var idx := UiKit.label("%02d" % (i + 1), 9, UiKit.MUTED)
		idx.custom_minimum_size = Vector2(26, 0)
		row.add_child(idx)
		var nm := UiKit.label(String(def.get("name", id)), 13, UiKit.TEXT)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nm)
		var up := UiKit.button("^", Vector2(30, 24))
		up.add_theme_font_size_override("font_size", 12)
		up.disabled = i == 0
		up.pressed.connect(func(): _move_priority(i, -1))
		row.add_child(up)
		var down := UiKit.button("v", Vector2(30, 24))
		down.add_theme_font_size_override("font_size", 12)
		down.disabled = i == priority.size() - 1
		down.pressed.connect(func(): _move_priority(i, 1))
		row.add_child(down)
		box.add_child(row)

func _move_priority(index: int, dir: int) -> void:
	var priority := GameState.get_auto_priority()
	var j := index + dir
	if j < 0 or j >= priority.size():
		return
	var tmp = priority[index]
	priority[index] = priority[j]
	priority[j] = tmp
	GameState.set_auto_priority(priority)
	AudioManager.play("ui")
	if priority_box != null:
		_build_priority_list(priority_box)

func _layout() -> void:
	UiKit.refresh_menu_root(self)
	var vp := UiKit.design_size()
	var w := minf(900.0, vp.x - (48.0 if (Mobile != null and Mobile.touch_ui) else 60.0))
	var h := minf(664.0, vp.y - (28.0 if (Mobile != null and Mobile.touch_ui) else 40.0))
	panel.position = Vector2((vp.x - w) * 0.5, (vp.y - h) * 0.5)
	panel.size = Vector2(w, h)

func _process(_delta: float) -> void:
	_layout()
	queue_redraw()

func _open_confirm() -> void:
	if confirm_layer != null:
		return
	AudioManager.play("ui")
	confirm_layer = Control.new()
	confirm_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	confirm_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(confirm_layer)
	confirm_layer.add_child(UiKit.fullscreen_rect(Color(0.005, 0.008, 0.012, 0.9)))
	var box := UiKit.panel(Color("#140b10"), Color(0.95, 0.3, 0.3, 0.55), 18, 28, 24)
	var dsize := UiKit.design_size()
	var bw := minf(520.0, dsize.x - 40.0)
	var bh := minf(300.0, dsize.y - 40.0)
	box.position = Vector2((dsize.x - bw) * 0.5, (dsize.y - bh) * 0.5)
	box.size = Vector2(bw, bh)
	confirm_layer.add_child(box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	box.add_child(vb)
	var t := UiKit.title("RESET EVERYTHING?", 28, UiKit.RED)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	vb.add_child(UiKit.wrapped("This deletes Souls, skill ranks, Rebirth Points, Rebirth upgrades, unlocks and all statistics. There is no undo.", 14))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_END
	var cancel := UiKit.button("Cancel", Vector2(170, 44))
	cancel.pressed.connect(_close_confirm)
	row.add_child(cancel)
	var confirm := UiKit.primary_button("Reset Forever", UiKit.RED, Vector2(190, 44))
	confirm.pressed.connect(_do_reset)
	row.add_child(confirm)
	vb.add_child(row)

func _audio_mix_text() -> String:
	return GameState.audio_preset().to_upper()

func _cycle_audio_mix(music: HSlider, sfx: HSlider) -> void:
	var order := ["standard", "loud", "quiet"]
	var now := order.find(GameState.audio_preset())
	GameState.apply_audio_preset(order[(now + 1) % order.size()])
	music.value = float(GameState.get_setting("music_volume", 0.55))
	sfx.value = float(GameState.get_setting("sfx_volume", 0.85))

func _close_confirm() -> void:
	confirm_layer.queue_free()
	confirm_layer = null

func _do_reset() -> void:
	SaveManager.reset_progress()
	AudioManager.apply_settings()
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _close() -> void:
	AudioManager.play("ui")
	close_requested.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if confirm_layer != null:
			confirm_layer.queue_free()
			confirm_layer = null
			accept_event()
			return
		_close()
		accept_event()

func _draw() -> void:
	var vp := UiKit.design_size()
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.005, 0.008, 0.012, 0.96))
	for i in 16:
		var f := float(i) / 16.0
		draw_rect(Rect2(0, vp.y * f, vp.x, vp.y / 16.0 + 1),
			Color(0.01, 0.02 + f * 0.012, 0.03 + f * 0.02, 0.35))
	if panel != null:
		var pr := Rect2(panel.position, panel.size)
		for i in 4:
			var grow := 10.0 + i * 10.0
			UiKit.draw_panel(self, Rect2(pr.position - Vector2(grow, grow), pr.size + Vector2(grow * 2.0, grow * 2.0)),
				Color(0, 0, 0, 0.045), Color.TRANSPARENT, 26 + int(grow), 0)
		draw_rect(Rect2(pr.position.x + 24, pr.position.y, 72, 2), Color(0.29, 0.87, 0.5, 0.9))