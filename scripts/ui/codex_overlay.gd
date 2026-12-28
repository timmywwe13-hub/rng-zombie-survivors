extends Control
## BUILD CODEX - persistent discovery board for synergies and weapon evolutions.
## Opened from the main menu or the results screen. All art is procedural.

signal closed

const EntityArt := preload("res://scripts/game/entity_art.gd")
const PanelMax := Vector2(1060, 600)

var tab := 0
var _tabs: Array = []
var _vp := Vector2.ZERO
var _panel := Rect2()
var _reveal := 0.0
var t := 0.0
var _close_btn: Button
var _tab_buttons: Array[Button] = []
var _tabs_y := 104.0
var _tab_w := 156.0
var _kicker_y := 30.0
var _title_y := 68.0
var _title_size := 34
var _sub_y := 88.0
var _rule1_y := 96.0
var _rule2_y := 148.0
var _body_top := 164.0
var _compact_hdr := false
## v2.4.2: the bestiary paginates so every counter note fits inside its card.
var _bestiary_page := 0
const BESTIARY_COLS := 4
const BESTIARY_MIN_CARD_H := 80.0
const BESTIARY_MAX_CARD_H := 112.0
## v2.5: nine evolutions no longer fit in one row. The tab is a grid (3x2 wide,
## 1x3 on a phone) with UP/DOWN paging.
var _evo_page := 0
const EVO_GAP := 10.0

## v2.4 season framework: one Codex tab per registered season, between the
## Bestiary and the Awards. A third event adds its tab from data alone.
func _build_tabs() -> Array:
	var out: Array = ["SYNERGIES", "EVOLUTIONS", "BESTIARY"]
	for label in Seasonal.codex_tabs():
		out.append(String(label))
	out.append("AWARDS")
	out.append("DESCENT")
	return out

func _season_base() -> int:
	return 3

func _awards_tab() -> int:
	return _season_base() + Seasonal.season_ids().size()

func _descent_tab() -> int:
	return _awards_tab() + 1

func _ready() -> void:
	UiKit.setup_menu_root(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 86
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiKit.get_theme()
	_tabs = _build_tabs()
	_build()
	_layout()

func open(start_tab: int = 0) -> void:
	visible = true
	tab = clampi(start_tab, 0, _tabs.size() - 1)
	_refresh_tabs()
	_reveal = 0.0
	_layout()
	if _close_btn != null:
		_close_btn.grab_focus()
	queue_redraw()

func _build() -> void:
	_close_btn = UiKit.button("Close" if (Mobile != null and Mobile.touch_ui) else "Close  [ESC]", Vector2(132, 34), UiKit.MUTED)
	_close_btn.add_theme_font_size_override("font_size", 12)
	_close_btn.pressed.connect(_close)
	add_child(_close_btn)

	var labels := _tabs
	for i in labels.size():
		var b := UiKit.button(labels[i], Vector2(156, 34), UiKit.ACCENT_2)
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(func(): _set_tab(i))
		add_child(b)
		_tab_buttons.append(b)
	_refresh_tabs()

func _refresh_tabs() -> void:
	for i in _tab_buttons.size():
		var b: Button = _tab_buttons[i]
		var col := UiKit.ACCENT_2 if i == tab else UiKit.MUTED
		b.add_theme_color_override("font_color", col.lightened(0.1))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_focus_color", Color.WHITE)

func _set_tab(index: int) -> void:
	var next := clampi(index, 0, _tabs.size() - 1)
	if next != tab:
		_bestiary_page = 0
		_evo_page = 0
	tab = next
	AudioManager.play("ui")
	_refresh_tabs()
	queue_redraw()

func _layout() -> void:
	UiKit.refresh_menu_root(self)
	_vp = UiKit.design_size()
	var w := minf(PanelMax.x, _vp.x - 64.0)
	var h := minf(PanelMax.y, _vp.y - 56.0)
	_panel = Rect2((_vp.x - w) * 0.5, (_vp.y - h) * 0.5, w, h)
	_compact_hdr = h < 540.0
	_tabs_y = 86.0 if _compact_hdr else 104.0
	_kicker_y = 22.0 if _compact_hdr else 30.0
	_title_y = 50.0 if _compact_hdr else 68.0
	_title_size = 24 if _compact_hdr else 34
	_sub_y = 68.0 if _compact_hdr else 88.0
	_rule1_y = 76.0 if _compact_hdr else 96.0
	_rule2_y = 124.0 if _compact_hdr else 148.0
	_body_top = 132.0 if _compact_hdr else 164.0
	if _close_btn != null:
		_close_btn.position = Vector2(_panel.end.x - 148.0, _panel.position.y + 24.0)
		_close_btn.size = Vector2(116, 34)
	_tab_w = clampf((_panel.size.x - 68.0 - 24.0) / float(maxi(1, _tabs.size())), 84.0, 156.0)
	for i in _tab_buttons.size():
		var b: Button = _tab_buttons[i]
		b.position = Vector2(_panel.position.x + 34.0 + i * (_tab_w + 6.0), _panel.position.y + _tabs_y)
		b.size = Vector2(_tab_w, 34)

func _process(delta: float) -> void:
	t += delta
	_reveal = minf(1.0, _reveal + delta * 4.0)
	if UiKit.design_size() != _vp:
		_layout()
	queue_redraw()

func _input(event: InputEvent) -> void:
	# Handled in _input, before focused buttons can consume the arrows for
	# focus navigation: the Codex is a modal board with its own key map.
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).keycode
	match key:
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_close()
		KEY_LEFT, KEY_A:
			_set_tab(tab - 1)
			get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_D:
			_set_tab(tab + 1)
			get_viewport().set_input_as_handled()
		KEY_UP, KEY_W:
			if tab == 2:
				_bestiary_turn(-1)
				get_viewport().set_input_as_handled()
			elif tab == 1:
				_evolution_turn(-1)
				get_viewport().set_input_as_handled()
		KEY_DOWN, KEY_S:
			if tab == 2:
				_bestiary_turn(1)
				get_viewport().set_input_as_handled()
			elif tab == 1:
				_evolution_turn(1)
				get_viewport().set_input_as_handled()
		KEY_TAB:
			_set_tab((tab + 1) % _tabs.size())
			get_viewport().set_input_as_handled()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
			_set_tab(key - KEY_1)
			get_viewport().set_input_as_handled()

