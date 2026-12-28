extends Control
## RESULTS / DEATH SCREEN - animated Soul breakdown and the next-run shortcuts.

const CodexOverlayScript := preload("res://scripts/ui/codex_overlay.gd")

signal retry_requested
signal menu_requested
signal skill_tree_requested
signal rebirth_requested

var results: Dictionary = {}
var game: Node = null
var animated_total := 0.0
var target_total := 0.0
var animation_t := 0.0
var auto_restart := false
var restart_countdown := Balance.AUTO_RESTART_SECONDS
var buttons: Array = []
var pressed_once := false
var codex_overlay: Control = null
var _compact := false

func _ready() -> void:
	UiKit.setup_menu_root(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiKit.get_theme()
	set_process_unhandled_input(true)
	_build()

func setup(p_results: Dictionary, game_ref: Node) -> void:
	results = p_results
	game = game_ref
	target_total = float(results.get("total", 0.0))
	if bool(results.get("daily", false)) and not bool(results.get("daily_paid", true)):
		target_total = float(results.get("unbanked_souls", target_total))
	animated_total = 0.0
	animation_t = 0.0
	auto_restart = bool(GameState.get_setting("auto_restart", false))
	restart_countdown = Balance.AUTO_RESTART_SECONDS
	if auto_restart and not bool(results.get("debug_no_auto", false)):
		restart_countdown = Balance.AUTO_RESTART_SECONDS
	_update_rebirth_button()
	if not buttons.is_empty():
		buttons[0].grab_focus()

func is_death_screen() -> bool:
	return true

func _build() -> void:
	var retry := UiKit.primary_button("Retry%s" % _key_hint("R"), UiKit.ACCENT, Vector2(190, 48))
	retry.pressed.connect(_retry)
	add_child(retry)
	buttons.append(retry)
	var tree := UiKit.button("Skill Tree%s" % _key_hint("S"), Vector2(190, 48), UiKit.ACCENT_2)
	tree.add_theme_font_size_override("font_size", 16)
	tree.pressed.connect(func(): _once(skill_tree_requested))
	add_child(tree)
	buttons.append(tree)
	var rebirth := UiKit.button("Rebirth%s" % _key_hint("B"), Vector2(190, 48), UiKit.GOLD)
	rebirth.add_theme_font_size_override("font_size", 16)
	rebirth.pressed.connect(func(): _once(rebirth_requested))
	add_child(rebirth)
	buttons.append(rebirth)
	var codex := UiKit.button("Codex%s" % _key_hint("C"), Vector2(190, 48), Color("#ffd166"))
	codex.add_theme_font_size_override("font_size", 16)
	codex.pressed.connect(_open_codex)
	add_child(codex)
	buttons.append(codex)
	var menu := UiKit.button("Main Menu%s" % _key_hint("M"), Vector2(190, 48), UiKit.MUTED)
	menu.add_theme_font_size_override("font_size", 16)
	menu.pressed.connect(func(): _once(menu_requested))
	add_child(menu)
	buttons.append(menu)
	_layout()

## Key hints are desktop-only; touch screens show the bare label.
func _key_hint(k: String) -> String:
	return "" if (Mobile != null and Mobile.touch_ui) else "  [%s]" % k

func _update_rebirth_button() -> void:
	if buttons.size() < 3:
		return
	var b: Button = buttons[2]
	if GameState.can_rebirth():
		b.disabled = false
		b.text = "Rebirth" if (Mobile != null and Mobile.touch_ui) else "Rebirth  [B]"
	else:
		b.disabled = true
		b.text = "Rebirth Locked"

func _process(delta: float) -> void:
	animation_t += delta
	var f := clampf(animation_t / 1.15, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - f, 3.0)
	animated_total = target_total * eased
	if auto_restart and not pressed_once:
		restart_countdown -= delta
		if restart_countdown <= 0.0:
			_retry()
	_layout()
	queue_redraw()

func _layout() -> void:
	UiKit.refresh_menu_root(self)
	var vp := UiKit.design_size()
	_compact = Mobile != null and (Mobile.touch_ui or vp.x < 1040.0 or vp.y < 660.0)
	var w := minf(960.0, vp.x - (28.0 if _compact else 48.0))
	var h := minf(620.0, vp.y - (28.0 if _compact else 48.0))
	var x := (vp.x - w) * 0.5
	var y := (vp.y - h) * 0.5
	var total_buttons := buttons.size()
	var gap := 10.0
	var bw := minf(190.0, (w - 40.0 - gap * float(total_buttons - 1)) / float(total_buttons))
	var start := vp.x * 0.5 - (bw * total_buttons + gap * (total_buttons - 1)) * 0.5
	var touch := Mobile != null and Mobile.touch_ui
	var bh := 52.0 if touch else 48.0
	var by := y + h - (68.0 if touch else 64.0)
	for i in buttons.size():
		buttons[i].position = Vector2(start + i * (bw + gap), by)
		buttons[i].size = Vector2(bw, bh)

func _retry() -> void:
	if pressed_once:
		return
	pressed_once = true
	AudioManager.play("ui")
	retry_requested.emit()

func _once(sig: Signal) -> void:
	if pressed_once:
		return
	pressed_once = true
	AudioManager.play("ui")
	sig.emit()

func _open_codex() -> void:
	if codex_overlay != null or pressed_once:
		return
	AudioManager.play("ui")
	var overlay = CodexOverlayScript.new()
	add_child(overlay)
	overlay.closed.connect(_on_codex_closed)
	codex_overlay = overlay
	overlay.open()

func _on_codex_closed() -> void:
	codex_overlay = null
	if buttons.size() >= 4:
		buttons[3].grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if codex_overlay != null:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo or pressed_once:
		return
	match event.keycode:
		KEY_R:
			_retry()
		KEY_S:
			_once(skill_tree_requested)
		KEY_B:
			if GameState.can_rebirth():
				_once(rebirth_requested)
		KEY_M, KEY_ESCAPE:
			_once(menu_requested)

func _draw() -> void:
	var vp := UiKit.design_size()
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.006, 0.004, 0.007, 0.94))
	for i in 14:
		var f := float(i) / 14.0
		draw_rect(Rect2(0, vp.y * f, vp.x, vp.y / 14.0 + 1),
			Color(0.05 + f * 0.02, 0.012 + f * 0.012, 0.014 + f * 0.012, 0.4))
	draw_circle(Vector2(vp.x * 0.5, 40), 360.0, Color(0.85, 0.16, 0.18, 0.05))
	UiKit.draw_dot_grid(self, vp, 64.0, Color(0.9, 0.4, 0.4, 0.03))
	var w := minf(960.0, vp.x - (28.0 if _compact else 48.0))
	var h := minf(620.0, vp.y - (28.0 if _compact else 48.0))
	var x := (vp.x - w) * 0.5
	var y := (vp.y - h) * 0.5
	if _compact:
		_draw_compact(vp, x, y, w, h)
		return
	UiKit.draw_shadow(self, Rect2(x, y, w, h), 22, 0.5)
	var cleared := bool(results.get("cleared", false))
	var edge := Color(0.95, 0.75, 0.3, 0.38) if cleared else Color(0.95, 0.35, 0.35, 0.28)
	var head_col := Color("#fbbf24") if cleared else Color("#f87171")
	UiKit.draw_panel(self, Rect2(x, y, w, h), Color("#0b0d14"), edge, 20, 1)
	draw_rect(Rect2(x + 20, y, w - 40, 3), Color(edge.r, edge.g, edge.b, 0.95))
	# Header.
	UiKit.draw_text_center(self, "DESCENT CLEARED" if cleared else "THE HORDE WON THIS ROUND",
		Vector2(vp.x * 0.5, y + 34), 9, Color(0.78, 0.64, 0.32) if cleared else Color(0.6, 0.42, 0.46))
	UiKit.draw_text_center(self, "RUN COMPLETE" if cleared else "RUN OVER",
		Vector2(vp.x * 0.5, y + 80), 48, head_col)
	var wpill := Rect2(vp.x * 0.5 - 92, y + 96, 184, 38)
	UiKit.draw_panel(self, wpill, Color(0.13, 0.1, 0.05, 0.85), Color(1, 0.78, 0.3, 0.45), 10, 1)
	UiKit.draw_text_center(self, "WAVE %d" % int(results.get("wave", 1)), Vector2(vp.x * 0.5, wpill.get_center().y), 24, Color("#fbbf24"))
	var meta := [
		["LEVEL %d" % int(results.get("level", 1)), Color("#7dd3fc")],
		[_time_string(float(results.get("elapsed", 0.0))), Color(0.78, 0.84, 0.92)],
		["%s KILLS" % _fmt(int(results.get("kills", 0))), Color("#fca5a5")],
	]
	var mw := 130.0
	var mx := vp.x * 0.5 - (mw * 3.0 + 16.0) * 0.5
	for m in meta:
		UiKit.draw_pill(self, Rect2(mx, y + 144, mw, 22), m[1], 0.08, 6)
		UiKit.draw_text_center(self, String(m[0]), Vector2(mx + mw * 0.5, y + 159), 9, m[1])
		mx += mw + 8.0
	UiKit.draw_text_center(self, _context_line(), Vector2(vp.x * 0.5, y + 174), 8, Color(0.52, 0.62, 0.74))
	UiKit.draw_text_center(self, "START WAVE %d   ·   BOSSES %d   ·   GOLDEN %d CAUGHT / %d ESCAPED" % [
		int(results.get("start_wave", 1)), int(results.get("bosses", 0)), int(results.get("golden", 0)), int(results.get("golden_escaped", 0))],
		Vector2(vp.x * 0.5, y + 186), 7, Color(0.38, 0.46, 0.56))
	draw_line(Vector2(x + 44, y + 194), Vector2(x + w - 44, y + 194), Color(1, 1, 1, 0.07), 1.0)
	# Left column: soul breakdown.
	var lx := x + 54.0
	var lw := w * 0.46
	var ly := y + 214.0
	UiKit.draw_text(self, "SOUL BREAKDOWN", Vector2(lx, ly), 11, Color("#fbbf24"))
	ly += 28.0
	var rows := [
		["Highest wave", "x%d" % int(results.get("wave", 1)), float(results.get("wave_souls", 0.0))],
		["Zombies killed", "x%s" % _fmt(int(results.get("kills", 0))), float(results.get("kill_souls", 0.0))],
		["Bosses killed", "x%d" % int(results.get("bosses", 0)), float(results.get("boss_souls", 0.0))],
		["Golden caught", "x%d" % int(results.get("golden", 0)), float(results.get("golden_souls", 0.0))],
		["Soul drops", "collected", float(results.get("drop_souls", 0.0))],
	]
	for i in rows.size():
		var row: Array = rows[i]
		if i % 2 == 0:
			draw_rect(Rect2(lx - 8, ly - 13, lw + 8, 30), Color(1, 1, 1, 0.018))
		UiKit.draw_text(self, String(row[0]), Vector2(lx, ly), 13, Color(0.74, 0.8, 0.88))
		UiKit.draw_text(self, String(row[1]), Vector2(lx + 178, ly), 10, Color(0.4, 0.48, 0.58))
		UiKit.draw_text_right(self, "+%s" % _fmt(int(round(float(row[2])))), Vector2(lx + lw, ly), 15, Color("#fbbf24"))
		ly += 32.0
	draw_line(Vector2(lx, ly - 4), Vector2(lx + lw, ly - 4), Color(1, 1, 1, 0.07), 1.0)
	UiKit.draw_text(self, "Soul multiplier", Vector2(lx, ly + 16), 12, Color(0.52, 0.6, 0.7))
	UiKit.draw_text_right(self, "x%.2f" % float(results.get("soul_mult", 1.0)), Vector2(lx + lw, ly + 16), 12, Color("#5eead4"))
	var bonus_rows: Array = []
	var threat_bonus := (float(results.get("threat_soul_mult", 1.0)) - 1.0) * 100.0
	if absf(threat_bonus) >= 0.5:
		bonus_rows.append(["Threat %d" % int(results.get("threat", 0)), threat_bonus, Color("#fca5a5")])
	var contract_bonus := (float(results.get("contract_soul_mult", 1.0)) - 1.0) * 100.0
	if absf(contract_bonus) >= 0.5:
		bonus_rows.append(["Contracts", contract_bonus, Color("#fdba74")])
	var cursed_bonus := (float(results.get("cursed_soul_mult", 1.0)) - 1.0) * 100.0
	if absf(cursed_bonus) >= 0.5:
		bonus_rows.append(["Cursed Contract", cursed_bonus, Color("#ff8787")])
	# Three bonus rows (Threat + Contract + Curse) need a tighter rhythm so the
	# total card still clears the footer line.
	var bonus_step := 15.0 if bonus_rows.size() <= 2 else 13.0
	for i in bonus_rows.size():
		var br: Array = bonus_rows[i]
		UiKit.draw_text(self, String(br[0]), Vector2(lx, ly + 32 + i * bonus_step), 10, Color(0.6, 0.68, 0.78))
		UiKit.draw_text_right(self, "+%d%% Souls" % int(round(float(br[1]))), Vector2(lx + lw, ly + 32 + i * bonus_step), 10, br[2])
	var total_h := 78.0 if bonus_rows.size() <= 2 else 60.0
	var total_card := Rect2(lx, ly + 30 + bonus_rows.size() * bonus_step, lw + 8, total_h)
	UiKit.draw_panel(self, total_card, Color(0.1, 0.08, 0.03, 0.5), Color(1, 0.78, 0.3, 0.22), 10, 1)
	UiKit.draw_text(self, _total_label(), Vector2(lx + 14, total_card.position.y + (20.0 if total_h >= 78.0 else 15.0)), 9, Color(0.8, 0.66, 0.36))
	UiKit.draw_text(self, _fmt(int(round(animated_total))), Vector2(lx + 14, total_card.position.y + (60.0 if total_h >= 78.0 else 47.0)), 36 if total_h >= 78.0 else 30, Color("#fbbf24"))
	UiKit.draw_text_right(self, _bank_note(), Vector2(total_card.position.x + total_card.size.x - 14, total_card.position.y + total_card.size.y - (14.0 if total_h >= 78.0 else 9.0)), 7, Color(0.5, 0.44, 0.3))
	# Right column: damage breakdown + lifetime.
	var rx := x + w * 0.54
	var rw := x + w - 54.0 - rx
	var ry := y + 214.0
	UiKit.draw_text(self, "DAMAGE BREAKDOWN", Vector2(rx, ry), 11, Color("#7dd3fc"))
	var by: Dictionary = results.get("damage_by", {})
	var total_damage := float(results.get("damage_dealt", 0.0))
	if total_damage <= 0.0:
		for key in by:
			total_damage += float(by[key])
	var sources := [
		["bullet", "Bullets", Color("#ffe066")],
		["explosive", "Explosions", Color("#ff922b")],
		["burn", "Burn", Color("#ff6b6b")],
		["chain", "Chain lightning", Color("#d0bfff")],
		["orbit", "Orbit blades", Color("#63e6be")],
		["shockwave", "Shockwave", Color("#b197fc")],
		["shatter", "Shatter", Color("#74c0fc")],
	]
	ry += 25.0
	for s in sources:
		var amount := float(by.get(String(s[0]), 0.0))
		var share := amount / maxf(1.0, total_damage)
		UiKit.draw_text(self, String(s[1]), Vector2(rx, ry), 10, Color(0.62, 0.7, 0.8))
		UiKit.draw_text_right(self, "%s  %d%%" % [_fmt(int(round(amount))), int(round(share * 100.0))], Vector2(rx + rw, ry), 10, s[2])
		UiKit.draw_progress(self, Rect2(rx, ry + 4, rw, 3), share, s[2], Color(1, 1, 1, 0.035), 2)
		ry += 21.0
	UiKit.draw_text(self, "TOTAL DAMAGE", Vector2(rx, ry + 6), 9, Color(0.48, 0.58, 0.68))
	UiKit.draw_text_right(self, "%s   ·   %s DPS" % [_fmt(int(round(total_damage))), _fmt(int(round(total_damage / maxf(1.0, float(results.get("elapsed", 0.0))))))], Vector2(rx + rw, ry + 6), 10, Color(0.8, 0.86, 0.94))
	draw_line(Vector2(rx, ry + 18), Vector2(rx + rw, ry + 18), Color(1, 1, 1, 0.07), 1.0)
	ry += 34.0
	UiKit.draw_text(self, "LIFETIME", Vector2(rx, ry), 10, Color("#fbbf24"))
	ry += 20.0
	for d in [
		["Best wave", "%d" % GameState.highest_wave()],
		["Total kills", _fmt(GameState.total_kills())],
		["Souls bank", _fmt(int(round(GameState.souls())))],
	]:
		UiKit.draw_text(self, String(d[0]), Vector2(rx, ry), 11, Color(0.48, 0.56, 0.66))
		UiKit.draw_text_right(self, String(d[1]), Vector2(rx + rw, ry), 12, Color(0.74, 0.8, 0.88))
		ry += 20.0
	# Rebirth callout.
	var call := Rect2(rx, ry + 8, rw, 46)
	if GameState.can_rebirth():
		UiKit.draw_panel(self, call, Color(0.12, 0.09, 0.03, 0.7), Color(1, 0.78, 0.3, 0.3), 9, 1)
		UiKit.draw_text(self, "REBIRTH READY", Vector2(rx + 12, call.position.y + 19), 9, Color("#fbbf24"))
		UiKit.draw_text_right(self, "+%d RP" % GameState.rebirth_gain(), Vector2(rx + rw - 12, call.position.y + 30), 14, Color("#fbbf24"))
		UiKit.draw_text(self, "Reset the run, keep permanent power.", Vector2(rx + 12, call.position.y + 34), 8, Color(0.55, 0.48, 0.35))
	else:
		UiKit.draw_panel(self, call, Color(0.055, 0.06, 0.075, 0.7), Color(1, 1, 1, 0.06), 9, 1)
		UiKit.draw_text(self, "REBIRTH LOCKED", Vector2(rx + 12, call.position.y + 19), 9, Color(0.55, 0.62, 0.72))
		UiKit.draw_text_right(self, "wave %d / %d" % [GameState.highest_wave(), int(Balance.REBIRTH_MIN_WAVE)],
			Vector2(rx + rw - 12, call.position.y + 30), 9, Color(0.55, 0.62, 0.72))
	# Footer.
	if auto_restart:
		UiKit.draw_text(self, "Auto-restart in %.1f s" % maxf(0.0, restart_countdown), Vector2(lx, y + h - 78), 12, Color("#96f2d7"))
	else:
		UiKit.draw_text(self, "Souls are kept between runs - spend them in the Skill Tree.",
			Vector2(lx, y + h - 78), 10, Color(0.42, 0.5, 0.6))
	# Solid footer rail so the HUD behind the panel cannot bleed through the hint.
	draw_rect(Rect2(0, vp.y - 44, vp.x, 44), Color(0.012, 0.015, 0.022, 0.985), true)
	draw_line(Vector2(0, vp.y - 44), Vector2(vp.x, vp.y - 44), Color(1, 1, 1, 0.07), 1.0)
	UiKit.draw_text_center(self, "R retry      S skill tree      B rebirth      C codex      M main menu", Vector2(vp.x * 0.5, vp.y - 15), 8, Color(0.4, 0.47, 0.56))

