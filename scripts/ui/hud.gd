extends Control
## HUD - a compact glass overlay: vitals, wave tracker, souls bank, boss bar,
## wave banners and toasts. Values are read from GameState every frame.
## Everything is laid out in design units and scaled up on touch screens.

signal pause_pressed
signal speed_pressed
signal restart_pressed

var game: Node = null
var wave := 1
var wave_quota := 10
var boss_active := false
var boss_hp := 1.0
var boss_max := 1.0
var boss_name := "ALPHA BRUTE"
var speed_value := 1.0
var wave_banner := ""
var wave_banner_color := Color.WHITE
var wave_banner_time := 0.0
var wave_banner_max := 1.0
var wave_banner_big := true
# Persistent "reconnecting" strip owned by the co-op link state (not the
# timed wave banner): stays up for as long as the link is being restored.
var link_banner := ""
var link_banner_color := Color("#ffa94d")
var toasts: Array = []
var upgrade_flash := 0.0
var damage_flash := 0.0
var t := 0.0
var k := 1.0
var safe := Vector2.ZERO
var _last_sig := -1.0
var _idle_clock := 0.0
var _pause_btn: Button
var _speed_btn: Button
var _restart_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.get_theme()
	var touch := Mobile != null and Mobile.touch_ui
	_pause_btn = _icon_button("II", "Pause (Esc)", 46.0 if not touch else 64.0)
	_pause_btn.pressed.connect(func(): AudioManager.play("ui"); pause_pressed.emit())
	add_child(_pause_btn)
	_speed_btn = _icon_button("1x", "Game speed (T)", 58.0 if not touch else 92.0)
	_speed_btn.add_theme_color_override("font_color", UiKit.ACCENT_2)
	_speed_btn.pressed.connect(func(): AudioManager.play("ui"); speed_pressed.emit())
	add_child(_speed_btn)
	_restart_btn = _icon_button("R", "Restart run", 42.0 if not touch else 64.0)
	_restart_btn.add_theme_color_override("font_color", UiKit.ORANGE)
	_restart_btn.pressed.connect(func(): AudioManager.play("ui"); restart_pressed.emit())
	add_child(_restart_btn)

func _icon_button(text: String, tip: String, w: float) -> Button:
	var b := UiKit.button(text, Vector2(w, 40), UiKit.ACCENT)
	var s := Mobile.ui_scale if (Mobile != null and Mobile.touch_ui) else 1.0
	b.add_theme_font_size_override("font_size", int(round(16.0 * s)))
	b.add_theme_stylebox_override("normal", UiKit.box(Color(0.04, 0.053, 0.072, 0.9), Color(1, 1, 1, 0.09), 10, 1, 10, 7))
	b.add_theme_stylebox_override("hover", UiKit.box(Color(0.09, 0.11, 0.145, 0.96), Color(1, 1, 1, 0.22), 10, 1, 10, 7))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color(0.04, 0.053, 0.072, 0.98), Color(1, 1, 1, 0.3), 10, 1, 10, 7))
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	return b

func setup(game_ref: Node) -> void:
	game = game_ref
	wave = int(GameState.run.get("wave", 1))
	wave_quota = int(GameState.run.get("wave_quota", 10))

var _tick_clock := 0.0