func _close() -> void:
	closed.emit()
	queue_free()

func _draw() -> void:
	var vp := UiKit.design_size()
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.006, 0.009, 0.016, 0.94))
	for i in 20:
		var f := float(i) / 20.0
		draw_rect(Rect2(0, vp.y * f, vp.x, vp.y / 20.0 + 1),
			Color(0.015 + f * 0.015, 0.028 + f * 0.022, 0.044 + f * 0.030, 0.45))
	UiKit.draw_dot_grid(self, vp, 64.0, Color(0.42, 1.0, 0.68, 0.035))
	var p := _panel
	UiKit.draw_shadow(self, p, 22, 0.55)
	UiKit.draw_panel(self, p, Color("#0a1118"), Color(0.35, 0.88, 0.62, 0.28), 20, 1)
	draw_rect(Rect2(p.position.x + 20, p.position.y, p.size.x - 40, 3), Color(0.42, 0.94, 0.62, 0.85))
	# Header.
	UiKit.draw_text(self, "SURVIVOR ARCHIVE  /  BUILD CRAFT", Vector2(p.position.x + 34, p.position.y + _kicker_y), 9, Color(0.48, 0.68, 0.62))
	UiKit.draw_text(self, "BUILD CODEX", Vector2(p.position.x + 34, p.position.y + _title_y), _title_size, Color("#8ff0b4"))
	UiKit.draw_text(self, "Pair upgrades into synergies. Push a path to its evolution.", Vector2(p.position.x + 34, p.position.y + _sub_y), 11, Color(0.48, 0.58, 0.68))
	draw_line(Vector2(p.position.x + 34, p.position.y + _rule1_y), Vector2(p.end.x - 34, p.position.y + _rule1_y), Color(1, 1, 1, 0.06), 1.0)
	draw_line(Vector2(p.position.x + 34, p.position.y + _rule2_y), Vector2(p.end.x - 34, p.position.y + _rule2_y), Color(1, 1, 1, 0.06), 1.0)
	# Tabs get an underline so the selected page is obvious even when focused.
	for i in _tab_buttons.size():
		if i == tab:
			var b: Button = _tab_buttons[i]
			draw_rect(Rect2(b.position.x + 1, b.position.y + b.size.y - 3, b.size.x - 2, 2), Color(0.42, 0.94, 0.62, 0.9))
	# Body.
	var body := Rect2(p.position.x + 32, p.position.y + _body_top, p.size.x - 64, p.size.y - _body_top - 62.0)
	var season_ids := Seasonal.season_ids()
	if tab == 0:
		_draw_synergies(body)
	elif tab == 1:
		_draw_evolutions(body)
	elif tab == 2:
		_draw_bestiary(body)
	elif tab >= _season_base() and tab < _awards_tab():
		_draw_event(body, String(season_ids[tab - _season_base()]))
	elif tab == _awards_tab():
		_draw_awards(body)
	else:
		_draw_descent(body)
	# Footer.
	var fy := p.end.y - 32.0
	draw_line(Vector2(p.position.x + 34, fy - 16), Vector2(p.end.x - 34, fy - 16), Color(1, 1, 1, 0.06), 1.0)
	var syn_found := GameState.discovered_synergies().size()
	var evo_found := GameState.discovered_evolutions().size()
	var enemy_found := 0
	for id in Balance.ZOMBIE_TYPES:
		if GameState.enemy_discovered(String(id)):
			enemy_found += 1
	var descent: Dictionary = SaveManager.data.get("descent", {})
	var seen_contracts: Array = descent.get("contracts_seen", [])
	var footer_parts: Array = ["DISCOVERED %d/%d SYNERGIES %d/%d EVOLUTIONS %d/%d BESTIARY" % [
		syn_found, Balance.SYNERGIES.size(), evo_found, UpgradeDatabase.evolution_ids().size(),
		enemy_found, Balance.ZOMBIE_TYPES.size()]]
	for sid in season_ids:
		var prog := Seasonal.codex_progress(String(sid))
		footer_parts.append("%d/%d %s" % [int(prog.found), int(prog.total), Seasonal.codex_tab(String(sid))])
	var seen_cursed: Array = descent.get("cursed_seen", [])
	footer_parts.append("CONTRACTS %d/%d  CURSED %d/%d  THREAT T%d  AWARDS %d/%d" % [
		seen_contracts.size(), DescentDatabase.CONTRACTS.size(),
		seen_cursed.size(), DescentDatabase.CURSED_CONTRACTS.size(), int(descent.get("threat_unlocked", 0)),
		GameState.achievements().size(), AchievementDatabase.count()])
	UiKit.draw_text(self, " ".join(footer_parts),
		Vector2(p.position.x + 34, fy), 8, Color(0.58, 0.68, 0.78))
	if Mobile == null or not Mobile.touch_ui:
		var hint := "LEFT / RIGHT  SWITCH     ESC  CLOSE"
		if tab == 2 and _bestiary_page_count(_codex_body()) > 1:
			hint = "LEFT / RIGHT  SWITCH     UP / DOWN  PAGE     ESC  CLOSE"
		elif tab == 1 and _evolution_page_count(_codex_body()) > 1:
			hint = "LEFT / RIGHT  SWITCH     UP / DOWN  PAGE     ESC  CLOSE"
		UiKit.draw_text_right(self, hint, Vector2(p.end.x - 34, fy), 9, Color(0.38, 0.48, 0.58))

func _codex_body() -> Rect2:
	var p := _panel
	return Rect2(p.position.x + 32.0, p.position.y + _body_top, p.size.x - 64.0, p.size.y - _body_top - 62.0)

func _draw_awards(area: Rect2) -> void:
	var ids: Array = AchievementDatabase.all_ids()
	var earned := 0
	for id in ids:
		if GameState.achievement_unlocked(String(id)):
			earned += 1
	var cols := 4
	var gap := 8.0
	var rows := int(ceil(float(ids.size()) / float(cols)))
	var card_h := clampf((area.size.y - 30.0 - gap * float(rows - 1)) / float(maxi(1, rows)), 44.0, 92.0)
	var card_w := (area.size.x - gap * float(cols - 1)) / float(cols)
	UiKit.draw_text(self, "LIFETIME AWARDS / %d OF %d" % [earned, ids.size()], Vector2(area.position.x, area.position.y + 2), 9, Color(0.78, 0.66, 0.36))
	UiKit.draw_text_right(self, "Earned by playing. Rebirth never takes them away.", Vector2(area.end.x, area.position.y + 2), 9, Color(0.4, 0.5, 0.6))
	for i in ids.size():
		var id := String(ids[i])
		var col := i % cols
		var row := int(i / cols)
		var r := Rect2(area.position.x + col * (card_w + gap), area.position.y + 18.0 + row * (card_h + gap), card_w, card_h)
		_draw_award_card(id, r)

