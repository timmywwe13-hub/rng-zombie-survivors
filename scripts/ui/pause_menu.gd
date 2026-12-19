extends Control
## PAUSE MENU - resume/restart/settings/quit plus a live snapshot of the run.

signal resume_requested
signal restart_requested
signal quit_requested
signal closed

const SettingsScene := preload("res://scenes/settings_menu.tscn")

var game: Node = null
var left_panel: PanelContainer
var right_panel: PanelContainer
var buttons_box: VBoxContainer
var settings_overlay: Control = null
var first_button: Button
var build_line: Label = null
var context_line: Label = null
var damage_line: Label = null

func _ready() -> void:
	UiKit.setup_menu_root(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiKit.get_theme()
	set_process_unhandled_input(true)
	_build()

func setup(game_ref: Node) -> void:
	game = game_ref
	_fill_build()
	if first_button != null:
		first_button.grab_focus()

func is_pause_menu() -> bool:
	return true

func _build() -> void:
	var touch_ui := Mobile != null and Mobile.touch_ui
	left_panel = UiKit.panel(Color("#0a111a"), Color(1, 1, 1, 0.09), 18, 24, 20 if touch_ui else 24)
	add_child(left_panel)
	buttons_box = VBoxContainer.new()
	buttons_box.add_theme_constant_override("separation", 6 if touch_ui else 10)
	left_panel.add_child(buttons_box)
	var kicker := UiKit.label("RUN FROZEN", 9, UiKit.ACCENT)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buttons_box.add_child(kicker)
	var title := UiKit.title("PAUSED", 38)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buttons_box.add_child(title)
	var sub := UiKit.muted("Take a breath. The horde can wait.", 13)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buttons_box.add_child(sub)
	buttons_box.add_child(UiKit.spacer(6))
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	chips.add_child(_mini_stat("WAVE", str(int(GameState.run.get("wave", 1))), UiKit.ACCENT))
	chips.add_child(_mini_stat("LEVEL", str(int(GameState.run.get("level", 1))), Color("#38bdf8")))
	chips.add_child(_mini_stat("TIME", _time(int(float(GameState.run.get("elapsed", 0.0)))), UiKit.GOLD))
	buttons_box.add_child(chips)
	context_line = UiKit.muted("", 9)
	context_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	context_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buttons_box.add_child(context_line)
	build_line = UiKit.muted("", 10)
	build_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buttons_box.add_child(build_line)
	damage_line = UiKit.muted("", 9)
	damage_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buttons_box.add_child(damage_line)
	buttons_box.add_child(UiKit.spacer(6))
	var row_h := 52.0 if touch_ui else 44.0
	var resume := UiKit.primary_button("Resume", UiKit.ACCENT, Vector2(0, 52 if not touch_ui else 56))
	resume.pressed.connect(func(): AudioManager.play("ui"); resume_requested.emit())
	buttons_box.add_child(resume)
	first_button = resume
	var restart := UiKit.button("Restart Run", Vector2(0, row_h), UiKit.ORANGE)
	restart.add_theme_font_size_override("font_size", 16)
	restart.pressed.connect(func(): AudioManager.play("ui"); restart_requested.emit())
	buttons_box.add_child(restart)
	var settings := UiKit.button("Settings", Vector2(0, row_h), UiKit.ACCENT_2)
	settings.add_theme_font_size_override("font_size", 16)
	settings.pressed.connect(_open_settings)
	buttons_box.add_child(settings)
	var quit := UiKit.button("End Run to Menu", Vector2(0, row_h), UiKit.RED)
	quit.add_theme_font_size_override("font_size", 16)
	quit.pressed.connect(func(): AudioManager.play("ui"); quit_requested.emit())
	buttons_box.add_child(quit)
	var bank_note := UiKit.muted("Restart or end the run to bank its Souls.", 9)
	bank_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buttons_box.add_child(bank_note)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	buttons_box.add_child(gap)
	var hint := UiKit.muted("TAP RESUME TO CONTINUE" if touch_ui else "ESC  resume        T  game speed", 10)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buttons_box.add_child(hint)

	right_panel = UiKit.panel(Color("#0a111a"), Color(1, 1, 1, 0.09), 18, 24, 22)
	right_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(right_panel)
	_layout()

func _mini_stat(label_text: String, value: String, color: Color) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := UiKit.label(label_text, 8, Color(0.44, 0.53, 0.64))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var val := UiKit.label(value, 17, color)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(val)
	return v

func _layout() -> void:
	UiKit.refresh_menu_root(self)
	var vp := UiKit.design_size()
	if Mobile != null and (Mobile.touch_ui or vp.x < 1120.0 or vp.y < 640.0):
		var w := minf(420.0, vp.x - 32.0)
		var h := minf(520.0, vp.y - 32.0)
		left_panel.position = Vector2((vp.x - w) * 0.5, (vp.y - h) * 0.5)
		left_panel.size = Vector2(w, h)
		right_panel.visible = false
		return
	right_panel.visible = true
	var left_w := 340.0
	var gap := 16.0
	var x := maxf(40.0, (vp.x - 1140.0) * 0.5)
	if x + 1140.0 > vp.x - 40.0:
		x = 40.0
	var right_w := minf(804.0, vp.x - left_w - gap - x * 2.0)
	var h := minf(560.0, vp.y - 120.0)
	var y := (vp.y - h) * 0.5
	left_panel.position = Vector2(x, y)
	left_panel.size = Vector2(left_w, h)
	right_panel.position = Vector2(x + left_w + gap, y)
	right_panel.size = Vector2(right_w, h)

func _process(_delta: float) -> void:
	_layout()
	queue_redraw()

func _fill_build() -> void:
	if context_line != null:
		var tags: Array = []
		var act := int(GameState.run.get("act", 1))
		tags.append(("ENDLESS" if act > 4 else "ACT %s" % _roman(act)))
		tags.append("THREAT %d" % int(GameState.run.get("threat", 0)))
		if bool(GameState.run.get("daily", false)):
			tags.append("DAILY")
		var contracts: int = GameState.run.get("contracts", []).size()
		if contracts > 0:
			var pacts: Array = []
			for cid in GameState.run.get("contracts", []):
				var def := DescentDatabase.contract(String(cid))
				pacts.append(String(def.get("name", cid)).to_upper())
			tags.append(" · ".join(pacts))
		var boons: int = GameState.run.get("boons", []).size()
		if boons > 0:
			tags.append("%d BOON%s" % [boons, "" if boons == 1 else "S"])
		context_line.text = "  ·  ".join(tags)
	if build_line != null:
		build_line.text = "%d UPGRADES   ·   %d SYNERGIES" % [GameState.run_upgrades.size(), GameState.active_synergies.size()]
	if damage_line != null:
		damage_line.text = _damage_share_text()
	queue_redraw()

func _roman(n: int) -> String:
	var table := ["", "I", "II", "III", "IV", "V", "VI"]
	return table[clampi(n, 0, table.size() - 1)]

## Compact "what is my build actually doing" line, same numbers as the death screen.
func _damage_share_text() -> String:
	GameState.flush_damage()
	var by: Dictionary = GameState.run.get("damage_by", {})
	var total := 0.0
	for key in by:
		total += maxf(0.0, float(by[key]))
	if total <= 0.0:
		return "NO DAMAGE YET"
	var parts: Array = []
	for key in by:
		var share := 100.0 * maxf(0.0, float(by[key])) / total
		if share >= 1.0:
			parts.append("%s %d%%" % [String(key).to_upper(), int(round(share))])
	parts.sort()
	return " · ".join(parts)

func _open_settings() -> void:
	if settings_overlay != null:
		return
	AudioManager.play("ui")
	var menu := SettingsScene.instantiate()
	add_child(menu)
	menu.setup(true)
	menu.close_requested.connect(func():
		menu.queue_free()
		settings_overlay = null
	)
	settings_overlay = menu

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if settings_overlay != null:
			return
		AudioManager.play("ui")
		resume_requested.emit()
		accept_event()

func _draw() -> void:
	var vp := UiKit.design_size()
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.005, 0.009, 0.014, 0.9))
	UiKit.draw_dot_grid(self, vp, 64.0, Color(0.4, 0.7, 0.9, 0.03))
	if left_panel == null or right_panel == null:
		return
	for p in [left_panel, right_panel]:
		if not p.visible:
			continue
		var pr := Rect2(p.position, p.size)
		UiKit.draw_shadow(self, pr, 20, 0.5)
		draw_rect(Rect2(pr.position.x + 24, pr.position.y, 58, 2), Color(0.29, 0.87, 0.5, 0.85))
	if not right_panel.visible:
		return
	var rr := Rect2(right_panel.position, right_panel.size)
	UiKit.draw_panel(self, rr, Color("#0a111a"), Color(1, 1, 1, 0.09), 18, 1)
	_draw_build(right_panel.position, right_panel.size)

