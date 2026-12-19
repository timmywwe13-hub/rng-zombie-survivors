extends Control
## REBIRTH MENU - prestige confirmation and the permanent Rebirth Point shop.

var back_btn: Button
var left_panel: PanelContainer
var right_panel: PanelContainer
var left_box: VBoxContainer
var shop_box: VBoxContainer
var rp_label: Label
var confirm_layer: Control = null
var message := ""
var message_time := 0.0

func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	UiKit.setup_menu_root(self)
	theme = UiKit.get_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process_unhandled_input(true)
	_build()
	GameState.meta_changed.connect(_refresh)
	_refresh()

func _build() -> void:
	back_btn = UiKit.button("<  Back", Vector2(112, 40))
	back_btn.position = Vector2(24, 18)
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.pressed.connect(func(): AudioManager.play("ui"); get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	add_child(back_btn)
	rp_label = UiKit.label("", 21, UiKit.ORANGE)
	rp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(rp_label)

	left_panel = UiKit.panel(Color("#0d1018"), Color(0.8, 0.6, 0.22, 0.42), 18, 24, 22)
	add_child(left_panel)
	# Short landscape screens cannot fit the whole prestige column; let it scroll there.
	var left_scroll: ScrollContainer = null
	if Mobile != null and Mobile.touch_ui:
		left_scroll = ScrollContainer.new()
		left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		left_scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		left_panel.add_child(left_scroll)
	left_box = VBoxContainer.new()
	left_box.add_theme_constant_override("separation", 8)
	left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if left_scroll != null:
		left_scroll.add_child(left_box)
	else:
		left_panel.add_child(left_box)

	right_panel = UiKit.panel(Color("#0a111a"), Color(1, 1, 1, 0.08), 18, 20, 18)
	add_child(right_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_panel.add_child(scroll)
	shop_box = VBoxContainer.new()
	shop_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_box.add_theme_constant_override("separation", 10)
	scroll.add_child(shop_box)
	_layout()

func _layout() -> void:
	UiKit.refresh_menu_root(self)
	var vp := UiKit.design_size()
	var y := 100.0
	var h := maxf(440.0, vp.y - 150.0)
	# Short landscape screens must not push the panels under the window edge.
	h = minf(h, vp.y - y - 20.0)
	var lw := minf(380.0, vp.x * 0.32)
	var gap := 18.0
	var x := 40.0
	var rw := vp.x - lw - gap - 80.0
	left_panel.position = Vector2(x, y)
	left_panel.size = Vector2(lw, h)
	right_panel.position = Vector2(x + lw + gap, y)
	right_panel.size = Vector2(rw, h)
	rp_label.position = Vector2(vp.x - 300, 20)
	rp_label.size = Vector2(270, 30)

func _process(delta: float) -> void:
	message_time = maxf(0.0, message_time - delta)
	_layout()
	queue_redraw()

func _refresh() -> void:
	if not is_inside_tree():
		return
	rp_label.text = "%s RP" % _fmt(GameState.rebirth_points())
	_rebuild_left()
	_rebuild_shop()

func _rebuild_left() -> void:
	for c in left_box.get_children():
		c.queue_free()
	left_box.add_child(UiKit.label("PRESTIGE", 9, Color(0.7, 0.55, 0.25)))
	left_box.add_child(UiKit.title("REBIRTH", 36, Color("#fbbf24")))
	left_box.add_child(UiKit.muted("Reset this life. Keep permanent power.", 12))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 8)
	stats.add_child(_stat_card("REBIRTHS", str(GameState.rebirth_count()), UiKit.TEXT))
	stats.add_child(_stat_card("GLOBAL POWER", "x%.2f" % GameState.global_multiplier(), Color("#5eead4")))
	left_box.add_child(stats)
	var life := UiKit.panel(Color(0.05, 0.065, 0.085, 0.75), Color(1, 1, 1, 0.05), 10, 12, 9)
	var life_box := VBoxContainer.new()
	life_box.add_theme_constant_override("separation", 3)
	life.add_child(life_box)
	life_box.add_child(UiKit.label("THIS LIFE", 9, Color(0.5, 0.6, 0.72)))
	var life_row := HBoxContainer.new()
	var souls_lab := UiKit.label("%s souls" % _fmt(int(round(float(SaveManager.data.get("life_souls", 0.0))))), 13, UiKit.GOLD)
	souls_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	life_row.add_child(souls_lab)
	life_row.add_child(UiKit.label("best wave %d" % int(SaveManager.data.get("life_best_wave", 1)), 12, Color(0.66, 0.74, 0.84)))
	life_box.add_child(life_row)
	left_box.add_child(life)
	if GameState.can_rebirth():
		var gain := GameState.rebirth_gain()
		var ready := UiKit.panel(Color(0.14, 0.1, 0.03, 0.75), Color(1, 0.78, 0.3, 0.38), 10, 14, 12)
		var rv := VBoxContainer.new()
		rv.add_theme_constant_override("separation", 6)
		ready.add_child(rv)
		rv.add_child(UiKit.label("READY TO REBIRTH", 10, Color(0.8, 0.65, 0.3)))
		rv.add_child(UiKit.label("+%d Rebirth Points" % gain, 24, Color("#fbbf24")))
		var preview := GameState.rebirth_preview()
		rv.add_child(UiKit.wrapped("Next point at %s life Souls. You keep: %s" % [
			_fmt(int(ceil(float(preview.get("next_point_souls", 0.0))))),
			"RP, ranks, awards, pacts"], 9, Color(0.56, 0.62, 0.52)))
		rv.add_child(UiKit.wrapped("Resets: %s" % ", ".join(preview.get("resets", [])), 9, Color(0.54, 0.48, 0.5)))
		var b := UiKit.primary_button("REBIRTH NOW", Color("#f59e0b"), Vector2(0, 50))
		b.pressed.connect(_open_confirm)
		rv.add_child(b)
		rv.add_child(UiKit.wrapped("Your Soul balance and every skill rank reset. Rebirth upgrades, unlocks and lifetime stats stay.", 10, Color(0.62, 0.58, 0.48)))
		left_box.add_child(ready)
	else:
		var locked := UiKit.panel(Color(0.09, 0.05, 0.06, 0.7), Color(0.9, 0.3, 0.3, 0.3), 10, 14, 12)
		var lv := VBoxContainer.new()
		lv.add_theme_constant_override("separation", 6)
		locked.add_child(lv)
		lv.add_child(UiKit.label("REBIRTH LOCKED", 18, Color("#f87171")))
		lv.add_child(UiKit.wrapped("Reach wave %d in a single run." % Balance.REBIRTH_MIN_WAVE, 11, Color(0.7, 0.62, 0.66)))
		var bar := ProgressBar.new()
		bar.max_value = float(Balance.REBIRTH_MIN_WAVE)
		bar.value = float(mini(GameState.highest_wave(), Balance.REBIRTH_MIN_WAVE))
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		bar.add_theme_stylebox_override("background", UiKit.box(Color(0.05, 0.07, 0.09), Color.TRANSPARENT, 5, 0, 0, 0))
		bar.add_theme_stylebox_override("fill", UiKit.box(Color("#fbbf24"), Color.TRANSPARENT, 5, 0, 0, 0))
		lv.add_child(bar)
		lv.add_child(UiKit.label("Best wave %d / %d" % [GameState.highest_wave(), Balance.REBIRTH_MIN_WAVE], 10, Color(0.55, 0.62, 0.72)))
		var preview := GameState.rebirth_preview()
		lv.add_child(UiKit.wrapped("First rebirth keeps awards and pacts for every future life. Next point at %s life Souls." % _fmt(int(ceil(float(preview.get("next_point_souls", 0.0))))), 9, Color(0.5, 0.54, 0.6)))
		left_box.add_child(locked)
	var formula := UiKit.wrapped("Points = floor((life Souls / %.0f)^%.2f + best wave / %.0f). Each life must push further for the same gain." % [
		Balance.REBIRTH_SOUL_DIVISOR, Balance.REBIRTH_SOUL_POWER, Balance.REBIRTH_WAVE_DIVISOR
	], 9, Color(0.42, 0.5, 0.6))
	formula.custom_minimum_size = Vector2(0, 46)
	left_box.add_child(formula)
	if not GameState.can_rebirth():
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left_box.add_child(gap)
		var why := UiKit.panel(Color(0.045, 0.055, 0.075, 0.55), Color(1, 1, 1, 0.05), 9, 12, 10)
		var why_box := VBoxContainer.new()
		why_box.add_theme_constant_override("separation", 3)
		why.add_child(why_box)
		why_box.add_child(UiKit.label("WHY REBIRTH?", 9, Color(0.58, 0.66, 0.78)))
		why_box.add_child(UiKit.wrapped("Trade this run's power for permanent multipliers and unlocks that every future run keeps.", 10, Color(0.45, 0.53, 0.64)))
		left_box.add_child(why)
	if message_time > 0.0:
		left_box.add_child(UiKit.label(message, 11, Color("#7ee787")))

func _stat_card(label_text: String, value: String, color: Color) -> PanelContainer:
	var p := UiKit.panel(Color(0.05, 0.065, 0.085, 0.8), Color(1, 1, 1, 0.05), 9, 10, 7)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	var l := UiKit.label(label_text, 8, Color(0.46, 0.55, 0.66))
	var val := UiKit.label(value, 18, color)
	v.add_child(l)
	v.add_child(val)
	p.add_child(v)
	return p

func _rebuild_shop() -> void:
	for c in shop_box.get_children():
		c.queue_free()
	var head := HBoxContainer.new()
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 2)
	hv.add_child(UiKit.label("REBIRTH SHOP", 22, Color("#fbbf24")))
	hv.add_child(UiKit.muted("Permanent multipliers - these survive every reset.", 11))
	head.add_child(hv)
	var total := 0
	var maxed := 0
	for id in RebirthDatabase.UPGRADES:
		total += 1
		if GameState.rebirth_rank(id) >= int(RebirthDatabase.UPGRADES[id].max_rank):
			maxed += 1
	head.add_child(UiKit.label("%d / %d MAXED" % [maxed, total], 9, Color(0.52, 0.6, 0.7)))
	var pact_head := HBoxContainer.new()
	var phv := VBoxContainer.new()
	phv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phv.add_theme_constant_override("separation", 2)
	phv.add_child(UiKit.label("ACTIVE PACT", 18, Color("#bd7bff")))
	phv.add_child(UiKit.muted("One vow per run. Bonus and cost both apply. Unlocks after your first rebirth.", 10))
	pact_head.add_child(phv)
	var cur_pact := GameState.selected_pact()
	pact_head.add_child(UiKit.label("NONE" if cur_pact.is_empty() else String(PactDatabase.get_pact(cur_pact).get("name", cur_pact)), 10, Color("#bd7bff")))
	shop_box.add_child(pact_head)
	var pact_grid := GridContainer.new()
	pact_grid.columns = 2
	pact_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pact_grid.add_theme_constant_override("h_separation", 8)
	pact_grid.add_theme_constant_override("v_separation", 8)
	shop_box.add_child(pact_grid)
	for pid in PactDatabase.all_ids():
		var pdef: Dictionary = PactDatabase.get_pact(pid)
		var unlocked: bool = GameState.pact_available(pid)
		var active: bool = pid == cur_pact
		var pcol := Color(String(pdef.get("color", "#bd7bff"))) if unlocked else Color(0.36, 0.4, 0.46)
		var pc := UiKit.panel(Color(0.05, 0.052, 0.075, 0.9) if unlocked else Color(0.026, 0.034, 0.046, 0.85), Color(pcol.r, pcol.g, pcol.b, 0.4 if active else 0.16), 10, 10, 8)
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pvb := VBoxContainer.new()
		pvb.add_theme_constant_override("separation", 2)
		pc.add_child(pvb)
		pvb.add_child(UiKit.label(String(pdef.get("name", pid)), 11, pcol))
		pvb.add_child(UiKit.wrapped(String(pdef.get("bonus", "")), 9, Color(0.58, 0.78, 0.62)))
		pvb.add_child(UiKit.wrapped(String(pdef.get("cost", "")), 9, Color(0.82, 0.52, 0.52)))
		var pbtn := UiKit.button("ACTIVE" if active else ("LOCKED" if not unlocked else "BIND PACT"), Vector2(0, 28), pcol)
		pbtn.add_theme_font_size_override("font_size", 10)
		pbtn.disabled = active or not unlocked
		pbtn.pressed.connect(func(): _set_pact(pid))
		pvb.add_child(pbtn)
		pact_grid.add_child(pc)
	var clear := UiKit.button("CLEAR PACT", Vector2(0, 26), UiKit.MUTED)
	clear.add_theme_font_size_override("font_size", 10)
	clear.disabled = cur_pact.is_empty()
	clear.pressed.connect(func(): _set_pact(""))
	shop_box.add_child(clear)
	var pact_rule := ColorRect.new()
	pact_rule.color = Color(1, 1, 1, 0.06)
	pact_rule.custom_minimum_size = Vector2(0, 1)
	shop_box.add_child(pact_rule)
	shop_box.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	shop_box.add_child(grid)
	for id in RebirthDatabase.UPGRADES:
		var def: Dictionary = RebirthDatabase.UPGRADES[id]
		var rank := GameState.rebirth_rank(id)
		var max_rank := int(def.max_rank)
		var is_maxed := rank >= max_rank
		var cost := RebirthDatabase.cost(id, rank)
		var col := Color(String(def.get("color", "#ffffff")))
		var card := UiKit.panel(Color(0.05, 0.067, 0.088, 0.9), Color(col.r, col.g, col.b, 0.16), 11, 14, 11)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 152)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)
		var nr := HBoxContainer.new()
		var nm := UiKit.label(String(def.get("name", id)), 15, col)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nr.add_child(nm)
		nr.add_child(UiKit.label("RANK %d/%d" % [rank, max_rank], 8, Color(0.46, 0.55, 0.66)))
		vb.add_child(nr)
		var desc := UiKit.wrapped(String(def.get("desc", "")), 10, Color(0.62, 0.7, 0.8))
		desc.custom_minimum_size = Vector2(0, 30)
		vb.add_child(desc)
		var next := UiKit.wrapped("Next: " + RebirthDatabase.next_effect_text(id), 9, Color(0.45, 0.68, 0.82))
		next.custom_minimum_size = Vector2(0, 24)
		vb.add_child(next)
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(gap)
		var btn := UiKit.button("MAXED" if is_maxed else "BUY  %d RP" % cost, Vector2(0, 34), UiKit.ORANGE)
		btn.add_theme_font_size_override("font_size", 13)
		btn.disabled = is_maxed or GameState.rebirth_points() < cost
		btn.pressed.connect(func(): _buy(id))
		vb.add_child(btn)
		grid.add_child(card)