func _draw_award_card(id: String, r: Rect2) -> void:
	var def := AchievementDatabase.get_achievement(id)
	if def.is_empty():
		return
	var unlocked := GameState.achievement_unlocked(id)
	var prog := GameState.achievement_progress(id)
	var accent := Color(String(def.get("color", "#ffd166"))) if unlocked else Color(0.34, 0.42, 0.50)
	UiKit.draw_panel(self, r, Color(0.045, 0.062, 0.076, 0.96) if unlocked else Color(0.026, 0.036, 0.048, 0.9),
		Color(accent.r, accent.g, accent.b, 0.5 if unlocked else 0.16), 10, 1)
	draw_rect(Rect2(r.position.x + 1, r.position.y + 1, 3, r.size.y - 2), Color(accent.r, accent.g, accent.b, 0.8 if unlocked else 0.22))
	UiKit.draw_text(self, String(def.get("name", id)), Vector2(r.position.x + 14, r.position.y + 20), 11,
		Color("#ffe3a3") if unlocked else Color(0.64, 0.72, 0.80))
	UiKit.draw_text(self, String(def.get("desc", "")), Vector2(r.position.x + 14, r.position.y + 35), 8,
		Color(0.60, 0.68, 0.76) if unlocked else Color(0.34, 0.42, 0.50), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28.0)
	var goal := int(prog.get("goal", 1))
	var value := int(prog.get("value", 0))
	var bar := Rect2(r.position.x + 14, r.end.y - 12.0, r.size.x - 28.0, 3.0)
	draw_rect(bar, Color(1, 1, 1, 0.07))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(value) / float(maxi(1, goal)), 0.0, 1.0), bar.size.y)),
		Color(accent.r, accent.g, accent.b, 0.85))
	if unlocked:
		UiKit.draw_text_right(self, "EARNED", Vector2(r.end.x - 12, r.position.y + 18), 7, Color(0.82, 0.7, 0.36))
	elif goal > 1:
		UiKit.draw_text(self, "%d / %d" % [value, goal], Vector2(r.position.x + 14, r.end.y - 18.0), 7, Color(0.4, 0.48, 0.58))

