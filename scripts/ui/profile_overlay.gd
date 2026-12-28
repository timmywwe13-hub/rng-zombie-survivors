extends Control
## PROFILE - a read-only local showcase opened from the main menu. It reports
## career, meta, discovery and the twenty achievement badges. Nothing here
## changes progression.

signal closed

var back_btn: Button
var t := 0.0
var _vp := Vector2.ZERO
var _compact := false
var _panel := Rect2()
var _scroll := 0.0
var _scroll_max := 0.0
var _content_h := 0.0

const BADGE_CARD_MIN := 44.0
const BADGE_GAP := 5.0
const BADGE_HEADER := 24.0

func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	UiKit.setup_menu_root(self)
	theme = UiKit.get_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process_unhandled_input(true)
	_build_ui()
	_layout()

func _build_ui() -> void:
	back_btn = UiKit.button("< Back", Vector2(124, 40))
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.pressed.connect(_close)
	add_child(back_btn)

func _layout() -> void:
	UiKit.refresh_menu_root(self)
	var vp := UiKit.design_size()
	var compact_now := (Mobile != null and Mobile.touch_ui) or vp.x < 900.0
	if vp == _vp and compact_now == _compact:
		return
	_compact = compact_now
	_vp = vp
	var margin := 18.0 if _compact else 32.0
	var top := 84.0 if _compact else 96.0
	_panel = Rect2(margin, top, vp.x - margin * 2.0, vp.y - top - 18.0)
	back_btn.position = Vector2(18, 18)
	back_btn.size = Vector2(148, 48) if _compact else Vector2(124, 40)

func _process(delta: float) -> void:
	t += delta
	if _vp != UiKit.design_size():
		_layout()
	queue_redraw()

func _close() -> void:
	AudioManager.play("ui")
	closed.emit()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll_by(72.0)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll_by(-72.0)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_scroll_by(-event.relative.y)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_DOWN, KEY_PAGEDOWN:
				_scroll_by(96.0)
				get_viewport().set_input_as_handled()
			KEY_UP, KEY_PAGEUP:
				_scroll_by(-96.0)
				get_viewport().set_input_as_handled()
			KEY_HOME:
				_scroll_by(-_scroll_max)
				get_viewport().set_input_as_handled()
			KEY_END:
				_scroll_by(_scroll_max)
				get_viewport().set_input_as_handled()

func _scroll_by(delta: float) -> void:
	if _scroll_max <= 1.0:
		return
	_scroll = clampf(_scroll + delta, 0.0, _scroll_max)
	queue_redraw()

func _career_rows() -> Array:
	var gifts := 0
	for sid in Seasonal.season_ids():
		gifts += int(Seasonal.block(String(sid)).get("gifts", 0))
	return [
		["BEST WAVE", "%d" % GameState.highest_wave()],
		["RUNS", "%d" % int(SaveManager.data.get("total_runs", 0))],
		["KILLS", _fmt(GameState.total_kills())],
		["BOSSES", "%d" % int(SaveManager.data.get("total_bosses", 0))],
		["GOLDEN CAUGHT", "%d" % int(SaveManager.data.get("total_golden", 0))],
		["SOULS EARNED", _fmt(int(float(SaveManager.data.get("total_souls_earned", 0.0))))],
		["PLAY TIME", _time_text(float(SaveManager.data.get("total_play_seconds", 0.0)))],
		["GIFTS OPENED", "%d" % gifts],
	]

func _meta_rows() -> Array:
	var nodes := 0
	for id in SkillTreeDatabase.NODES:
		if GameState.skill_rank(String(id)) > 0:
			nodes += 1
	var keys := 0
	for id in SkillTreeDatabase.keystone_ids():
		if GameState.has_keystone(String(id)):
			keys += 1
	return [
		["REBIRTHS", "%d" % GameState.rebirth_count()],
		["REBIRTH POINTS", _fmt(GameState.rebirth_points())],
		["TREE NODES", "%d / %d" % [nodes, SkillTreeDatabase.NODES.size()]],
		["KEYSTONES", "%d / %d" % [keys, SkillTreeDatabase.keystone_ids().size()]],
		["ACHIEVEMENTS", "%d / %d" % [GameState.achievements().size(), AchievementDatabase.count()]],
		["ACTIVE PACT", _pact_name()]
	]