func _process(delta: float) -> void:
	# The overlay only needs ~20 Hz: it is a pile of text/panel draws and the
	# values behind it change far slower than the frame rate.
	_tick_clock += delta
	if _tick_clock < 0.09:
		return
	delta = _tick_clock
	_tick_clock = 0.0
	# GameState.run is the one source of truth for the wave. The old cached
	# copy was only refreshed by Game's own (never emitted) wave_changed signal,
	# so the tracker sat on the run's starting wave for the whole run.
	wave = int(GameState.run.get("wave", wave))
	wave_quota = int(GameState.run.get("wave_quota", wave_quota))
	# Defensive: every writer sets the wave and its quota together, but if a run
	# ever starts on a deeper wave (Fast Forward / Fast Start) with the quota of
	# a different wave, the tracker would show "WAVE 4" and the wrong kill goal.
	# Repair the cached quota instead of drawing a pairing that cannot happen.
	if wave_quota != GameState.wave_quota_for(wave):
		wave_quota = GameState.wave_quota_for(wave)
	t += delta
	wave_banner_time = maxf(0.0, wave_banner_time - delta)
	upgrade_flash = maxf(0.0, upgrade_flash - delta)
	damage_flash = maxf(0.0, damage_flash - delta)
	for item in toasts:
		item["life"] = float(item.life) - delta
	toasts = toasts.filter(func(item): return float(item.life) > 0.0)
	if Mobile != null:
		k = Mobile.ui_scale
		safe = Mobile.safe_origin()
	var m := _metrics()
	var vp: Vector2 = m.vp
	if _pause_btn != null:
		var h: float = m.btn_h
		var pause_w: float = m.btn_pw
		var speed_w: float = m.btn_sw
		var restart_w: float = m.btn_rw
		var right: float = vp.x - 20.0
		_pause_btn.size = Vector2(pause_w, h) * k
		_speed_btn.size = Vector2(speed_w, h) * k
		_restart_btn.size = Vector2(restart_w, h) * k
		_pause_btn.position = safe + Vector2(right - pause_w, 16) * k
		_speed_btn.position = safe + Vector2(right - pause_w - 8.0 - speed_w, 16) * k
		_restart_btn.position = safe + Vector2(right - pause_w - 8.0 - speed_w - 8.0 - restart_w, 16) * k
	# Redrawing the overlay is text-heavy, and text is the most expensive thing
	# to submit in the Web export. Only repaint when a displayed value moved, a
	# banner/toast is fading, or as a once-in-a-while safety net.
	var sig := _signature()
	_idle_clock += delta
	var animating := wave_banner_time > 0.0 or upgrade_flash > 0.0 or damage_flash > 0.0 or not toasts.is_empty() or not link_banner.is_empty()
	if sig != _last_sig or animating or _idle_clock >= 0.5:
		_last_sig = sig
		_idle_clock = 0.0
		queue_redraw()

func _signature() -> float:
	var run: Dictionary = GameState.run
	return (float(run.get("hp", 0.0)) + float(run.get("max_hp", 0.0)) * 1.7
		+ float(run.get("shield", 0.0)) * 2.3 + float(run.get("kills", 0)) * 3.1
		+ float(run.get("level", 1)) * 5.3 + float(run.get("xp", 0.0)) * 7.9
		+ float(run.get("souls_live", 0.0)) * 11.3 + float(int(float(run.get("elapsed", 0.0)))) * 13.7
		+ float(wave) * 17.1 + float(wave_quota) * 19.3 + speed_value * 23.9
		+ boss_hp * 29.1 + float(toasts.size()) * 31.1
		+ float(int(run.get("act", 1))) * 37.7 + float(int(run.get("threat", 0))) * 41.3
		+ float(run.get("contracts", []).size()) * 43.1 + float(run.get("boons", []).size()) * 47.9
		+ float(run.get("downed_left", 0.0)) * 53.3
		+ (1.0 if bool(run.get("last_stand_used", false)) else 0.0) * 59.7
		+ (1.0 if bool(run.get("daily", false)) else 0.0) * 61.1)

## Shared responsive layout in design units.
func _metrics() -> Dictionary:
	var vp := UiKit.design_size()
	var touch := Mobile != null and Mobile.touch_ui
	var btn_h := 64.0 if touch else 40.0
	var vitals := Rect2(20, 16, 324, 96)
	var souls_w := minf(236.0, vp.x - 40.0)
	var souls_y := 16.0 + btn_h + 10.0 if touch else 66.0
	var souls := Rect2(vp.x - 22.0 - souls_w, souls_y, souls_w, 46)
	var cx := vp.x * 0.5
	var gap_l := vitals.end.x + 12.0
	var gap_r := souls.position.x - 12.0
	var tracker_w := minf(380.0, vp.x - 40.0)
	var fits := cx - tracker_w * 0.5 >= gap_l and cx + tracker_w * 0.5 <= gap_r
	var tracker: Rect2
	if fits:
		tracker = Rect2(cx - tracker_w * 0.5, 14, tracker_w, 98)
	else:
		tracker = Rect2(20, vitals.end.y + 8.0, tracker_w, 92)
	var boss_y := maxf(vitals.end.y, souls.end.y) + 12.0
	if not fits:
		boss_y = maxf(tracker.end.y, souls.end.y) + 10.0
	var banner_y := tracker.end.y + 74.0
	if boss_active:
		banner_y = boss_y + 48.0 + 34.0
	return {
		"vp": vp, "fits": fits, "vitals": vitals, "tracker": tracker, "souls": souls,
		"boss_y": boss_y, "banner_y": banner_y, "toast_y": banner_y + 62.0,
		"btn_h": btn_h, "btn_pw": 64.0 if touch else 46.0,
		"btn_sw": 92.0 if touch else 58.0, "btn_rw": 64.0 if touch else 42.0,
	}