func _draw_descent(area: Rect2) -> void:
	var descent: Dictionary = SaveManager.data.get("descent", {})
	var seen: Array = descent.get("contracts_seen", [])
	var seen_cursed: Array = descent.get("cursed_seen", [])
	var unlocked := int(descent.get("threat_unlocked", 0))
	var cleared := int(descent.get("threat_cleared", -1))
	var titles: Array = descent.get("titles", [])
	var active_tier := int(GameState.run.get("threat", 0)) if GameState.is_run_active() else int(descent.get("threat_selected", 0))

	# Contracts: two columns, five rows, risk-coloured cards. v2.5 adds a
	# Cursed Contracts strip under them (Endless waves 50+).
	var narrow := area.size.x < 640.0
	var left_w := area.size.x * 0.64
	var gap := 8.0
	var cw := (left_w - gap) * 0.5
	var cursed_ids: Array = DescentDatabase.CURSED_CONTRACTS.keys()
	var cursed_cols := 3 if narrow else 5
	var cursed_rows := int(ceil(float(cursed_ids.size()) / float(cursed_cols)))
	var cursed_card_h := 44.0 if narrow else 72.0
	var cursed_block_h := 14.0 + float(cursed_rows) * cursed_card_h + float(cursed_rows - 1) * 4.0 + 6.0
	var ch := clampf((area.size.y - 20.0 - cursed_block_h - gap * 4.0) / 5.0, 28.0, 60.0)
	UiKit.draw_text(self, "CONTRACTS  /  %d OF %d SEEN" % [seen.size(), DescentDatabase.CONTRACTS.size()],
		Vector2(area.position.x, area.position.y + 2), 9, Color(0.88, 0.62, 0.38))
	UiKit.draw_text_right(self, "Offered at a Gate. The rule is binding until the run ends.",
		Vector2(area.position.x + left_w, area.position.y + 2), 8, Color(0.4, 0.5, 0.6))
	var ids: Array = DescentDatabase.CONTRACTS.keys()
	for i in ids.size():
		var id := String(ids[i])
		var c: Dictionary = DescentDatabase.CONTRACTS[id]
		var col := i % 2
		var row := int(i / 2)
		var r := Rect2(area.position.x + col * (cw + gap), area.position.y + 20.0 + row * (ch + gap), cw, ch)
		var risk := int(c.get("risk", 1))
		var accent := Color("#8ce99a") if risk == 1 else (Color("#ffd166") if risk == 2 else Color("#ff8787"))
		var known := id in seen
		UiKit.draw_panel(self, r, Color(0.035, 0.045, 0.058, 0.94), Color(accent.r, accent.g, accent.b, 0.30 if known else 0.12), 8, 1)
		draw_rect(Rect2(r.position.x + 1, r.position.y + 1, 3, r.size.y - 2),
			Color(accent.r, accent.g, accent.b, 0.85 if known else 0.22))
		UiKit.draw_text(self, String(c.get("name", id)).to_upper(), Vector2(r.position.x + 12, r.position.y + 14),
			9, Color("#e6edf6") if known else Color(0.58, 0.65, 0.72))
		UiKit.draw_text_right(self, "RISK %d" % risk, Vector2(r.end.x - 10, r.position.y + 13), 7, accent)
		UiKit.draw_text(self, String(c.get("rule", "")), Vector2(r.position.x + 12, r.position.y + 26),
			7, Color(0.56, 0.64, 0.72) if known else Color(0.38, 0.45, 0.52),
			HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 22.0)
		if r.size.y >= 44.0:
			UiKit.draw_text(self, "+%d%% SOULS%s" % [int(round(float(c.get("souls", 0.0)) * 100.0)), "" if known else "  /  UNSEEN"],
				Vector2(r.position.x + 12, r.end.y - 7), 7,
				Color(accent.r, accent.g, accent.b, 0.8) if known else Color(0.38, 0.45, 0.52))

	# v2.5 Cursed Contracts strip: one row of five on desktop, 3x2 on a phone.
	var cy := area.position.y + 20.0 + 5.0 * (ch + gap) + 2.0
	UiKit.draw_text(self, "CURSED CONTRACTS  /  %d OF %d SEEN  /  ENDLESS WAVES 50+" % [
		seen_cursed.size(), cursed_ids.size()], Vector2(area.position.x, cy + 8), 8, Color("#ff8787"))
	var cgap := 6.0
	var ccw := (left_w - cgap * float(cursed_cols - 1)) / float(cursed_cols)
	for i in cursed_ids.size():
		var cid := String(cursed_ids[i])
		var cdef: Dictionary = DescentDatabase.CURSED_CONTRACTS[cid]
		var ccol := i % cursed_cols
		var crow := int(i / cursed_cols)
		var cr := Rect2(area.position.x + ccol * (ccw + cgap), cy + 14.0 + crow * (cursed_card_h + 4.0), ccw, cursed_card_h)
		var cknown := cid in seen_cursed
		var cacc := Color("#ff8787") if cknown else Color(0.42, 0.46, 0.52)
		UiKit.draw_panel(self, cr, Color(0.06, 0.03, 0.04, 0.94), Color(cacc.r, cacc.g, cacc.b, 0.34 if cknown else 0.14), 7, 1)
		draw_rect(Rect2(cr.position.x + 1, cr.position.y + 1, 3, cr.size.y - 2),
			Color(cacc.r, cacc.g, cacc.b, 0.85 if cknown else 0.22))
		UiKit.draw_text(self, String(cdef.get("name", cid)).to_upper(), Vector2(cr.position.x + 9, cr.position.y + 12),
			7, Color("#ffe3e3") if cknown else Color(0.58, 0.62, 0.68), HORIZONTAL_ALIGNMENT_LEFT, cr.size.x - 30.0)
		UiKit.draw_text_right(self, "D1-%d" % DescentDatabase.CURSED_MAX_DEPTH, Vector2(cr.end.x - 6, cr.position.y + 11), 6, cacc)
		if not narrow:
			var rules: Array = cdef.get("rules", [])
			var rule_text := String(rules[0]) if not rules.is_empty() else ""
			UiKit.draw_wrapped(self, rule_text, Vector2(cr.position.x + 9, cr.position.y + 23), cr.size.x - 14.0, 6,
				Color(0.62, 0.68, 0.74) if cknown else Color(0.4, 0.45, 0.5))
			var souls_arr: Array = cdef.get("souls", [])
			if not souls_arr.is_empty():
				var soul_bits: Array = []
				for sv in souls_arr:
					soul_bits.append("%d" % int(round(float(sv) * 100.0)))
				UiKit.draw_text(self, "+%s%% SOULS" % "/".join(soul_bits),
					Vector2(cr.position.x + 9, cr.end.y - 7), 7,
					Color(cacc.r, cacc.g, cacc.b, 0.85) if cknown else Color(0.38, 0.42, 0.48))
		else:
			UiKit.draw_text(self, "D1-%d" % DescentDatabase.CURSED_MAX_DEPTH, Vector2(cr.position.x + 9, cr.position.y + 24), 6, cacc)

	# Right column: the new biomes, the Threat ladder, and earned titles.
	var rx := area.position.x + left_w + 18.0
	var rw := area.end.x - rx
	var biome_y := area.position.y + 3.0
	var biome_w := (rw - 8.0) * 0.5
	for k in DescentDatabase.GATE_BIOMES.size():
		var bid := String(DescentDatabase.GATE_BIOMES[k])
		var b: Dictionary = Balance.BIOMES.get(bid, {})
		var br := Rect2(rx + k * (biome_w + 8.0), biome_y, biome_w, 34.0)
		var bcol := Color(String(b.get("accent", "#89c2ff")))
		UiKit.draw_panel(self, br, Color(0.03, 0.04, 0.05, 0.9), Color(bcol.r, bcol.g, bcol.b, 0.25), 7, 1)
		UiKit.draw_text(self, String(b.get("name", bid)).to_upper(), Vector2(br.position.x + 8, br.position.y + 12), 8, bcol)
		UiKit.draw_text(self, _hazard_short(b), Vector2(br.position.x + 8, br.position.y + 25), 7, Color(0.56, 0.64, 0.72),
			HORIZONTAL_ALIGNMENT_LEFT, br.size.x - 16.0)

	var ty := biome_y + 42.0
	UiKit.draw_text(self, "THREAT LADDER  /  CLEARED %s  /  UNLOCKED %d" % [
		("-" if cleared < 0 else "T%d" % cleared), unlocked], Vector2(rx, ty + 2), 8, Color(0.74, 0.62, 0.92))
	var row_y := ty + 12.0
	var row_h := clampf((area.end.y - row_y) / 11.0, 15.0, 24.0)
	for tier in 11:
		var def: Dictionary = DescentDatabase.threat(tier)
		var y := row_y + tier * row_h
		var is_active := tier == active_tier
		var open := tier <= unlocked
		var col := Color("#b197fc") if is_active else (Color(0.62, 0.70, 0.78) if open else Color(0.32, 0.38, 0.45))
		if is_active:
			draw_rect(Rect2(rx - 3, y, rw + 6, row_h - 2), Color(0.55, 0.42, 0.9, 0.15))
		UiKit.draw_text(self, "T%d  %s" % [tier, String(def.get("name", ""))], Vector2(rx, y + 9.0), 8, col)
		var right_note := "+%d%%" % int(round(float(def.get("souls", 0.0)) * 100.0))
		if not open:
			right_note = "LOCK"
		elif not String(def.get("title", "")).is_empty():
			right_note += "  *"
		UiKit.draw_text_right(self, right_note, Vector2(area.end.x, y + 9.0), 7, col)
	if not titles.is_empty():
		UiKit.draw_text(self, "TITLES: %s" % ", ".join(titles).to_upper(),
			Vector2(rx, area.end.y - 2.0), 7, Color(0.82, 0.70, 0.36))