func _discovery_rows() -> Array:
	var descent: Dictionary = SaveManager.data.get("descent", {})
	var base_total := 0
	for id in Balance.ZOMBIE_TYPES:
		if String(Balance.ZOMBIE_TYPES[id].get("event", "")) == "":
			base_total += 1
	var titles: Array = descent.get("titles", [])
	var daily: Dictionary = descent.get("daily", {})
	var daily_text := "OPEN"
	if String(daily.get("date", "")) == DailyRun.today():
		daily_text = "BANKED" if bool(daily.get("banked", false)) else "ATTEMPT %d" % int(daily.get("attempts", 0))
	var rows: Array = [
		["BESTIARY", "%d / %d" % [GameState.base_bestiary_count(), base_total]],
		["EVOLUTIONS", "%d / %d" % [GameState.discovered_evolutions().size(), UpgradeDatabase.evolution_ids().size()]],
		["SYNERGIES", "%d / %d" % [GameState.discovered_synergies().size(), Balance.SYNERGIES.size()]],
	]
	for sid in Seasonal.season_ids():
		var season_id := String(sid)
		var season := Seasonal.season(season_id)
		var tab := String(season.get("codex_tab", season_id.to_upper()))
		var prog := Seasonal.codex_progress(season_id)
		rows.append(["%s CARDS" % tab, "%d / %d" % [int(prog.found), int(prog.total)]])
		rows.append(["%s BOSSES" % tab, "%d / %d" % [Seasonal.bosses_defeated(season_id).size(), Seasonal.bosses(season_id).size()]])
		rows.append(["%s COLLECTION" % tab, "CLAIMED" if Seasonal.collection_claimed(season_id) else "NOT YET"])
	var cursed_seen: Array = descent.get("cursed_seen", [])
	var cursed_depth := int(SaveManager.data.get("cursed_depth", 0))
	var cursed_text := "NONE  ·  %d / %d SEEN" % [cursed_seen.size(), DescentDatabase.CURSED_CONTRACTS.size()]
	if cursed_depth > 0:
		cursed_text = "WAVE %d  ·  %d / %d SEEN" % [cursed_depth, cursed_seen.size(), DescentDatabase.CURSED_CONTRACTS.size()]
	rows.append_array([
		["DESCENT", "CLEARED" if bool(descent.get("cleared", false)) else "NOT YET"],
		["THREAT", "T%d UNLOCKED" % int(descent.get("threat_unlocked", 0))],
		["TITLES", "%d / 4" % titles.size()],
		["DAILY", daily_text],
		["CURSED DEPTH", cursed_text],
	])
	return rows

## v2.4 season records: one row set per season - badge/title + track, best
## run and Codex completion. Local only; old saves backfill to zero.
func _season_rows() -> Array:
	var rows: Array = []
	for sid in Seasonal.season_ids():
		var season_id := String(sid)
		var season := Seasonal.season(season_id)
		var name := String(season.get("name", season_id)).to_upper()
		var prog := Seasonal.track_progress(season_id)
		var record_text := ""
		if Seasonal.badge_earned(season_id):
			record_text = "BADGE + TITLE EARNED"
		elif int(prog.get("total", 0)) > 0:
			record_text = "TRACK %d/%d  ·  BADGE LOCKED" % [int(prog.get("done", 0)), int(prog.get("total", 0))]
		else:
			record_text = "COLLECTION CLAIMED" if Seasonal.collection_claimed(season_id) else "COLLECTION NOT YET"
		rows.append(["%s RECORD" % name, record_text])
		var best := Seasonal.best_run(season_id)
		var best_text := "NO RUNS YET"
		if int(best.get("wave", 0)) > 0:
			best_text = "WAVE %d  ·  ACT %d  ·  %s SOULS" % [int(best.get("wave", 0)), int(best.get("act", 0)), _fmt(int(best.get("souls", 0)))]
		rows.append(["%s BEST RUN" % name, best_text])
		var codex := Seasonal.codex_progress(season_id)
		var codex_text := "%d / %d CARDS" % [int(codex.get("found", 0)), int(codex.get("total", 0))]
		if bool(codex.get("complete", false)):
			codex_text += "  ·  COMPLETE"
		rows.append(["%s CODEX" % name, codex_text])
	return rows