## One row per OTHER survivor: name, hp bar, and their state. A downed
## teammate shows the bleed-out clock; a teammate being revived shows the
## revive filling. Both are host decisions arriving as state, so the HUD never
## guesses - it draws what GameState says.
func _draw_party(vitals: Rect2) -> void:
	var others: Array = []
	for id in GameState.player_ids():
		if id == GameState.local_id:
			continue
		var p = GameState.player(id)
		if p != null:
			others.append(p)
	if others.is_empty():
		return
	var row_h := 34.0
	var w := vitals.size.x
	var top := vitals.end.y + 8.0
	var panel := Rect2(vitals.position.x, top, w, 10.0 + row_h * float(others.size()) + 8.0)
	UiKit.draw_shadow(self, panel, 14, 0.4)
	UiKit.draw_panel(self, panel, Color(0.035, 0.047, 0.067, 0.9), Color(1, 1, 1, 0.08), 14, 1)
	draw_rect(Rect2(panel.position.x + 18, panel.position.y, 54, 2), Color(0.29, 0.87, 0.5, 0.75))
	var y := top + 8.0
	for p in others:
		_draw_party_row(p, Vector2(vitals.position.x + 14, y), w - 28.0)
		y += row_h


func _draw_party_row(p, at: Vector2, w: float) -> void:
	var downed: bool = p.is_downed()
	var out: bool = p.is_out()
	var max_hp := maxf(1.0, float(p.run.get("max_hp", 1.0)))
	var hp := maxf(0.0, float(p.run.get("hp", 0.0)))
	var name_col := UiKit.TEXT
	var state := ""
	var state_col := UiKit.MUTED
	# v1.8 S5: a dropped teammate is still in the party. Saying so, with the
	# time left to come back, is the difference between a friend wondering
	# whether they were dropped and knowing they can rejoin.
	if p.disconnected:
		var wait_ms := int(p.reconnect_deadline_ms) - Time.get_ticks_msec()
		var left_s := maxf(0.0, float(wait_ms) / 1000.0)
		UiKit.draw_text(self, String(p.display_name).to_upper(), at + Vector2(0, 12), 11, Color(0.55, 0.6, 0.68))
		UiKit.draw_text_right(self, "LOST %.0fs" % ceil(left_s), at + Vector2(w, 12), 10, Color("#ffa94d"))
		var lost_bar := Rect2(at + Vector2(0, 18), Vector2(w, 9))
		UiKit.draw_progress(self, lost_bar, 1.0, Color(0.34, 0.28, 0.2), Color(0.1, 0.11, 0.13), 4)
		return
	if out:
		name_col = Color(0.45, 0.5, 0.58)
		state = "OUT"
		state_col = Color(0.5, 0.55, 0.62)
	elif downed:
		name_col = Color("#fbbf24")
		var left := maxf(0.0, float(p.run.get("downed_left", 0.0)))
		var rev := float(int(p.run.get("revive_ms", 0))) / float(GameState.REVIVE_MS)
		if rev > 0.0:
			state = "REVIVING %d%%" % int(rev * 100.0)
			state_col = Color("#34d399")
		else:
			state = "DOWN %.0fs" % ceil(left)
			state_col = Color("#f87171")
	UiKit.draw_text(self, String(p.display_name).to_upper(), at + Vector2(0, 12), 11, name_col)
	# v1.8 S6: a number for the link. Teammates need to know whether the game
	# is lagging or they are, and -1 means we have not heard back yet.
	if float(p.ping_ms) >= 0.0:
		var rtt := float(p.ping_ms)
		var q_col := Color("#34d399") if rtt < 90.0 else (Color("#fbbf24") if rtt < 220.0 else Color("#f87171"))
		# The HP numbers (or the downed/out state) sit at the right edge; the
		# link latency tucks in just left of them so the two never overlap.
		var ping_x := w - (72.0 if not state.is_empty() else (52.0 if not (downed or out) else 0.0))
		UiKit.draw_text_right(self, "%d ms" % int(rtt), at + Vector2(ping_x, 12), 10, q_col)
	UiKit.draw_text_right(self, state, at + Vector2(w, 12), 10, state_col)
	var bar := Rect2(at + Vector2(0, 18), Vector2(w, 9))
	var frac := 0.0 if (downed or out) else clampf(hp / max_hp, 0.0, 1.0)
	var col := Color("#4ade80")
	if downed:
		col = Color("#fbbf24")
	elif out:
		col = Color(0.4, 0.45, 0.52)
	UiKit.draw_progress(self, bar, frac, col, Color("#0d1a12"), 4)
	if not downed and not out:
		UiKit.draw_text_right(self, "%d/%d" % [int(ceil(hp)), int(round(max_hp))],
			at + Vector2(w, 12), 10, Color(0.75, 0.82, 0.9))