func _draw_build(pos: Vector2, size: Vector2) -> void:
	var x := pos.x + 26.0
	var y := pos.y + 34.0
	var w := size.x - 52.0
	UiKit.draw_text(self, "RUN BUILD", Vector2(x, y), 26, UiKit.TEXT)
	UiKit.draw_text(self, "Live snapshot - paused at wave %d" % int(GameState.run.get("wave", 1)),
		Vector2(x, y + 18), 11, Color(0.46, 0.55, 0.66))
	UiKit.draw_text_right(self, "%d UPGRADES   %d SYNERGIES" % [GameState.run_upgrades.size(), GameState.active_synergies.size()],
		Vector2(x + w, y), 9, Color(0.46, 0.55, 0.66))
	var evolved := _evolved_names()
	if not evolved.is_empty():
		UiKit.draw_text_right(self, "EVOLVED  " + " · ".join(evolved), Vector2(x + w, y + 18), 9, Color("#ffb86b"))
	draw_line(Vector2(x, y + 28), Vector2(x + w, y + 28), Color(1, 1, 1, 0.07), 1.0)

	# Upgrades.
	var uy := y + 50.0
	UiKit.draw_text(self, "UPGRADES", Vector2(x, uy), 9, Color(0.55, 0.7, 0.85))
	var ids: Array = GameState.run_upgrades.keys()
	ids.sort()
	var shown := 0
	var max_show := 14
	if ids.is_empty():
		var empty := Rect2(x, uy + 10, w, 38)
		UiKit.draw_panel(self, empty, Color(0.045, 0.06, 0.08, 0.55), Color(1, 1, 1, 0.04), 8, 1)
		UiKit.draw_text(self, "No upgrades yet - earn XP to draft your first card.",
			Vector2(x + 14, uy + 33), 11, Color(0.44, 0.52, 0.62))
		uy += 56
	else:
		var rows := int(ceil(ids.size() / 2.0))
		for i in ids.size():
			if shown >= max_show:
				break
			var id: String = ids[i]
			var picks: Array = GameState.run_upgrades[id]
			if picks.is_empty():
				continue
			var top_rarity := 0
			for c in picks:
				top_rarity = maxi(top_rarity, int(c.get("rarity", 0)))
			var col := Balance.rarity_color(top_rarity)
			var col_i := i % 2
			var row_i := int(i / 2)
			var ix := x + col_i * (w * 0.5)
			var iy := uy + 12.0 + row_i * 22.0
			draw_circle(Vector2(ix + 4, iy + 5), 2.5, col)
			UiKit.draw_text(self, String(picks[0].get("name", id)), Vector2(ix + 14, iy + 9), 12, Color(0.84, 0.9, 0.97))
			UiKit.draw_text_right(self, "x%d" % picks.size(), Vector2(ix + w * 0.5 - 14, iy + 9), 11, col)
			shown += 1
		uy += 18.0 + rows * 22.0
		if ids.size() > max_show:
			UiKit.draw_text(self, "+%d more" % (ids.size() - max_show), Vector2(x, uy + 2), 9, UiKit.MUTED)
			uy += 12.0

	# Stats grid.
	var stats_y := uy + 22.0
	UiKit.draw_text(self, "COMBAT STATS", Vector2(x, stats_y), 9, Color(0.55, 0.7, 0.85))
	var s: Dictionary = GameState.stats
	var chain_text := "-"
	if float(s.get("chain", 0.0)) > 0.0:
		chain_text = "every %d hits" % Balance.chain_interval(float(s.get("chain", 0.0)))
	var cells := [
		["DAMAGE", "%.1f" % float(s.get("damage", 0)), Color("#fca5a5")],
		["FIRE RATE", "%.2f/s" % float(s.get("fire_rate", 0)), Color("#fca5a5")],
		["PROJECTILES", str(int(s.get("projectiles", 1))), Color("#fca5a5")],
		["CRIT", "%.0f%% x%.1f" % [float(s.get("crit_chance", 0)) * 100.0, float(s.get("crit_mult", 1.0))], Color("#fbbf24")],
		["PIERCE", str(int(s.get("pierce", 0))), Color("#7dd3fc")],
		["RICOCHET", str(int(s.get("ricochet", 0))), Color("#7dd3fc")],
		["RANGE", str(int(s.get("range", 0))), Color("#7dd3fc")],
		["BULLET SPEED", str(int(s.get("bullet_speed", 0))), Color("#7dd3fc")],
		["ARMOR", "%.0f" % float(s.get("armor", 0)), Color("#86efac")],
		["REGEN", "%.1f/s" % float(s.get("hp_regen", 0)), Color("#86efac")],
		["PICKUP", str(int(s.get("pickup_radius", 0))), Color("#c4b5fd")],
		["LUCK", "%.0f" % float(s.get("luck", 0)), Color("#c4b5fd")],
		["EXPLOSIVE", "%.2f" % float(s.get("explosive", 0)), Color("#fdba74")],
		["BURN", "%.1f/s" % float(s.get("burn", 0)), Color("#fdba74")],
		["CHAIN", chain_text, Color("#fdba74")],
		["LIFESTEAL", "%.1f" % float(s.get("lifesteal", 0)), Color("#f9a8d4")],
		["MAX HP", "%d" % int(GameState.run.get("max_hp", 100)), Color("#86efac")],
		["SHIELD", "%d" % int(GameState.run.get("shield", 0)), Color("#7dd3fc")],
		["MOVE SPEED", "%d" % int(s.get("move_speed", 0)), Color("#c4b5fd")],
		["SOULS THIS RUN", _fmt(int(GameState.run.get("souls_live", 0))), Color("#fbbf24")],
	]
	var cols := 4
	var cw := w / float(cols)
	var cheight := 40.0
	for i in cells.size():
		var cx := x + (i % cols) * cw
		var cy := stats_y + 12.0 + int(i / cols) * (cheight + 6.0)
		UiKit.draw_panel(self, Rect2(cx, cy, cw - 6, cheight), Color(0.045, 0.06, 0.08, 0.6), Color(1, 1, 1, 0.04), 7, 1)
		UiKit.draw_text(self, String(cells[i][0]), Vector2(cx + 9, cy + 13), 8, Color(0.42, 0.51, 0.62))
		UiKit.draw_text(self, String(cells[i][1]), Vector2(cx + 9, cy + 30), 14, cells[i][2])
	stats_y += 12.0 + 5 * (cheight + 6.0) + 4.0
	# Wave goal strip.
	var quota := maxi(1, int(GameState.run.get("wave_quota", 1)))
	var wk := int(GameState.run.get("wave_kills", 0))
	var frac := clampf(float(wk) / float(quota), 0.0, 1.0)
	UiKit.draw_text(self, "WAVE GOAL", Vector2(x, stats_y + 9), 8, Color(0.42, 0.51, 0.62))
	UiKit.draw_progress(self, Rect2(x + 86, stats_y + 2, w - 238, 7), frac, UiKit.ACCENT_2, Color(0.07, 0.09, 0.12), 3)
	UiKit.draw_text_right(self, "%d / %d kills" % [wk, quota], Vector2(x + w, stats_y + 9), 9, Color(0.66, 0.76, 0.88))
	stats_y += 14.0

	# Synergies.
	if not GameState.active_synergies.is_empty():
		UiKit.draw_text(self, "ACTIVE SYNERGIES", Vector2(x, stats_y + 6), 9, UiKit.GOLD)
		var sx := x
		var sy := stats_y + 22.0
		for sid in GameState.active_synergies:
			for syn in Balance.SYNERGIES:
				if syn.id == sid:
					var label := String(syn.name)
					var sw := ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 18.0
					UiKit.draw_pill(self, Rect2(sx, sy, sw, 18), UiKit.GOLD, 0.12, 5)
					UiKit.draw_text(self, label, Vector2(sx + 9, sy + 13), 9, UiKit.GOLD)
					sx += sw + 8.0
	# Footer.
	var fy := pos.y + size.y - 24.0
	draw_line(Vector2(x, fy - 18), Vector2(x + w, fy - 18), Color(1, 1, 1, 0.06), 1.0)
	var pill_w := 96.0
	for pair in [
		["REROLLS %d" % int(GameState.run.get("rerolls", 0)), UiKit.ACCENT_2],
		["BANISHES %d" % int(GameState.run.get("banishes", 0)), UiKit.RED],
		["REVIVES %d" % int(GameState.run.get("revives", 0)), UiKit.GOLD],
	]:
		UiKit.draw_pill(self, Rect2(x, fy - 8, pill_w, 18), pair[1], 0.1, 5)
		UiKit.draw_text_center(self, String(pair[0]), Vector2(x + pill_w * 0.5, fy + 1), 8, pair[1])
		x += pill_w + 8.0
	if Mobile == null or not Mobile.touch_ui:
		UiKit.draw_text_right(self, "ESC resume      T speed", Vector2(pos.x + size.x - 26, fy + 2), 9, Color(0.44, 0.52, 0.62))

func _evolved_names() -> Array:
	var out: Array = []
	var pairs := [
		["evolve_inferno", "inferno_engine"],
		["evolve_railgun", "railgun_engine"],
		["evolve_storm", "storm_engine"],
	]
	for pair in pairs:
		if bool(GameState.stats.get(pair[0], false)):
			var def: Dictionary = UpgradeDatabase.get_upgrade(String(pair[1]))
			out.append(String(def.get("name", pair[1])))
	return out

func _time(seconds: float) -> String:
	var total := int(seconds)
	return "%02d:%02d" % [total / 60, total % 60]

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