func _context_line() -> String:
	var parts: Array = []
	var act := int(results.get("act", 1))
	parts.append("ENDLESS" if act > 4 else "ACT %s" % _roman(act))
	parts.append("THREAT %d" % int(results.get("threat", 0)))
	if bool(results.get("daily", false)):
		parts.append("DAILY PRACTICE" if bool(results.get("daily_practice", false)) else "DAILY")
	var contracts: Array = results.get("contracts", [])
	var boons: Array = results.get("boons", [])
	if not contracts.is_empty():
		parts.append("%d CONTRACT%s" % [contracts.size(), "" if contracts.size() == 1 else "S"])
	var cursed: Dictionary = results.get("cursed_contract", {})
	if not cursed.is_empty():
		parts.append("CURSED: %s D%d" % [String(cursed.get("name", "")).to_upper(), int(cursed.get("depth", 1))])
	if not boons.is_empty():
		parts.append("%d BOON%s" % [boons.size(), "" if boons.size() == 1 else "S"])
	return "  ·  ".join(parts)

func _bank_note() -> String:
	if bool(results.get("daily", false)):
		if bool(results.get("daily_practice", false)):
			return "PRACTICE - NOTHING WRITTEN"
		if not bool(results.get("daily_paid", true)):
			return "ALREADY BANKED TODAY"
	return "BANKED AUTOMATICALLY"