func _seasons_height(columns: int) -> float:
	var rows := int(ceil(float(Seasonal.season_ids().size() * 3) / float(maxi(1, columns))))
	return 24.0 + float(rows) * (21.0 if columns >= 2 else 22.0) + 14.0

func _pact_name() -> String:
	var id := GameState.selected_pact()
	if id.is_empty():
		return "NO PACT"
	return String(PactDatabase.get_pact(id).get("name", id))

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

func _time_text(seconds: float) -> String:
	var total := int(seconds)
	var h := total / 3600
	var m := (total % 3600) / 60
	if h > 0:
		return "%dh %02dm" % [h, m]
	return "%dm %02ds" % [m, total % 60]

func _badges_height(columns: int) -> float:
	var rows := int(ceil(float(AchievementDatabase.count()) / float(maxi(1, columns))))
	return BADGE_HEADER + float(rows) * BADGE_CARD_MIN + float(rows - 1) * BADGE_GAP

func _content_height() -> float:
	if _compact:
		return 10.0 + 152.0 + 118.0 + 196.0 + _seasons_height(2) + _badges_height(2)
	return 10.0 + maxf(268.0 + 12.0 + 190.0 + 12.0 + _seasons_height(1), 202.0 + _badges_height(4))

func _draw() -> void:
	var vp := _vp
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.007, 0.011, 0.018, 0.92))
	var col := Color("#89c2ff")
	UiKit.draw_shadow(self, _panel, 22, 0.6)
	UiKit.draw_panel(self, _panel, Color(0.028, 0.04, 0.056, 0.985), Color(col.r, col.g, col.b, 0.28), 18, 1)
	var body := Rect2(_panel.position.x + 24, _panel.position.y + 96, _panel.size.x - 48, _panel.size.y - 118)
	_content_h = _content_height()
	_scroll_max = maxf(0.0, _content_h - body.size.y)
	_scroll = clampf(_scroll, 0.0, _scroll_max)
	draw_set_transform(Vector2(0.0, -_scroll))
	if _compact:
		_draw_compact(body)
	else:
		_draw_wide(body)
	draw_set_transform(Vector2.ZERO)
	var bg := Color(0.028, 0.04, 0.056, 0.985)
	var dim := Color(0.007, 0.011, 0.018, 0.95)
	# Full-width masks keep scrolled rows from leaking past the panel. The
	# panel header and footer are redrawn inside the mask afterwards.
	draw_rect(Rect2(0.0, 0.0, vp.x, body.position.y), dim)
	draw_rect(Rect2(_panel.position.x, 0.0, _panel.size.x, body.position.y), bg)
	draw_rect(Rect2(0.0, body.end.y, vp.x, vp.y - body.end.y), dim)
	draw_rect(Rect2(_panel.position.x, body.end.y, _panel.size.x, _panel.end.y - body.end.y), bg)
	draw_line(Vector2(_panel.position.x, body.position.y), Vector2(_panel.position.x, _panel.end.y), Color(col.r, col.g, col.b, 0.28), 1.0)
	draw_line(Vector2(_panel.end.x, body.position.y), Vector2(_panel.end.x, _panel.end.y), Color(col.r, col.g, col.b, 0.28), 1.0)
	draw_line(Vector2(_panel.position.x, _panel.end.y), Vector2(_panel.end.x, _panel.end.y), Color(col.r, col.g, col.b, 0.28), 1.0)
	var accent := Color("#ffd166")
	draw_rect(Rect2(_panel.position.x + 1, _panel.position.y, _panel.size.x - 2, 3), accent)
	UiKit.draw_text(self, "LOCAL SURVIVOR FILE", Vector2(_panel.position.x + 26, _panel.position.y + 24), 9, Color(0.55, 0.66, 0.78))
	UiKit.draw_text(self, "PROFILE", Vector2(_panel.position.x + 24, _panel.position.y + 56), 30, Color("#f1f6fd"))
	UiKit.draw_text_right(self, "%s  %d/%d BADGES" % [_pact_name(), GameState.achievements().size(), AchievementDatabase.count()],
		Vector2(_panel.end.x - 26, _panel.position.y + 30), 11, Color(0.78, 0.68, 0.4))
	UiKit.draw_text_right(self, "LIFETIME  READ ONLY  SAVED LOCALLY", Vector2(_panel.end.x - 26, _panel.position.y + 54), 9, Color(0.42, 0.52, 0.64))
	if _scroll_max > 1.0:
		var track := Rect2(_panel.end.x - 9.0, body.position.y + 2.0, 3.0, body.size.y - 4.0)
		draw_rect(track, Color(1, 1, 1, 0.06))
		var frac := body.size.y / _content_h
		var thumb_h := maxf(26.0, track.size.y * frac)
		var thumb_y := track.position.y + (track.size.y - thumb_h) * (_scroll / _scroll_max)
		draw_rect(Rect2(track.position.x, thumb_y, track.size.x, thumb_h), Color(0.56, 0.66, 0.78, 0.5))
		UiKit.draw_text_right(self, "SCROLL", Vector2(_panel.end.x - 18, _panel.position.y + 54), 8, Color(0.42, 0.52, 0.64))