func on_wave_changed(w: int, quota: int) -> void:
	wave = w
	wave_quota = quota

func on_boss_spawned(boss: Node) -> void:
	boss_active = true
	boss_max = maxf(1.0, float(boss.max_hp))
	boss_hp = float(boss.hp)
	boss_name = "ALPHA BRUTE"
	if boss != null and boss.get("display_name") != null:
		boss_name = String(boss.display_name).to_upper()

func on_boss_hp_changed(current: float, maximum: float) -> void:
	boss_active = current > 0.0
	boss_max = maxf(1.0, maximum)
	boss_hp = current

func on_boss_ended() -> void:
	boss_active = false

func on_speed_changed(speed: float) -> void:
	speed_value = speed
	if _speed_btn != null:
		_speed_btn.text = "%sx" % String.num(speed, 0)

## Set ("RECONNECTING... 18s") or clear ("") the persistent link strip.
func set_link_banner(text: String, color: Color = Color("#ffa94d")) -> void:
	link_banner = text
	link_banner_color = color
	if is_inside_tree() and not text.is_empty():
		set_process(true)
	queue_redraw()


func show_banner(text: String, color: Color, big: bool = true) -> void:
	if not GameState.flourishes_enabled():
		# v1.7 access pass: players who skip flourishes still get the toast line,
		# they just never get the full-width centre banner.
		show_toast(text, color)
		return
	wave_banner = text
	wave_banner_color = color
	wave_banner_time = 1.8 if big else 1.2
	wave_banner_max = wave_banner_time
	wave_banner_big = big

## Dismisses the centre banner early. Bound to a key and to a tap, so a
## long-time player is never waiting on decoration to clear.
func skip_banner() -> void:
	if wave_banner_time > 0.0:
		wave_banner_time = minf(wave_banner_time, 0.12)

func show_toast(text: String, color: Color) -> void:
	toasts.append({"text": text, "color": color, "life": 2.6, "max": 2.6})
	while toasts.size() > 4:
		toasts.pop_front()

func flash_upgrade() -> void:
	upgrade_flash = 0.4