func _hazard_short(b: Dictionary) -> String:
	match String(b.get("hazard", "")):
		"bone_ring": return "Bone rings"
		"spore_pod": return "Spore pods"
		_: return String(b.get("hazard", "Ambient")).replace("_", " ").capitalize()

func _bestiary_rows_per_page(area: Rect2) -> int:
	var gap := 10.0
	return maxi(1, int((area.size.y - 28.0 + gap) / (BESTIARY_MIN_CARD_H + gap)))

func _bestiary_page_count(area: Rect2) -> int:
	var per_page := BESTIARY_COLS * _bestiary_rows_per_page(area)
	return maxi(1, int(ceil(float(Balance.ZOMBIE_TYPES.size()) / float(per_page))))

func _bestiary_card_h(area: Rect2) -> float:
	var gap := 10.0
	var rows := _bestiary_rows_per_page(area)
	return minf(BESTIARY_MAX_CARD_H, (area.size.y - 28.0 - gap * float(rows - 1)) / float(rows))

func _bestiary_turn(step: int) -> void:
	var pages := _bestiary_page_count(_codex_body())
	var next := clampi(_bestiary_page + step, 0, pages - 1)
	if next == _bestiary_page:
		return
	_bestiary_page = next
	AudioManager.play("ui")
	queue_redraw()

func _draw_bestiary(area: Rect2) -> void:
	var ids: Array = Balance.ZOMBIE_TYPES.keys()
	var gap := 10.0
	var rows_per_page := _bestiary_rows_per_page(area)
	var per_page := BESTIARY_COLS * rows_per_page
	var pages := _bestiary_page_count(area)
	_bestiary_page = clampi(_bestiary_page, 0, pages - 1)
	var card_w := (area.size.x - gap * float(BESTIARY_COLS - 1)) / float(BESTIARY_COLS)
	var card_h := _bestiary_card_h(area)
	var found := 0
	for id in ids:
		if GameState.enemy_discovered(String(id)):
			found += 1
	UiKit.draw_text(self, "FIELD NOTES  /  %d OF %d RECORDED" % [found, ids.size()],
		Vector2(area.position.x, area.position.y + 2), 9, Color(0.62, 0.52, 0.82))
	if pages > 1:
		UiKit.draw_text_right(self, "PAGE %d / %d  ·  UP / DOWN  PAGE" % [_bestiary_page + 1, pages],
			Vector2(area.end.x, area.position.y + 2), 9, Color(0.62, 0.52, 0.82))
	else:
		UiKit.draw_text_right(self, "Meet an enemy once to record how it fights and how to counter it.",
			Vector2(area.end.x, area.position.y + 2), 9, Color(0.4, 0.5, 0.6))
	var start := _bestiary_page * per_page
	for slot in per_page:
		var i := start + slot
		if i >= ids.size():
			break
		var id := String(ids[i])
		var def: Dictionary = Balance.ZOMBIE_TYPES[id]
		var col := slot % BESTIARY_COLS
		var row := int(slot / BESTIARY_COLS)
		var r := Rect2(
			area.position.x + col * (card_w + gap),
			area.position.y + 18.0 + row * (card_h + gap),
			card_w, card_h)
		_draw_enemy_card(id, def, r, GameState.enemy_discovered(id))

func _draw_enemy_card(id: String, def: Dictionary, r: Rect2, unlocked: bool) -> void:
	var accent := Balance.type_color(id) if unlocked else Color(0.36, 0.43, 0.50)
	var border := Color(accent.r, accent.g, accent.b, 0.5 if unlocked else 0.16)
	UiKit.draw_panel(self, r, Color(0.045, 0.058, 0.070, 0.95) if unlocked else Color(0.025, 0.034, 0.046, 0.9),
		border, 10, 1)
	draw_rect(Rect2(r.position.x + 1, r.position.y + 1, 3, r.size.y - 2),
		Color(accent.r, accent.g, accent.b, 0.8 if unlocked else 0.22))
	# Short cards (phone landscape) squeeze the icon and the text rhythm so the
	# counter note stays inside the card instead of spilling into the next row.
	var compact := r.size.y < 104.0
	var icon := Vector2(r.position.x + (24.0 if compact else 32.0), r.position.y + (28.0 if compact else 38.0))
	var icon_r := 15.0 if compact else 21.0
	if unlocked:
		draw_circle(icon, icon_r, Color(accent.r, accent.g, accent.b, 0.10))
		var icon_scale := 0.42 if compact else 0.58
		draw_set_transform(icon, 0.0, Vector2(icon_scale, icon_scale))
		EntityArt.zombie_shape(self, String(def.get("shape", "walker")), 24.0, accent)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(icon, icon_r - 3.0, Color(1, 1, 1, 0.045))
		draw_arc(icon, icon_r - 3.0, 0.0, TAU, 22, Color(1, 1, 1, 0.12), 1.5)
		UiKit.draw_text_center(self, "?", icon + Vector2(0, 1), 12 if compact else 15, Color(0.42, 0.5, 0.58))
	var text_x := r.position.x + (44.0 if compact else 58.0)
	var title := String(def.get("name", id)).to_upper() if unlocked else "???"
	UiKit.draw_text(self, title, Vector2(text_x, r.position.y + (21.0 if compact else 27.0)), 11 if compact else 13,
		Color("#e6edf6") if unlocked else Color(0.58, 0.65, 0.72))
	var role := "MELEE"
	if bool(def.get("is_boss", false)):
		role = "EVENT BOSS" if not String(def.get("event", "")).is_empty() else "BOSS"
	else:
		match String(def.get("behavior", "chase")):
			"golden":
				role = "RARE"
			"ranged":
				role = "RANGED"
			"burrow":
				role = "BURROWER"
			"support":
				role = "SUPPORT"
			"exploder":
				role = "EXPLODER"
	UiKit.draw_text_right(self, role,
		Vector2(r.end.x - 12.0, r.position.y + (20.0 if compact else 24.0)), 7 if compact else 8,
		Color(accent.r, accent.g, accent.b, 0.85) if unlocked else Color(0.38, 0.45, 0.52))
	if not unlocked:
		if compact:
			UiKit.draw_text(self, "UNRECORDED", Vector2(text_x, r.position.y + 36.0), 7,
				Color(0.4, 0.47, 0.55))
			UiKit.draw_text(self, "Encounter it to unlock its field notes.",
				Vector2(r.position.x + 10.0, r.position.y + 56.0), 8, Color(0.34, 0.41, 0.49),
				HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20.0)
		else:
			UiKit.draw_text(self, "UNRECORDED", Vector2(text_x, r.position.y + 43.0), 8,
				Color(0.4, 0.47, 0.55))
			UiKit.draw_text(self, "Encounter it to unlock its field notes.",
				Vector2(text_x, r.position.y + 62.0), 8, Color(0.34, 0.41, 0.49))
		return
	UiKit.draw_text(self, "HP %d   SPD %d   DMG %d" % [
		int(round(float(def.get("hp", 0.0)))), int(round(float(def.get("speed", 0.0)))),
		int(round(float(def.get("damage", 0.0))))],
		Vector2(text_x, r.position.y + (36.0 if compact else 44.0)), 7 if compact else 8, Color(0.52, 0.62, 0.70))
	if compact:
		UiKit.draw_text(self, String(def.get("counter", "No counter recorded.")),
			Vector2(r.position.x + 10.0, r.position.y + 56.0), 8, Color(0.66, 0.74, 0.82),
			HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20.0)
	else:
		UiKit.draw_text(self, "COUNTER", Vector2(r.position.x + 14.0, r.position.y + 72.0), 8,
			Color(0.72, 0.60, 0.38))
		UiKit.draw_wrapped(self, String(def.get("counter", "No counter recorded.")),
			Vector2(r.position.x + 14.0, r.position.y + 88.0), r.size.x - 28.0, 8,
			Color(0.66, 0.74, 0.82))