func _draw_compact(body: Rect2) -> void:
	var y := body.position.y + 10.0
	y = _draw_section("CAREER", _career_rows(), Rect2(body.position.x, y, body.size.x, 152), 2)
	y = _draw_section("META", _meta_rows(), Rect2(body.position.x, y, body.size.x, 118), 2)
	y = _draw_section("DISCOVERY", _discovery_rows(), Rect2(body.position.x, y, body.size.x, 196), 2)
	y = _draw_section("SEASONS", _season_rows(), Rect2(body.position.x, y, body.size.x, _seasons_height(2)), 2)
	_draw_badges(Rect2(body.position.x, y, body.size.x, _badges_height(2)), 2)

func _draw_wide(body: Rect2) -> void:
	var left_w := minf(360.0, body.size.x * 0.36)
	var gap := 18.0
	var left := Rect2(body.position.x, body.position.y + 10.0, left_w, body.size.y - 10.0)
	var right := Rect2(body.position.x + left_w + gap, body.position.y + 10.0, body.size.x - left_w - gap, body.size.y - 10.0)
	_draw_section("CAREER", _career_rows(), Rect2(left.position.x, left.position.y, left.size.x, 268), 1)
	_draw_section("META", _meta_rows(), Rect2(left.position.x, left.position.y + 280, left.size.x, 190), 1)
	_draw_section("SEASONS", _season_rows(), Rect2(left.position.x, left.position.y + 482, left.size.x, _seasons_height(1)), 1)
	_draw_section("DISCOVERY", _discovery_rows(), Rect2(right.position.x, right.position.y, right.size.x, 190), 2)
	_draw_badges(Rect2(right.position.x, right.position.y + 202, right.size.x, maxf(_badges_height(4), right.size.y - 202.0)), 4)