func _total_label() -> String:
	if bool(results.get("daily", false)) and not bool(results.get("daily_paid", true)):
		return "RUN VALUE - NOT BANKED"
	return "TOTAL SOULS EARNED"

func _roman(n: int) -> String:
	var table := ["", "I", "II", "III", "IV", "V", "VI"]
	return table[clampi(n, 0, table.size() - 1)]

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

## Phone-sized results panel: big total, compact breakdown, no wall of stats.
func _draw_compact(vp: Vector2, x: float, y: float, w: float, h: float) -> void:
	UiKit.draw_shadow(self, Rect2(x, y, w, h), 22, 0.5)
	var cleared := bool(results.get("cleared", false))
	var edge := Color(0.95, 0.75, 0.3, 0.38) if cleared else Color(0.95, 0.35, 0.35, 0.28)
	UiKit.draw_panel(self, Rect2(x, y, w, h), Color("#0b0d14"), edge, 20, 1)
	draw_rect(Rect2(x + 20, y, w - 40, 3), Color(edge.r, edge.g, edge.b, 0.95))
	var cx := vp.x * 0.5
	UiKit.draw_text_center(self, "DESCENT CLEARED" if cleared else "THE HORDE WON THIS ROUND",
		Vector2(cx, y + 20), 8, Color(0.78, 0.64, 0.32) if cleared else Color(0.6, 0.42, 0.46))
	UiKit.draw_text_center(self, "RUN COMPLETE" if cleared else "RUN OVER",
		Vector2(cx, y + 52), 28, Color("#fbbf24") if cleared else Color("#f87171"))
	var wpill := Rect2(cx - 84, y + 60, 168, 28)
	UiKit.draw_panel(self, wpill, Color(0.13, 0.1, 0.05, 0.85), Color(1, 0.78, 0.3, 0.45), 10, 1)
	UiKit.draw_text_center(self, "WAVE %d" % int(results.get("wave", 1)), wpill.get_center(), 19, Color("#fbbf24"))
	var meta := [
		["LEVEL %d" % int(results.get("level", 1)), Color("#7dd3fc")],
		[_time_string(float(results.get("elapsed", 0.0))), Color(0.78, 0.84, 0.92)],
		["%s KILLS" % _fmt(int(results.get("kills", 0))), Color("#fca5a5")],
	]
	var mw := minf(120.0, (w - 60.0) / 3.0 - 8.0)
	var mx := cx - (mw * 3.0 + 16.0) * 0.5
	for m in meta:
		UiKit.draw_pill(self, Rect2(mx, y + 98, mw, 20), m[1], 0.08, 6)
		UiKit.draw_text_center(self, String(m[0]), Vector2(mx + mw * 0.5, y + 112), 8, m[1])
		mx += mw + 8.0
	UiKit.draw_text_center(self, _context_line(), Vector2(cx, y + 130), 8, Color(0.52, 0.62, 0.74))
	draw_line(Vector2(x + 30, y + 142), Vector2(x + w - 30, y + 142), Color(1, 1, 1, 0.07), 1.0)
	var top := y + 158.0
	var lx := x + 30.0
	var col_w := (w - 60.0) * 0.5
	var rx := lx + col_w + 20.0
	var rw := col_w
	# Left: soul breakdown.
	UiKit.draw_text(self, "SOUL BREAKDOWN", Vector2(lx, top), 9, Color("#fbbf24"))
	var ly := top + 20.0
	var rows := [
		["Highest wave", float(results.get("wave_souls", 0.0))],
		["Zombies killed", float(results.get("kill_souls", 0.0))],
		["Bosses killed", float(results.get("boss_souls", 0.0))],
		["Golden caught", float(results.get("golden_souls", 0.0))],
		["Soul drops", float(results.get("drop_souls", 0.0))],
	]
	for i in rows.size():
		var row: Array = rows[i]
		if i % 2 == 0:
			draw_rect(Rect2(lx - 8, ly - 12, col_w + 8, 22), Color(1, 1, 1, 0.018))
		UiKit.draw_text(self, String(row[0]), Vector2(lx, ly), 10, Color(0.74, 0.8, 0.88))
		UiKit.draw_text_right(self, "+%s" % _fmt(int(round(float(row[1])))), Vector2(lx + col_w, ly), 11, Color("#fbbf24"))
		ly += 22.0
	var mult_y := ly + 8.0
	UiKit.draw_text(self, "Soul multiplier", Vector2(lx, mult_y), 9, Color(0.52, 0.6, 0.7))
	UiKit.draw_text_right(self, "x%.2f" % float(results.get("soul_mult", 1.0)), Vector2(lx + col_w, mult_y), 10, Color("#5eead4"))
	var card_h := 60.0
	var card_y := minf(mult_y + 18.0, y + h - 92.0 - card_h)
	var total_card := Rect2(lx - 8, card_y, col_w + 8, card_h)
	UiKit.draw_panel(self, total_card, Color(0.1, 0.08, 0.03, 0.5), Color(1, 0.78, 0.3, 0.22), 10, 1)
	UiKit.draw_text(self, _total_label(), Vector2(total_card.position.x + 12, total_card.position.y + 16), 8, Color(0.8, 0.66, 0.36))
	UiKit.draw_text(self, _fmt(int(round(animated_total))), Vector2(total_card.position.x + 12, total_card.position.y + 48), 28, Color("#fbbf24"))
	UiKit.draw_text_right(self, _bank_note(), Vector2(total_card.position.x + total_card.size.x - 12, total_card.position.y + 48), 8, Color(0.5, 0.44, 0.3))
	# Right: damage sources.
	UiKit.draw_text(self, "DAMAGE BREAKDOWN", Vector2(rx, top), 9, Color("#7dd3fc"))
	var by: Dictionary = results.get("damage_by", {})
	var total_damage := float(results.get("damage_dealt", 0.0))
	if total_damage <= 0.0:
		for key in by:
			total_damage += float(by[key])
	var sources := [
		["bullet", "Bullets", Color("#ffe066")],
		["explosive", "Explosions", Color("#ff922b")],
		["burn", "Burn", Color("#ff6b6b")],
		["chain", "Chain lightning", Color("#d0bfff")],
		["orbit", "Orbit blades", Color("#63e6be")],
		["shockwave", "Shockwave", Color("#b197fc")],
		["shatter", "Shatter", Color("#74c0fc")],
	]
	var ry := top + 22.0
	for s in sources:
		var amount := float(by.get(String(s[0]), 0.0))
		var share := amount / maxf(1.0, total_damage)
		UiKit.draw_text(self, String(s[1]), Vector2(rx, ry), 9, Color(0.62, 0.7, 0.8))
		UiKit.draw_text_right(self, "%d%%" % int(round(share * 100.0)), Vector2(rx + rw, ry), 9, s[2])
		UiKit.draw_progress(self, Rect2(rx, ry + 4, rw, 2), share, s[2], Color(1, 1, 1, 0.035), 1)
		ry += 17.0
	UiKit.draw_text(self, "TOTAL DAMAGE", Vector2(rx, ry + 8), 8, Color(0.48, 0.58, 0.68))
	UiKit.draw_text_right(self, "%s  ·  %s DPS" % [_fmt(int(round(total_damage))), _fmt(int(round(total_damage / maxf(1.0, float(results.get("elapsed", 0.0))))))],
		Vector2(rx + rw, ry + 8), 9, Color(0.8, 0.86, 0.94))
	var life_y := ry + 30.0
	if life_y < y + h - 116.0:
		draw_line(Vector2(rx, life_y - 8), Vector2(rx + rw, life_y - 8), Color(1, 1, 1, 0.07), 1.0)
		UiKit.draw_text(self, "LIFETIME", Vector2(rx, life_y + 4), 8, Color("#fbbf24"))
		var dy := life_y + 20.0
		for d in [["Best wave", "%d" % GameState.highest_wave()], ["Total kills", _fmt(GameState.total_kills())], ["Souls bank", _fmt(int(round(GameState.souls())))]]:
			UiKit.draw_text(self, String(d[0]), Vector2(rx, dy), 9, Color(0.48, 0.56, 0.66))
			UiKit.draw_text_right(self, String(d[1]), Vector2(rx + rw, dy), 10, Color(0.74, 0.8, 0.88))
			dy += 16.0
		if GameState.can_rebirth():
			UiKit.draw_text_right(self, "REBIRTH READY  +%d RP" % GameState.rebirth_gain(), Vector2(rx + rw, dy + 4), 9, Color("#fbbf24"))
	# Footer.
	if auto_restart:
		UiKit.draw_text(self, "Auto-restart in %.1f s" % maxf(0.0, restart_countdown), Vector2(lx, y + h - 78), 10, Color("#96f2d7"))
	else:
		UiKit.draw_text(self, "Souls are kept between runs - spend them in the Skill Tree.",
			Vector2(lx, y + h - 78), 8, Color(0.42, 0.5, 0.6))
	draw_rect(Rect2(0, vp.y - 40, vp.x, 40), Color(0.012, 0.015, 0.022, 0.985), true)
	draw_line(Vector2(0, vp.y - 40), Vector2(vp.x, vp.y - 40), Color(1, 1, 1, 0.07), 1.0)
	UiKit.draw_text_center(self, "TAP AN OPTION BELOW TO CONTINUE", Vector2(vp.x * 0.5, vp.y - 14), 8, Color(0.4, 0.47, 0.56))