func _draw() -> void:
	var m := _metrics()
	var vp: Vector2 = m.vp
	var vitals: Rect2 = m.vitals
	var tracker: Rect2 = m.tracker
	var souls: Rect2 = m.souls
	var cx := vp.x * 0.5
	var touch := Mobile != null and Mobile.touch_ui
	draw_set_transform(safe, 0.0, Vector2(k, k))
	var hp := float(GameState.run.get("hp", 0.0))
	var max_hp := maxf(1.0, float(GameState.run.get("max_hp", 1.0)))
	var shield := float(GameState.run.get("shield", 0.0))
	var level := int(GameState.run.get("level", 1))
	var xp := float(GameState.run.get("xp", 0.0))
	var xp_need := maxf(1.0, float(GameState.run.get("xp_to_next", 10.0)))
	var kills := int(GameState.run.get("wave_kills", 0))
	var quota := maxi(1, int(GameState.run.get("wave_quota", wave_quota)))
	var run_souls := float(GameState.run.get("souls_live", 0.0))
	var elapsed := float(GameState.run.get("elapsed", 0.0))
	var hp_frac := clampf(hp / max_hp, 0.0, 1.0)
	var low := hp_frac < 0.3
	UiKit.draw_vignette(self, vp, 1.0)
	if upgrade_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.4, 1.0, 0.6, upgrade_flash * 0.04))
	# ------------------------------------------------------------------ vitals
	UiKit.draw_shadow(self, vitals, 14, 0.4)
	UiKit.draw_panel(self, vitals, Color(0.035, 0.047, 0.067, 0.9),
		Color(0.95, 0.32, 0.3, 0.55) if low else Color(1, 1, 1, 0.08), 14, 1)
	draw_rect(Rect2(vitals.position.x + 18, vitals.position.y, 54, 2),
		Color(0.95, 0.32, 0.3, 0.9) if low else Color(0.29, 0.87, 0.5, 0.9))
	var badge := Rect2(vitals.position.x + 12, vitals.position.y + 16, 44, 44)
	UiKit.draw_panel(self, badge, Color(0.07, 0.09, 0.12), Color(1, 1, 1, 0.1), 11, 1)
	UiKit.draw_text_center(self, "LV", Vector2(badge.get_center().x, badge.position.y + 15), 8, UiKit.MUTED)
	UiKit.draw_text_center(self, str(level), Vector2(badge.get_center().x, badge.position.y + 34), 20, Color("#fbbf24"))
	var hx := vitals.position.x + 68
	UiKit.draw_text(self, "HEALTH", Vector2(hx, vitals.position.y + 15), 9, UiKit.MUTED)
	UiKit.draw_text_right(self, "%d / %d" % [int(ceil(maxf(0.0, hp))), int(round(max_hp))],
		Vector2(vitals.end.x - 18, vitals.position.y + 15), 10, Color(0.9, 0.95, 1.0))
	var hp_rect := Rect2(hx, vitals.position.y + 22, vitals.size.x - 86, 15)
	UiKit.draw_progress(self, hp_rect, hp_frac, Color("#4ade80") if not low else Color("#f87171"), Color("#0d1a12"), 4)
	if hp_frac > 0.01:
		draw_rect(Rect2(hp_rect.position + Vector2(1, 1), Vector2((hp_rect.size.x - 2) * hp_frac, 2)),
			Color(1, 1, 1, 0.18))
	# Shield or thin status line under HP.
	if shield > 0.0:
		var sf := clampf(shield / max_hp, 0.0, 1.0)
		UiKit.draw_progress(self, Rect2(hx, vitals.position.y + 41, hp_rect.size.x, 6), sf, Color("#38bdf8"), Color("#0a1420"), 3)
		UiKit.draw_text_right(self, "SHIELD %d" % int(round(shield)), Vector2(vitals.end.x - 18, vitals.position.y + 58), 9, Color("#7dd3fc"))
	else:
		UiKit.draw_text_right(self, "NO SHIELD", Vector2(vitals.end.x - 18, vitals.position.y + 58), 9, Color(0.4, 0.47, 0.56))
	UiKit.draw_text(self, "ARMOR %d" % int(round(float(GameState.stats.get("armor", 0)))), Vector2(hx, vitals.position.y + 58), 10, Color(0.62, 0.7, 0.8))
	UiKit.draw_text(self, "REGEN %.1f/s" % float(GameState.stats.get("hp_regen", 0.0)), Vector2(hx, vitals.position.y + 75), 10, Color(0.5, 0.58, 0.68))
	UiKit.draw_text_right(self, "PICKUP %d" % int(round(float(GameState.stats.get("pickup_radius", 0)))), Vector2(vitals.end.x - 18, vitals.position.y + 75), 10, Color(0.5, 0.58, 0.68))
	# ------------------------------------------------------------ party panel
	# v1.8 S4: who else is in the run and how close they are to standing up.
	# Only drawn when there IS a party, so a solo run keeps the v1.7 HUD byte
	# for byte. A downed teammate is the one thing a co-op player must never
	# have to hunt for on screen.
	_draw_party(vitals)

	# ------------------------------------------------------------- wave tracker
	var tw := tracker.size.x
	UiKit.draw_shadow(self, tracker, 14, 0.4)
	UiKit.draw_panel(self, tracker, Color(0.035, 0.047, 0.067, 0.9), Color(1, 1, 1, 0.08), 14, 1)
	draw_rect(Rect2(tracker.position.x + 18, tracker.position.y, tw - 36, 2), Color(0.29, 0.87, 0.5, 0.85))
	var act_now := int(GameState.run.get("act", 1))
	var wave_title := ("ENDLESS  ·  WAVE %02d" % wave) if act_now > 4 else ("ACT %d / 4  ·  WAVE %02d" % [act_now, wave])
	UiKit.draw_text_center(self, wave_title, Vector2(tracker.get_center().x, tracker.position.y + 32), 23, UiKit.TEXT)
	var danger_col := UiKit.ORANGE if int(GameState.run.get("threat", 0)) < 5 else UiKit.RED
	if tw >= 330.0:
		var danger_rect := Rect2(tracker.position.x + 18, tracker.position.y + 10, 76, 20)
		UiKit.draw_pill(self, danger_rect, danger_col, 0.12, 6)
		UiKit.draw_text_center(self, "THREAT %d" % int(GameState.run.get("threat", 0)), Vector2(danger_rect.get_center().x, danger_rect.position.y + 14), 9, danger_col)
	UiKit.draw_text_right(self, "%d / %d KILLS" % [kills, quota], Vector2(tracker.end.x - 18, tracker.position.y + 24), 9, Color(0.72, 0.79, 0.88))
	var bar_w := maxf(80.0, tw - 68.0)
	UiKit.draw_progress(self, Rect2(tracker.get_center().x - bar_w * 0.5, tracker.position.y + 44, bar_w, 8), clampf(float(kills) / float(quota), 0.0, 1.0), Color("#4ade80"), Color("#0d1a13"), 4)
	UiKit.draw_text_center(self, _time_string(elapsed), Vector2(tracker.get_center().x, tracker.position.y + 70), 12, UiKit.MUTED)
	if tracker.size.y >= 90.0:
		var tags: Array = []
		if bool(GameState.run.get("daily", false)):
			tags.append("DAILY")
		var contract_count: int = GameState.run.get("contracts", []).size()
		var boon_count: int = GameState.run.get("boons", []).size()
		if contract_count > 0:
			var pacts: Array = []
			for cid in GameState.run.get("contracts", []):
				var def := DescentDatabase.contract(String(cid))
				pacts.append(String(def.get("name", cid)).to_upper())
			var pact_text := " · ".join(pacts.slice(0, 3))
			if pacts.size() > 3:
				pact_text += " +%d" % (pacts.size() - 3)
			tags.append(pact_text)
		if boon_count > 0:
			tags.append("%d BOON%s" % [boon_count, "" if boon_count == 1 else "S"])
		var cursed: Dictionary = GameState.run.get("cursed_contract", {})
		if not cursed.is_empty():
			tags.append("CURSED: %s D%d" % [String(cursed.get("name", "")).to_upper(), int(cursed.get("depth", 1))])
		if Seasonal.is_active():
			tags.append(String(Seasonal.active().get("hud_tag", "EVENT")))
		var sub := "  ·  ".join(tags) if not tags.is_empty() else "SURVIVE THE HORDE"
		var tag_col := Color("#ff8787") if not cursed.is_empty() else (Color(String(Seasonal.active().get("hud_color", "#94c8eb"))) if Seasonal.is_active() else Color(0.42, 0.5, 0.6))
		UiKit.draw_text_center(self, sub, Vector2(tracker.get_center().x, tracker.position.y + 86), 8, tag_col)
	# --------------------------------------------------------------- run souls
	var souls_w := souls.size.x
	UiKit.draw_shadow(self, souls, 12, 0.3)
	UiKit.draw_panel(self, souls, Color(0.035, 0.047, 0.067, 0.9), Color(1, 1, 1, 0.07), 12, 1)
	UiKit.draw_icon(self, Vector2(souls.position.x + 24, souls.get_center().y), 9.0, UiKit.GOLD, "soul")
	var bank_text := _fmt(int(round(GameState.souls())))
	UiKit.draw_text(self, _fmt(int(round(run_souls))), Vector2(souls.position.x + 42, souls.position.y + 27), 20, UiKit.GOLD)
	UiKit.draw_text(self, "RUN SOULS - BANKS AT END", Vector2(souls.position.x + 42, souls.position.y + 39), 8, UiKit.MUTED)
	UiKit.draw_text_right(self, "BANK", Vector2(souls.end.x - 14, souls.position.y + 22), 8, UiKit.MUTED)
	UiKit.draw_text_right(self, bank_text, Vector2(souls.end.x - 14, souls.position.y + 38), 11, Color(0.8, 0.86, 0.94))
	# ---------------------------------------------------------------- boss bar
	if boss_active:
		var boss_w := minf(580.0, vp.x - 40.0)
		var boss_panel := Rect2(cx - boss_w * 0.5, float(m.boss_y), boss_w, 48)
		UiKit.draw_shadow(self, boss_panel, 12, 0.4)
		UiKit.draw_panel(self, boss_panel, Color(0.055, 0.03, 0.04, 0.94), Color(0.95, 0.3, 0.3, 0.45), 12, 1)
		UiKit.draw_text(self, boss_name, Vector2(boss_panel.position.x + 16, boss_panel.position.y + 18), 10, Color("#fca5a5"))
		UiKit.draw_text_right(self, "%d / %d" % [int(round(maxf(0.0, boss_hp))), int(round(boss_max))],
			Vector2(boss_panel.end.x - 16, boss_panel.position.y + 18), 10, Color("#fecaca"))
		var frac := clampf(boss_hp / boss_max, 0.0, 1.0)
		UiKit.draw_progress(self, Rect2(boss_panel.position.x + 16, boss_panel.position.y + 26, boss_w - 32, 12), frac,
			Color("#f87171"), Color("#2a0d13"), 3)
	# ------------------------------------------------------------------ banner
	if wave_banner_time > 0.0:
		var fade := clampf(wave_banner_time / wave_banner_max, 0.0, 1.0)
		var age := wave_banner_max - wave_banner_time
		var pop := 1.0
		if age < 0.18:
			pop = 0.7 + (age / 0.18) * 0.3
		var big := wave_banner_big
		var fsize := int((34 if big else 22) * pop)
		var y: float = m.banner_y
		var bw := minf(520.0 if big else 420.0, vp.x - 40.0)
		var box := Rect2(cx - bw * 0.5, y - 30, bw, 52)
		UiKit.draw_panel(self, box, Color(0.02, 0.03, 0.045, 0.82 * fade), Color(wave_banner_color.r, wave_banner_color.g, wave_banner_color.b, 0.28 * fade), 10, 1)
		draw_rect(Rect2(box.position.x + 16, box.position.y + 12, 3, 28), Color(wave_banner_color.r, wave_banner_color.g, wave_banner_color.b, fade))
		draw_rect(Rect2(box.end.x - 19, box.position.y + 12, 3, 28), Color(wave_banner_color.r, wave_banner_color.g, wave_banner_color.b, fade))
		UiKit.draw_text_center(self, wave_banner, Vector2(cx, y + 2), fsize, Color(wave_banner_color.r, wave_banner_color.g, wave_banner_color.b, fade))
	if not link_banner.is_empty():
		var lf := 0.78 + 0.22 * sin(t * 5.0)
		var ly: float = m.banner_y + (58.0 if wave_banner_time > 0.0 else 0.0)
		var lw := minf(460.0, vp.x - 40.0)
		var lbox := Rect2(cx - lw * 0.5, ly - 22, lw, 40)
		var lc := link_banner_color
		UiKit.draw_panel(self, lbox, Color(0.02, 0.03, 0.045, 0.88), Color(lc.r, lc.g, lc.b, 0.55 * lf), 9, 1)
		draw_rect(Rect2(lbox.position.x + 14, lbox.position.y + 9, 3, 22), Color(lc.r, lc.g, lc.b, lf))
		draw_rect(Rect2(lbox.end.x - 17, lbox.position.y + 9, 3, 22), Color(lc.r, lc.g, lc.b, lf))
		UiKit.draw_text_center(self, link_banner, Vector2(cx, ly), int(18 * k), Color(lc.r, lc.g, lc.b, lf))
	# ------------------------------------------------------------------ toasts
	var ty: float = m.toast_y
	for item in toasts:
		var life := float(item.life)
		var f := clampf(life / 0.5, 0.0, 1.0) if life < 0.5 else 1.0
		if life > float(item.max) - 0.15:
			f = clampf((float(item.max) - life) / 0.15, 0.0, 1.0)
		var c: Color = item.color
		var text := String(item.text)
		var w := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 40.0
		w = minf(w, vp.x - 32.0)
		var box := Rect2(cx - w * 0.5, ty - 15, w, 30)
		UiKit.draw_panel(self, box, Color(0.025, 0.035, 0.05, 0.86 * f), Color(c.r, c.g, c.b, 0.28 * f), 8, 1)
		draw_rect(Rect2(box.position.x, box.position.y + 8, 3, 14), Color(c.r, c.g, c.b, f))
		UiKit.draw_text_center(self, text, Vector2(cx, ty + 5), 14, Color(c.r, c.g, c.b, f))
		ty += 36.0
	# ------------------------------------------------------- solo last stand
	var me = GameState.local_player()
	if me != null and me.is_downed():
		var left := maxf(0.0, float(me.run.get("downed_left", 0.0)))
		var stand := bool(me.run.get("last_stand", false)) and not bool(me.run.get("last_stand_used", false))
		var bw2 := minf(560.0, vp.x - 48.0)
		var by := vp.y * 0.5 - 52.0
		draw_rect(Rect2(0, by - 12, vp.x, 110), Color(0.02, 0.02, 0.03, 0.55))
		UiKit.draw_panel(self, Rect2(cx - bw2 * 0.5, by, bw2, 86),
			Color(0.06, 0.04, 0.04, 0.94), Color(1.0, 0.76, 0.28, 0.55), 12, 1)
		if stand:
			UiKit.draw_text_center(self, "LAST STAND", Vector2(cx, by + 28), 26, Color("#ffe066"))
			UiKit.draw_text_center(self, "SPACE / TAP - GET UP", Vector2(cx, by + 54), 16, UiKit.TEXT)
			UiKit.draw_text_center(self, "%.1fs" % left, Vector2(cx, by + 74), 13, Color("#fca5a5"))
		else:
			UiKit.draw_text_center(self, "DOWN", Vector2(cx, by + 34), 26, Color("#f87171"))
			UiKit.draw_text_center(self, "%.1fs" % left, Vector2(cx, by + 64), 16, UiKit.MUTED)
	# ---------------------------------------------------------------- XP footer
	var footer := Rect2(0, vp.y - 44, vp.x, 44)
	draw_rect(footer, Color(0.02, 0.028, 0.04, 0.9))
	draw_rect(Rect2(0, footer.position.y, vp.x, 1), Color(1, 1, 1, 0.06))
	UiKit.draw_text(self, "LEVEL %d" % level, Vector2(24, vp.y - 26), 13, Color("#7dd3fc"))
	UiKit.draw_text_right(self, "NEXT LEVEL %d XP" % int(maxf(0.0, xp_need - xp)), Vector2(vp.x - 24, vp.y - 26), 10, UiKit.MUTED)
	var xp_rect := Rect2(106, vp.y - 34, maxf(120.0, vp.x - 330.0), 12)
	UiKit.draw_progress(self, xp_rect, clampf(xp / xp_need, 0.0, 1.0), Color("#38bdf8"), Color("#0a1520"), 5)
	UiKit.draw_text_center(self, "%d / %d XP" % [int(xp), int(xp_need)], xp_rect.get_center(), 9, Color.WHITE)
	# ------------------------------------------------------------- debug + tips
	if bool(GameState.get_setting("show_counters", false)) and game != null:
		UiKit.draw_text_right(self, "FPS %d    ZOMBIES %d    BULLETS %d    GEMS %d" % [
			Engine.get_frames_per_second(), game.get_zombie_count(), game.get_bullet_count(), game.get_gem_count()
		], Vector2(vp.x - 24, vp.y - 56), 10, Color(0.55, 0.9, 0.72, 0.85))
	if elapsed < 7.0 and wave <= 2:
		var a := clampf(7.0 - elapsed, 0.0, 1.0) * 0.85
		if touch:
			UiKit.draw_text_center(self, "DRAG ANYWHERE TO MOVE  -  SHOOTING IS AUTOMATIC",
				Vector2(cx, vp.y - 68), 14, Color(0.85, 0.9, 0.96, a))
			UiKit.draw_text_center(self, "TAP TOP-RIGHT BUTTONS TO PAUSE OR CHANGE SPEED",
				Vector2(cx, vp.y - 50), 10, Color(0.6, 0.68, 0.78, a))
		else:
			UiKit.draw_text_center(self, "WASD / arrows / left stick to move  -  shooting is automatic",
				Vector2(cx, vp.y - 66), 14, Color(0.85, 0.9, 0.96, a))
			UiKit.draw_text_center(self, "ESC pause     T speed     F1 debug",
				Vector2(cx, vp.y - 48), 10, Color(0.6, 0.68, 0.78, a))

func _time_string(seconds: float) -> String:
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