func _set_pact(id: String) -> void:
	var res := GameState.set_pact(id)
	if bool(res.get("ok", false)):
		message = "Pact bound: %s" % String(PactDatabase.get_pact(id).get("name", "None")) if not id.is_empty() else "No pact bound."
		message_time = 2.0
	else:
		message = String(res.get("reason", "Cannot bind that pact."))
		message_time = 2.0
		AudioManager.play("ui", 0.8, -4.0)
	_refresh()

func _buy(id: String) -> void:
	var res := GameState.buy_rebirth_upgrade(id)
	if bool(res.get("ok", false)):
		message = "%s upgraded!" % String(RebirthDatabase.get_upgrade(id).get("name", id))
		message_time = 2.0
		AudioManager.play("buy")
	else:
		message = String(res.get("reason", "Cannot buy."))
		message_time = 2.0
		AudioManager.play("ui", 0.8, -4.0)
	_refresh()

func _open_confirm() -> void:
	if confirm_layer != null:
		return
	var gain := GameState.rebirth_gain()
	AudioManager.play("ui")
	confirm_layer = Control.new()
	confirm_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(confirm_layer)
	confirm_layer.add_child(UiKit.fullscreen_rect(Color(0.005, 0.008, 0.012, 0.9)))
	var box := UiKit.panel(Color("#120f08"), Color(0.95, 0.7, 0.25, 0.45), 18, 28, 24)
	var dsize := UiKit.design_size()
	var cw := minf(660.0, dsize.x - 40.0)
	var ch := minf(500.0, dsize.y - 40.0)
	box.size = Vector2(cw, ch)
	box.position = Vector2((dsize.x - cw) * 0.5, (dsize.y - ch) * 0.5)
	confirm_layer.add_child(box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	box.add_child(vb)
	var title := UiKit.title("CONFIRM REBIRTH", 30, Color("#fbbf24"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	vb.add_child(UiKit.wrapped("This cannot be undone. Start a fresh life with your permanent upgrades intact.", 12, UiKit.MUTED))
	vb.add_child(UiKit.label("YOU LOSE", 11, Color("#f87171")))
	vb.add_child(UiKit.label("All %s Souls   -   every skill rank (%d total)   -   this life's stats" % [
		_fmt(int(round(GameState.souls()))), _total_ranks()
	], 12, Color(0.85, 0.6, 0.62)))
	vb.add_child(UiKit.label("YOU KEEP", 11, Color("#4ade80")))
	vb.add_child(UiKit.wrapped("%d Rebirth Points, %d rebirth ranks, unlocks, settings and lifetime statistics." % [
		GameState.rebirth_points(), _total_rebirth_ranks()
	], 12, Color(0.66, 0.84, 0.7)))
	var gain_row := HBoxContainer.new()
	gain_row.add_child(UiKit.label("YOU GAIN", 11, Color("#fbbf24")))
	gain_row.add_child(UiKit.label("+%d RP  ->  count %d" % [gain, GameState.rebirth_count() + 1], 17, Color("#fbbf24")))
	vb.add_child(gain_row)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_END
	var cancel := UiKit.button("Cancel", Vector2(200, 46))
	cancel.pressed.connect(func(): confirm_layer.queue_free(); confirm_layer = null)
	row.add_child(cancel)
	var confirm := UiKit.primary_button("REBIRTH  (+%d RP)" % gain, Color("#f59e0b"), Vector2(300, 46))
	confirm.pressed.connect(_do_rebirth)
	row.add_child(confirm)
	vb.add_child(row)

func _do_rebirth() -> void:
	var res := GameState.do_rebirth()
	if bool(res.get("ok", false)):
		AudioManager.play("legendary")
		confirm_layer.queue_free()
		confirm_layer = null
		message = "Rebirth complete! +%d RP. Your skill tree and Souls were reset." % int(res.get("gain", 0))
		message_time = 6.0
		_refresh()
	else:
		message = String(res.get("reason", "Rebirth failed."))
		message_time = 3.0
		_refresh()

func _total_ranks() -> int:
	var total := 0
	for id in SkillTreeDatabase.NODES:
		total += GameState.skill_rank(id)
	return total

func _total_rebirth_ranks() -> int:
	var total := 0
	for id in RebirthDatabase.UPGRADES:
		total += GameState.rebirth_rank(id)
	return total

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if confirm_layer != null:
			confirm_layer.queue_free()
			confirm_layer = null
			accept_event()
			return
		AudioManager.play("ui")
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _draw() -> void:
	var vp := UiKit.design_size()
	draw_rect(Rect2(Vector2.ZERO, vp), Color("#070a0f"))
	for i in 18:
		var f := float(i) / 18.0
		draw_rect(Rect2(0, vp.y * f, vp.x, vp.y / 18.0 + 1), Color(0.04 + f * 0.02, 0.045 + f * 0.02, 0.06 + f * 0.02, 0.5))
	draw_circle(Vector2(vp.x * 0.5, 60), 260.0, Color(0.85, 0.62, 0.2, 0.035))
	draw_rect(Rect2(0, 0, vp.x, 76), Color(0.02, 0.03, 0.045, 0.92))
	draw_rect(Rect2(0, 75, vp.x, 1), Color(0.85, 0.62, 0.2, 0.35))
	UiKit.draw_text_center(self, "REBIRTH", Vector2(vp.x * 0.5, 36), 28, Color("#fbbf24"))
	UiKit.draw_text_center(self, "Permanent power, earned by starting over", Vector2(vp.x * 0.5, 56), 11, UiKit.MUTED)
	UiKit.draw_text_right(self, "REBIRTH POINTS", Vector2(vp.x - 30, 64), 8, Color(0.48, 0.4, 0.28))
	if left_panel != null:
		for p in [left_panel, right_panel]:
			UiKit.draw_shadow(self, Rect2(p.position, p.size), 18, 0.45)
	if message_time > 0.0:
		UiKit.draw_text_center(self, message, Vector2(vp.x * 0.5, vp.y - 26), 12, Color("#7ee787"))

func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out