func _draw_event(area: Rect2, season_id: String) -> void:
	var season := Seasonal.season(season_id)
	var ids := UpgradeDatabase.event_ids(season_id)
	var found := Seasonal.cards_found(season_id)
	var active := Seasonal.active_id() == season_id
	var theme: Dictionary = season.get("theme", {})
	var tab_label := String(season.get("codex_tab", season_id.to_upper()))
	var cols := 3
	var gap := 10.0
	var card_w := (area.size.x - gap * float(cols - 1)) / float(cols)
	var card_h := minf(154.0, (area.size.y - 50.0 - gap) / 2.0)
	UiKit.draw_text(self, "%s  /  %d OF %d LIMITED CARDS COLLECTED" % [tab_label, found.size(), ids.size()],
		Vector2(area.position.x, area.position.y + 2), 9, theme.get("gold", Color(0.98, 0.76, 0.36)))
	UiKit.draw_text_right(self, ("LIVE  /  %s" % Seasonal.countdown_text(season_id)) if active else String(season.get("short_returns", "OFF SEASON")),
		Vector2(area.end.x, area.position.y + 2), 9, theme.get("ice", Color(0.64, 0.86, 1.0)) if active else Color(0.45, 0.55, 0.64))
	for i in ids.size():
		var id := String(ids[i])
		var def: Dictionary = UpgradeDatabase.get_upgrade(id)
		var col := i % cols
		var row := int(i / cols)
		var r := Rect2(area.position.x + float(col) * (card_w + gap),
			area.position.y + 18.0 + float(row) * (card_h + gap), card_w, card_h)
		var got := id in found
		var accent := Color(def.get("color", "#ff8fa3"))
		UiKit.draw_panel(self, r, Color(0.060, 0.052, 0.042, 0.97) if active else Color(0.032, 0.040, 0.050, 0.94),
			Color(accent.r, accent.g, accent.b, 0.55 if got else 0.22), 12, 1)
		draw_rect(Rect2(r.position.x + 1, r.position.y + 1, r.size.x - 2, 3),
			Color(accent.r, accent.g, accent.b, 0.9 if got else 0.35))
		var icon := Vector2(r.position.x + 27.0, r.position.y + 31.0)
		draw_circle(icon, 17.0, Color(accent.r, accent.g, accent.b, 0.13))
		UiKit.draw_icon(self, icon, 11.0, accent, String(def.get("icon", "gift")))
		UiKit.draw_text(self, String(def.get("name", id)).to_upper(), Vector2(r.position.x + 50.0, r.position.y + 26.0), 12,
			Color("#fff3e0") if active else Color(0.72, 0.77, 0.82))
		UiKit.draw_text_right(self, "COLLECTED" if got else ("AVAILABLE" if active else "OFF SEASON"),
			Vector2(r.end.x - 12.0, r.position.y + 24.0), 8,
			Color(accent.r, accent.g, accent.b, 0.9) if got else Color(0.52, 0.62, 0.70))
		var card := UpgradeDatabase.make_card(id, maxi(2, int(def.get("min_rarity", 2))))
		UiKit.draw_wrapped(self, String(card.get("value_text", "")), Vector2(r.position.x + 14.0, r.position.y + 54.0),
			r.size.x - 28.0, 9, Color(accent.r, accent.g, accent.b, 0.95))
		UiKit.draw_wrapped(self, String(def.get("desc", "")), Vector2(r.position.x + 14.0, r.position.y + 92.0),
			r.size.x - 28.0, 8, Color(0.70, 0.77, 0.84))
		UiKit.draw_text(self, String(def.get("flavor", "")), Vector2(r.position.x + 14.0, r.end.y - 12.0), 8,
			Color(0.55, 0.62, 0.70))
	var bosses: Array = Seasonal.bosses_defeated(season_id)
	var by := area.end.y - 1.0
	UiKit.draw_text(self, "EVENT BESTIARY", Vector2(area.position.x, by), 8, Color(0.62, 0.52, 0.42))
	var bx := area.position.x + 108.0
	for bid in Seasonal.bosses(season_id):
		var bname := String(Balance.ZOMBIE_TYPES.get(String(bid), {}).get("name", bid)).to_upper()
		var label := "%s  %s" % [bname, "DEFEATED" if String(bid) in bosses else "UNSEEN"]
		UiKit.draw_text(self, label, Vector2(bx, by), 8, Balance.type_color(String(bid)))
		bx += ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 18.0
	var target := int(season.get("collection_target", 3))
	var reward := int(season.get("collection_reward", 120.0))
	UiKit.draw_text_right(self, ("%d UNIQUE CARDS  +%d SOULS" % [target, reward]) if not Seasonal.collection_claimed(season_id) else "COLLECTION REWARD CLAIMED",
		Vector2(area.end.x, by), 8, Color(0.82, 0.72, 0.42))