func _draw_section(title_text: String, rows: Array, area: Rect2, columns: int) -> float:
	var title_h := 24.0
	var row_h := 21.0 if columns >= 2 else 22.0
	var rows_n := int(ceil(float(rows.size()) / float(maxi(1, columns))))
	UiKit.draw_text(self, title_text, area.position, 9, Color(0.52, 0.66, 0.82))
	draw_line(Vector2(area.position.x, area.position.y + 8), Vector2(area.end.x, area.position.y + 8), Color(1, 1, 1, 0.07), 1.0)
	var col_w := area.size.x / float(maxi(1, columns))
	for i in rows.size():
		var row: Array = rows[i]
		var cx := area.position.x + float(i % columns) * col_w
		var cy := area.position.y + title_h + float(int(i / columns)) * row_h
		UiKit.draw_text(self, String(row[0]), Vector2(cx, cy), 9, Color(0.46, 0.58, 0.70))
		UiKit.draw_text_right(self, String(row[1]), Vector2(cx + col_w - 12.0, cy), 10 if columns == 1 else 9, Color("#dbe7f5"))
	return area.position.y + title_h + float(rows_n) * row_h + 14.0

func _draw_badges(area: Rect2, columns: int) -> void:
	var ids := AchievementDatabase.all_ids()
	var rows := int(ceil(float(ids.size()) / float(maxi(1, columns))))
	var gap := 5.0
	var card_h := clampf((area.size.y - 26.0 - gap * float(rows - 1)) / float(maxi(1, rows)), BADGE_CARD_MIN, 58.0)
	var card_w := (area.size.x - gap * float(columns - 1)) / float(maxi(1, columns))
	UiKit.draw_text(self, "BADGES %d/%d" % [GameState.achievements().size(), ids.size()], area.position, 9, Color(0.78, 0.66, 0.38))
	UiKit.draw_text_right(self, "Locked badges show ??? and the criterion.", Vector2(area.end.x, area.position.y), 8, Color(0.42, 0.5, 0.6))
	for i in ids.size():
		var id := String(ids[i])
		var def := AchievementDatabase.get_achievement(id)
		var r := Rect2(area.position.x + float(i % columns) * (card_w + gap),
			area.position.y + 18.0 + float(int(i / columns)) * (card_h + gap), card_w, card_h)
		_draw_badge(String(id), def, r, GameState.achievement_unlocked(id))

func _draw_badge(id: String, def: Dictionary, r: Rect2, unlocked: bool) -> void:
	var accent := Color(String(def.get("color", "#ffd166"))) if unlocked else Color(0.36, 0.42, 0.50)
	UiKit.draw_panel(self, r, Color(0.045, 0.06, 0.076, 0.96) if unlocked else Color(0.026, 0.036, 0.048, 0.9),
		Color(accent.r, accent.g, accent.b, 0.45 if unlocked else 0.14), 7, 1)
	draw_rect(Rect2(r.position.x + 1, r.position.y + 1, 2, r.size.y - 2), Color(accent.r, accent.g, accent.b, 0.75 if unlocked else 0.22))
	UiKit.draw_text(self, String(def.get("name", id)) if unlocked else "???", Vector2(r.position.x + 7, r.position.y + 13), 8,
		Color("#ffe3a3") if unlocked else Color(0.58, 0.65, 0.74))
	UiKit.draw_text(self, String(def.get("desc", "")), Vector2(r.position.x + 7, r.position.y + 24), 7,
		Color(0.52, 0.64, 0.72) if unlocked else Color(0.38, 0.46, 0.56), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 14.0)
	if unlocked:
		UiKit.draw_text_right(self, "EARNED", Vector2(r.end.x - 6, r.position.y + 13), 6, Color(0.78, 0.66, 0.34))
	elif r.size.y >= 40.0:
		var prog := GameState.achievement_progress(id)
		var frac := clampf(float(prog.get("value", 0)) / float(maxi(1, int(prog.get("goal", 1)))), 0.0, 1.0)
		var bar := Rect2(r.position.x + 7, r.end.y - 9.0, r.size.x - 14.0, 3.0)
		draw_rect(bar, Color(1, 1, 1, 0.07))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color(accent.r, accent.g, accent.b, 0.65))