func _draw_synergies(area: Rect2) -> void:
	var found := GameState.discovered_synergies()
	var n := Balance.SYNERGIES.size()
	# Keep every recipe on screen: widen to three columns (or shrink the cards)
	# whenever the body is too short for two columns of five.
	var cols := 2
	var rows := int(ceil(float(n) / float(cols)))
	var gap := 8.0
	var card_h := 82.0
	if (area.size.y - 24.0 - gap * float(rows - 1)) / float(rows) < card_h:
		cols = 3
		rows = int(ceil(float(n) / float(cols)))
	var max_h := (area.size.y - 24.0 - gap * float(rows - 1)) / float(rows)
	card_h = clampf(minf(96.0, max_h), 56.0, 96.0)
	var gap_x := 16.0
	var col_w := (area.size.x - gap_x * float(cols - 1)) / float(cols)
	var block_h := card_h * float(rows) + gap * float(rows - 1)
	var start_y := area.position.y + 18.0 + maxf(0.0, (area.size.y - 24.0 - block_h) * 0.5)
	for i in n:
		var syn: Dictionary = Balance.SYNERGIES[i]
		var col := i % cols
		var row := int(i / cols)
		var r := Rect2(area.position.x + col * (col_w + gap_x), start_y + row * (card_h + gap), col_w, card_h)
		_draw_synergy_card(syn, r, String(syn.id) in found)
	UiKit.draw_text(self, "RECIPES  /  %d FOUND" % found.size(), Vector2(area.position.x, area.position.y + 2), 9, Color(0.46, 0.66, 0.58))
	UiKit.draw_text_right(self, "A synergy activates as soon as both cards are owned.", Vector2(area.end.x, area.position.y + 2), 9, Color(0.4, 0.5, 0.6))

func _draw_synergy_card(syn: Dictionary, r: Rect2, unlocked: bool) -> void:
	var accent := Color("#ffd166") if unlocked else Color(0.36, 0.46, 0.54)
	var border := Color(accent.r, accent.g, accent.b, 0.55 if unlocked else 0.18)
	UiKit.draw_panel(self, r, Color(0.045, 0.075, 0.068, 0.96) if unlocked else Color(0.028, 0.044, 0.058, 0.9), border, 10, 1)
	draw_rect(Rect2(r.position.x + 1, r.position.y + 1, 3, r.size.y - 2), Color(accent.r, accent.g, accent.b, 0.75 if unlocked else 0.25))
	var recipe: Array = syn.get("upgrades", [])
	var names: Array = []
	for uid in recipe:
		var def: Dictionary = UpgradeDatabase.get_upgrade(String(uid))
		names.append(String(def.get("name", uid)).to_upper())
	var title := String(syn.get("name", ""))
	UiKit.draw_text(self, title, Vector2(r.position.x + 16, r.position.y + 24), 14, Color("#ffe3a3") if unlocked else Color(0.68, 0.76, 0.82))
	UiKit.draw_text_right(self, "DISCOVERED" if unlocked else "UNDISCOVERED", Vector2(r.end.x - 14, r.position.y + 21), 8, Color(0.82, 0.68, 0.34) if unlocked else Color(0.34, 0.43, 0.52))
	UiKit.draw_text(self, " + ".join(names), Vector2(r.position.x + 16, r.position.y + 43), 9,
		Color(0.55, 0.66, 0.74), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 32.0)
	var desc := String(syn.get("desc", ""))
	if not unlocked:
		desc = "Discover the pair to reveal its effect."
	# Leave the bottom-right corner free for the recipe pips.
	UiKit.draw_text(self, desc, Vector2(r.position.x + 16, r.position.y + 61), 9,
		Color(0.62, 0.7, 0.78) if unlocked else Color(0.34, 0.42, 0.5), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 66.0)
	var dots := 0
	for uid in recipe:
		var dot_x := r.end.x - 22.0 - float(recipe.size() - 1 - dots) * 16.0
		draw_circle(Vector2(dot_x, r.end.y - 15), 4.0, accent if unlocked else Color(1, 1, 1, 0.12))
		dots += 1

func _evolution_cols(area: Rect2) -> int:
	return 3 if area.size.x >= 640.0 else 1

func _evolution_rows(area: Rect2) -> int:
	return 2 if _evolution_cols(area) == 3 else 3

func _evolution_page_count(area: Rect2) -> int:
	var per_page := _evolution_cols(area) * _evolution_rows(area)
	return maxi(1, int(ceil(float(UpgradeDatabase.evolution_ids().size()) / float(per_page))))

func _evolution_turn(step: int) -> void:
	var pages := _evolution_page_count(_codex_body())
	var next := clampi(_evo_page + step, 0, pages - 1)
	if next != _evo_page:
		_evo_page = next
		AudioManager.play("ui")
		queue_redraw()

## The rects of the evolution cards on the current page, in id order. Shared by
## the draw pass and the --codex harness so both agree on the grid.
func _evolution_card_rects(area: Rect2) -> Array:
	var ids := UpgradeDatabase.evolution_ids()
	var cols := _evolution_cols(area)
	var rows := _evolution_rows(area)
	var per_page := cols * rows
	var pages := maxi(1, int(ceil(float(ids.size()) / float(per_page))))
	_evo_page = clampi(_evo_page, 0, pages - 1)
	var gap := EVO_GAP
	var card_w := (area.size.x - gap * float(cols - 1)) / float(cols)
	var card_h := (area.size.y - 22.0 - gap * float(rows - 1)) / float(rows)
	var out: Array = []
	var start := _evo_page * per_page
	for i in range(start, mini(ids.size(), start + per_page)):
		var local := i - start
		var col := local % cols
		var row := int(local / cols)
		out.append({
			"id": String(ids[i]),
			"rect": Rect2(area.position.x + col * (card_w + gap), area.position.y + 20.0 + row * (card_h + gap), card_w, card_h),
		})
	return out

func _draw_evolutions(area: Rect2) -> void:
	var ids := UpgradeDatabase.evolution_ids()
	var found := GameState.discovered_evolutions()
	var pages := _evolution_page_count(area)
	var cards := _evolution_card_rects(area)
	UiKit.draw_text(self, "EVOLUTION PATHS  /  %d OF %d DISCOVERED" % [found.size(), ids.size()],
		Vector2(area.position.x, area.position.y + 2), 9, Color(0.78, 0.64, 0.38))
	if pages > 1:
		UiKit.draw_text_right(self, "PAGE %d / %d  ·  UP / DOWN TO PAGE" % [_evo_page + 1, pages],
			Vector2(area.end.x, area.position.y + 2), 9, Color(0.4, 0.5, 0.6))
	else:
		UiKit.draw_text_right(self, "Own the recipe at the listed ranks, then take the evolution card.",
			Vector2(area.end.x, area.position.y + 2), 9, Color(0.4, 0.5, 0.6))
	for entry in cards:
		var id := String(entry.id)
		var def: Dictionary = UpgradeDatabase.get_upgrade(id)
		_draw_evolution_card(id, def, entry.rect, id in found)

func _draw_evolution_card(id: String, def: Dictionary, r: Rect2, unlocked: bool) -> void:
	var accent := Color("#ffb86b") if unlocked else Color(0.38, 0.48, 0.55)
	var border := Color(accent.r, accent.g, accent.b, 0.5 if unlocked else 0.18)
	UiKit.draw_panel(self, r, Color(0.055, 0.058, 0.044, 0.96) if unlocked else Color(0.028, 0.04, 0.052, 0.92), border, 10, 1)
	draw_rect(Rect2(r.position.x + 1, r.position.y + 1, r.size.x - 2, 3), Color(accent.r, accent.g, accent.b, 0.8 if unlocked else 0.25))
	var compact := r.size.y < 140.0
	var pad := 12.0
	UiKit.draw_text(self, "EVOLUTION", Vector2(r.position.x + pad, r.position.y + 15), 8, accent)
	UiKit.draw_text_right(self, "DISCOVERED" if unlocked else "LOCKED", Vector2(r.end.x - pad, r.position.y + 15), 7, accent)
	var icon_r := 15.0 if compact else 19.0
	var ic := Vector2(r.position.x + pad + icon_r + 2.0, r.position.y + (36.0 if compact else 44.0))
	draw_circle(ic, icon_r + 5.0, Color(accent.r, accent.g, accent.b, 0.07))
	draw_arc(ic, icon_r + 2.0, 0, TAU, 24, Color(accent.r, accent.g, accent.b, 0.34), 1.2, true)
	UiKit.draw_icon(self, ic, icon_r * 0.62, Color(String(def.get("color", "#ffb86b"))), String(def.get("icon", "damage")))
	var tx := ic.x + icon_r + 8.0
	var tw := r.end.x - tx - pad
	UiKit.draw_text(self, String(def.get("name", id)).to_upper(), Vector2(tx, r.position.y + (27.0 if compact else 34.0)),
		12 if compact else 15, Color("#ffe1b8") if unlocked else Color(0.72, 0.79, 0.85), HORIZONTAL_ALIGNMENT_LEFT, tw)
	UiKit.draw_wrapped(self, String(def.get("flavor", "")), Vector2(tx, r.position.y + (39.0 if compact else 50.0)),
		tw, 7, Color(0.48, 0.56, 0.64))
	# Requirement rows. Current stack count makes this useful during a run.
	var requires: Dictionary = def.get("requires", {})
	var ry := r.position.y + (62.0 if compact else 84.0)
	var step := 12.0 if compact else 17.0
	var running := not GameState.run_upgrades.is_empty()
	for rid in requires:
		var req_def: Dictionary = UpgradeDatabase.get_upgrade(String(rid))
		var need := int(requires[rid])
		var have := _stack_count(String(rid))
		var row_c := Color("#9ae6b4") if have >= need else Color(0.52, 0.6, 0.68)
		UiKit.draw_text(self, String(req_def.get("name", rid)).to_upper(), Vector2(r.position.x + pad, ry), 8, row_c)
		var rank_text := ("%d / %d" % [mini(have, need), need]) if running else ("x%d" % need)
		UiKit.draw_text_right(self, rank_text, Vector2(r.end.x - pad, ry), 8, row_c)
		UiKit.draw_progress(self, Rect2(r.position.x + pad, ry + 5.0, r.size.x - pad * 2.0, 3.0),
			clampf(float(have) / float(maxi(1, need)), 0.0, 1.0), accent if have >= need else Color(0.26, 0.34, 0.4), Color(0.02, 0.03, 0.04), 2)
		ry += step
	var ey := r.position.y + (88.0 if compact else 122.0)
	if not compact:
		UiKit.draw_text(self, "EFFECT", Vector2(r.position.x + pad, ey), 7, Color(0.48, 0.58, 0.66))
		ey += 11.0
	UiKit.draw_wrapped(self, _evolution_effect_text(id), Vector2(r.position.x + pad, ey),
		r.size.x - pad * 2.0, 7, Color(0.76, 0.84, 0.9) if unlocked else Color(0.56, 0.64, 0.72))

func _stack_count(id: String) -> int:
	if GameState.run_upgrades.is_empty():
		return 0
	return GameState.run_upgrades.get(id, []).size()
func _evolution_effect_text(id: String) -> String:
	match id:
		"inferno_engine": return "Blasts +25% radius; burn ticks 55% hotter."
		"railgun_engine": return "Shots pierce 8 targets; +18% damage and speed."
		"storm_engine": return "Shockwaves chain a second time; +15% chain rate."
		"sawblade": return "Blades hit 70% harder with a wider orbit; +1 blade."
		"absolute_zero": return "Cold hits build chill; 4 stacks freeze for 1.4s. Frozen take +25% damage; kills shatter for 75% in a 120 radius."
		"carpet_bomb": return "Explosions scatter 4 delayed bomblets (45% radius, 28% damage). Up to 10 carpets queued."
		"breach_volley": return "Each shot becomes 3 bolts (+1 pierce, 85% range). Bolts break shields for 2.5s and mark targets for +15% damage."
	var def: Dictionary = UpgradeDatabase.get_upgrade(id)
	var parts: Array = []
	for key in def.get("effects", {}):
		if not String(key).begins_with("evolve_"):
			parts.append(UpgradeDatabase.format_effect(String(key), float(def.effects[key])))
	return " · ".join(parts)
